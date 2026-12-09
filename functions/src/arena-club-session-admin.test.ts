/** Vagas por sessão e reativação de sessão cancelada do clubinho. */
import {describe, it} from "node:test";
import assert from "node:assert/strict";
import type {Firestore} from "firebase-admin/firestore";
import {HttpsError} from "firebase-functions/v2/https";
import {FakeFirestore} from "./fake-firestore.test-helper";
import {
  type ArenaClubData,
  cancelClubSessionCore,
  clubBlockBookingId,
  clubSessionCapacityError,
  clubSessionId,
  materializeClubSeries,
  materializeClubSession,
  nextClubSessionSeq,
  openClubSessionCore,
} from "./arena-club";
import {
  clubDataForReopen,
  participantsToNotifyOnReopen,
  reopenClubSessionCore,
  updateClubSessionCapacityCore,
} from "./arena-club-session-admin";

const DATE = "2030-07-26";
const NOW = new Date("2030-07-20T12:00:00-03:00");
const SESSION = clubSessionId("c1", DATE);

const club: ArenaClubData = {
  arenaId: "arena1", arenaName: "Arena Sol", name: "Clubinho de sexta", description: null,
  weekday: 5, startTime: "15:00", endTime: "17:00", courtIds: ["courtA", "courtB"],
  courtNames: ["Quadra 1", "Quadra 2"], capacity: 24, priceReais: 15, cancelWindowHours: 24,
  allowOnsitePayment: true, status: "active", startDate: "2030-07-01", endDate: null,
  skippedDates: [],
};

async function setup(): Promise<{fake: FakeFirestore; db: Firestore}> {
  const fake = new FakeFirestore();
  const db = fake as unknown as Firestore;
  fake.seedDoc("arenas/arena1", {name: "Arena Sol"});
  fake.seedDoc("arenaClubs/c1", {...club});
  await materializeClubSession(db, "c1", club, DATE, "series");
  return {fake, db};
}

function isHttpsError(code: string): (e: unknown) => boolean {
  return (e) => e instanceof HttpsError && e.code === code;
}

const noopCancelDeps = {
  refund: async () => undefined,
  deletePayment: async () => undefined,
  notify: async () => undefined,
};

describe("clubinho: ids e regras puras", () => {
  it("seq 1 mantém o id antigo; seq > 1 ganha sufixo em sessão e bloqueio", () => {
    assert.equal(clubSessionId("c1", DATE), "club_c1_2030-07-26");
    assert.equal(clubSessionId("c1", DATE, 2), "club_c1_2030-07-26_r2");
    assert.equal(clubBlockBookingId("c1", DATE, "courtA"), "club_c1_2030-07-26_courtA");
    assert.equal(clubBlockBookingId("c1", DATE, "courtA", 3), "club_c1_2030-07-26_r3_courtA");
  });

  it("nextClubSessionSeq: sempre abre outra no dia, com o próximo seq", () => {
    assert.equal(nextClubSessionSeq([]), 1);
    assert.equal(nextClubSessionSeq([{status: "canceled", seq: 1}]), 2);
    assert.equal(nextClubSessionSeq([{status: "canceled", seq: 1}, {status: "canceled", seq: 2}]), 3);
    assert.equal(nextClubSessionSeq([{status: "canceled", seq: 1}, {status: "scheduled", seq: 2}]), 3);
    assert.equal(nextClubSessionSeq([{status: "completed", seq: 1}]), 2);
    assert.equal(nextClubSessionSeq([{status: "scheduled", seq: 3}, {status: "scheduled", seq: 1}]), 4);
  });

  it("nextClubSessionSeq: dia da série ainda sem sessão guarda o seq 1 para a série", () => {
    assert.equal(nextClubSessionSeq([], {reserveSeriesSeq: true}), 2);
    assert.equal(nextClubSessionSeq([{status: "scheduled", seq: 1}], {reserveSeriesSeq: true}), 2);
  });

  it("clubSessionCapacityError: faixa 1–500 e nunca abaixo de quem já está na lista", () => {
    assert.equal(clubSessionCapacityError(10, 4), null);
    assert.equal(clubSessionCapacityError(4, 4), null);
    assert.match(clubSessionCapacityError(3, 4)!, /Já há 4 atleta/);
    assert.match(clubSessionCapacityError(0, 0)!, /1 a 500/);
    assert.match(clubSessionCapacityError(501, 0)!, /1 a 500/);
    assert.match(clubSessionCapacityError(2.5, 0)!, /1 a 500/);
  });
});

describe("updateClubSessionCapacityCore", () => {
  it("troca as vagas só desta sessão", async () => {
    const {fake, db} = await setup();
    await updateClubSessionCapacityCore(db, SESSION, 30);
    assert.equal(fake.store.get(`arenaClubSessions/${SESSION}`)!["capacity"], 30);
    assert.equal(fake.store.get("arenaClubs/c1")!["capacity"], 24);
  });

  it("recusa ficar abaixo de confirmados + aguardando PIX", async () => {
    const {fake, db} = await setup();
    fake.seedDoc(`arenaClubSessions/${SESSION}`, {
      ...fake.store.get(`arenaClubSessions/${SESSION}`)!,
      confirmedCount: 5,
      pendingCount: 2,
    });
    await assert.rejects(updateClubSessionCapacityCore(db, SESSION, 6), isHttpsError("invalid-argument"));
    await updateClubSessionCapacityCore(db, SESSION, 7);
    assert.equal(fake.store.get(`arenaClubSessions/${SESSION}`)!["capacity"], 7);
  });

  it("recusa sessão cancelada", async () => {
    const {db} = await setup();
    await cancelClubSessionCore(db, SESSION, null, noopCancelDeps);
    await assert.rejects(updateClubSessionCapacityCore(db, SESSION, 10), isHttpsError("failed-precondition"));
  });
});

describe("reopenClubSessionCore", () => {
  it("abre sessão nova no mesmo dia com a config da cancelada e avisa quem perdeu a vaga", async () => {
    const {fake, db} = await setup();
    await updateClubSessionCapacityCore(db, SESSION, 30);
    fake.seedDoc(`arenaClubSessions/${SESSION}/clubParticipants/ana`, {
      athleteId: "ana", status: "confirmed", paymentMethod: "pix", netReais: 0,
      asaasPaymentId: "pay_1", confirmedAt: NOW,
    });
    fake.seedDoc(`arenaClubSessions/${SESSION}/clubParticipants/bia`, {
      athleteId: "bia", status: "confirmed", paymentMethod: "onsite", confirmedAt: NOW,
    });
    fake.seedDoc(`arenaClubSessions/${SESSION}/clubParticipants/guest_x`, {
      athleteId: null, status: "confirmed", paymentMethod: "onsite", confirmedAt: NOW,
    });
    await cancelClubSessionCore(db, SESSION, "chuva", noopCancelDeps);
    assert.equal(fake.store.has("arenaSlotLocks/arena1_courtA_2030-07-26_h15"), false);

    const notified: string[] = [];
    const result = await reopenClubSessionCore(db, SESSION, NOW, {
      notify: async (input) => {
        notified.push(input.userId);
      },
    });

    const newId = clubSessionId("c1", DATE, 2);
    assert.equal(result.sessionId, newId);
    const reopened = fake.store.get(`arenaClubSessions/${newId}`)!;
    assert.equal(reopened["status"], "scheduled");
    assert.equal(reopened["capacity"], 30);
    assert.equal(reopened["confirmedCount"], 0);
    assert.equal(reopened["seq"], 2);
    assert.equal(reopened["reopenedFromSessionId"], SESSION);
    assert.deepEqual(reopened["blockBookingIds"], [
      clubBlockBookingId("c1", DATE, "courtA", 2),
      clubBlockBookingId("c1", DATE, "courtB", 2),
    ]);
    assert.ok(fake.store.has("arenaSlotLocks/arena1_courtA_2030-07-26_h15"));

    const old = fake.store.get(`arenaClubSessions/${SESSION}`)!;
    assert.equal(old["status"], "canceled");
    assert.equal(old["reopenedAsSessionId"], newId);
    assert.deepEqual(notified.sort(), ["ana", "bia"]);
  });

  it("sessão com horário próprio continua com horário próprio ao reativar", async () => {
    const {fake, db} = await setup();
    fake.seedDoc(`arenaClubSessions/${SESSION}`, {
      ...fake.store.get(`arenaClubSessions/${SESSION}`)!, timeOverride: true,
    });
    await cancelClubSessionCore(db, SESSION, "chuva", noopCancelDeps);

    const result = await reopenClubSessionCore(db, SESSION, NOW, {notify: async () => undefined});

    assert.equal(fake.store.get(`arenaClubSessions/${result.sessionId}`)!["timeOverride"], true);
  });

  it("não reativa duas vezes nem sessão que não está cancelada", async () => {
    const {db} = await setup();
    await assert.rejects(reopenClubSessionCore(db, SESSION, NOW), isHttpsError("failed-precondition"));
    await cancelClubSessionCore(db, SESSION, null, noopCancelDeps);
    await reopenClubSessionCore(db, SESSION, NOW, {notify: async () => undefined});
    await assert.rejects(reopenClubSessionCore(db, SESSION, NOW), isHttpsError("already-exists"));
  });

  it("recusa quando o horário já passou", async () => {
    const {db} = await setup();
    await cancelClubSessionCore(db, SESSION, null, noopCancelDeps);
    const late = new Date("2030-07-26T15:30:00-03:00");
    await assert.rejects(reopenClubSessionCore(db, SESSION, late), isHttpsError("failed-precondition"));
  });

  it("recusa quando a quadra foi ocupada depois do cancelamento", async () => {
    const {fake, db} = await setup();
    await cancelClubSessionCore(db, SESSION, null, noopCancelDeps);
    fake.seedDoc("arenaSlotLocks/arena1_courtA_2030-07-26_h15", {bookingId: "outra"});
    fake.seedDoc("arenaSlotLocks/arena1_courtB_2030-07-26_h16", {bookingId: "outra2"});
    await assert.rejects(reopenClubSessionCore(db, SESSION, NOW), isHttpsError("failed-precondition"));
    assert.equal(fake.store.has(`arenaClubSessions/${clubSessionId("c1", DATE, 2)}`), false);
  });

  it("com outra sessão já aberta no dia em outro horário, reativa mesmo assim", async () => {
    const {fake, db} = await setup();
    await cancelClubSessionCore(db, SESSION, null, noopCancelDeps);
    await materializeClubSession(
      db, "c1", {...club, startTime: "19:00", endTime: "21:00"}, DATE, "manual",
      {seq: 2, timeOverride: true},
    );

    const result = await reopenClubSessionCore(db, SESSION, NOW, {notify: async () => undefined});

    assert.equal(result.sessionId, clubSessionId("c1", DATE, 3));
    assert.equal(fake.store.get(`arenaClubSessions/${clubSessionId("c1", DATE, 2)}`)!["status"], "scheduled");
    assert.equal(fake.store.get(`arenaClubSessions/${result.sessionId}`)!["startTime"], "15:00");
  });
});

describe("openClubSessionCore (várias sessões no mesmo dia)", () => {
  it("abre uma segunda sessão no dia da série, em outro horário, sem mexer na primeira", async () => {
    const {fake, db} = await setup();

    const result = await openClubSessionCore(
      db, "c1", club, {...club, startTime: "18:00", endTime: "20:00", capacity: 10}, DATE, NOW,
    );

    assert.equal(result.sessionId, clubSessionId("c1", DATE, 2));
    const second = fake.store.get(`arenaClubSessions/${result.sessionId}`)!;
    assert.equal(second["status"], "scheduled");
    assert.equal(second["source"], "manual");
    assert.equal(second["seq"], 2);
    assert.equal(second["startTime"], "18:00");
    assert.equal(second["capacity"], 10);
    assert.equal(second["timeOverride"], true);
    assert.ok(fake.store.has("arenaSlotLocks/arena1_courtA_2030-07-26_h18"));
    assert.ok(fake.store.has("arenaSlotLocks/arena1_courtA_2030-07-26_h19"));

    const first = fake.store.get(`arenaClubSessions/${SESSION}`)!;
    assert.equal(first["status"], "scheduled");
    assert.equal(first["startTime"], "15:00");
    assert.ok(fake.store.has("arenaSlotLocks/arena1_courtA_2030-07-26_h15"));
  });

  it("abre uma terceira sessão no mesmo dia", async () => {
    const {fake, db} = await setup();
    await openClubSessionCore(db, "c1", club, {...club, startTime: "18:00", endTime: "19:00"}, DATE, NOW);

    const third = await openClubSessionCore(
      db, "c1", club, {...club, startTime: "20:00", endTime: "21:00"}, DATE, NOW,
    );

    assert.equal(third.sessionId, clubSessionId("c1", DATE, 3));
    assert.equal(fake.store.get(`arenaClubSessions/${third.sessionId}`)!["status"], "scheduled");
  });

  it("no mesmo horário e nas mesmas quadras de outra sessão, recusa por conflito", async () => {
    const {fake, db} = await setup();

    await assert.rejects(
      openClubSessionCore(db, "c1", club, club, DATE, NOW),
      isHttpsError("failed-precondition"),
    );
    assert.equal(fake.store.has(`arenaClubSessions/${clubSessionId("c1", DATE, 2)}`), false);
    assert.equal(fake.store.get(`arenaClubSessions/${SESSION}`)!["status"], "scheduled");
  });

  it("no horário do clubinho, a sessão segue as edições dele (sem timeOverride)", async () => {
    const fake = new FakeFirestore();
    const db = fake as unknown as Firestore;
    fake.seedDoc("arenas/arena1", {name: "Arena Sol"});
    const avulso = {...club, weekday: null};
    await openClubSessionCore(db, "c1", avulso, {...avulso, startTime: "08:00", endTime: "09:00"}, DATE, NOW);

    const result = await openClubSessionCore(db, "c1", avulso, avulso, DATE, NOW);

    assert.equal(result.sessionId, clubSessionId("c1", DATE, 2));
    assert.equal(fake.store.get(`arenaClubSessions/${result.sessionId}`)!["timeOverride"], undefined);
  });

  it("dia futuro da série ainda não materializado: a extra não toma o lugar da sessão da série", async () => {
    const fake = new FakeFirestore();
    const db = fake as unknown as Firestore;
    fake.seedDoc("arenas/arena1", {name: "Arena Sol"});
    // 2030-07-26 é sexta (weekday 5), dia da série; ainda não há sessão nele.
    const extra = await openClubSessionCore(
      db, "c1", club, {...club, startTime: "08:00", endTime: "10:00"}, DATE, NOW,
    );
    assert.equal(extra.sessionId, clubSessionId("c1", DATE, 2));

    const series = await materializeClubSeries(db, "c1", club, "2030-07-25", DATE);

    assert.deepEqual(series.createdDates, [DATE]);
    assert.equal(fake.store.get(`arenaClubSessions/${SESSION}`)!["source"], "series");
    assert.equal(fake.store.get(`arenaClubSessions/${extra.sessionId}`)!["status"], "scheduled");
  });

  it("recusa horário que já começou", async () => {
    const {db} = await setup();
    const late = new Date("2030-07-26T18:30:00-03:00");
    await assert.rejects(
      openClubSessionCore(db, "c1", club, {...club, startTime: "18:00", endTime: "20:00"}, DATE, late),
      isHttpsError("invalid-argument"),
    );
  });
});

describe("clubDataForReopen / participantsToNotifyOnReopen", () => {
  it("usa o snapshot da sessão por cima da config do clubinho", () => {
    const data = clubDataForReopen(club, {
      startTime: "08:00", endTime: "10:00", capacity: 12, priceReais: 20,
      cancelWindowHours: 0, allowOnsitePayment: false, courtIds: ["courtB"], courtNames: ["Quadra 2"],
    });
    assert.equal(data.startTime, "08:00");
    assert.equal(data.capacity, 12);
    assert.equal(data.priceReais, 20);
    assert.equal(data.cancelWindowHours, 0);
    assert.equal(data.allowOnsitePayment, false);
    assert.deepEqual(data.courtIds, ["courtB"]);
    assert.equal(data.name, "Clubinho de sexta");
  });

  it("avisa só quem tinha vaga confirmada e conta na plataforma", () => {
    const ids = participantsToNotifyOnReopen([
      {id: "a", data: {athleteId: "a", status: "canceled_by_arena_refunded"}},
      {id: "b", data: {athleteId: "b", status: "canceled", confirmedAt: NOW}},
      {id: "c", data: {athleteId: "c", status: "canceled", confirmedAt: null}},
      {id: "d", data: {athleteId: "d", status: "expired"}},
      {id: "guest_1", data: {status: "canceled", confirmedAt: NOW}},
    ]);
    assert.deepEqual(ids, ["a", "b"]);
  });
});
