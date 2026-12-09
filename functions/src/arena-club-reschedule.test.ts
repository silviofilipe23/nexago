import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {Timestamp, type Firestore} from "firebase-admin/firestore";
import {FakeFirestore} from "./fake-firestore.test-helper";
import {type ArenaClubData, materializeClubSession} from "./arena-club";
import {
  type ClubSessionTimeChangeDeps,
  changeClubSessionTime,
  propagateClubTimeChange,
} from "./arena-club-reschedule";

const SESSION = "arenaClubSessions/club_c1_2026-07-24";
const BOOKING_A = "arenaBookings/club_c1_2026-07-24_courtA";
/** Antes do início da sessão de 24/07 (15h SP). */
const NOW_MS = Date.parse("2026-07-20T12:00:00-03:00");

function makeDb(): {fake: FakeFirestore; db: Firestore} {
  const fake = new FakeFirestore();
  return {fake, db: fake as unknown as Firestore};
}

function baseClub(overrides: Partial<ArenaClubData> = {}): ArenaClubData {
  return {
    arenaId: "arena1",
    arenaName: "Arena Sol",
    name: "Clubinho de sexta",
    description: null,
    weekday: 5,
    startTime: "15:00",
    endTime: "19:00",
    courtIds: ["courtA", "courtB"],
    courtNames: ["Quadra 1", "Quadra 2"],
    capacity: 24,
    priceReais: 15,
    cancelWindowHours: 24,
    allowOnsitePayment: true,
    status: "active",
    startDate: "2026-07-01",
    endDate: null,
    skippedDates: [],
    ...overrides,
  };
}

function recordingDeps(): {deps: ClubSessionTimeChangeDeps; sent: Array<{userId: string; body: string}>} {
  const sent: Array<{userId: string; body: string}> = [];
  return {
    sent,
    deps: {
      notify: async (input) => {
        sent.push({userId: input.userId, body: input.body});
      },
    },
  };
}

function seedParticipant(fake: FakeFirestore, id: string, status: string): void {
  fake.seedDoc(`${SESSION}/clubParticipants/${id}`, {
    athleteId: id,
    status,
    date: "2026-07-24",
    startTime: "15:00",
    endTime: "19:00",
    startAt: Timestamp.fromDate(new Date("2026-07-24T15:00:00-03:00")),
  });
}

const lockPath = (court: string, hour: string, date = "2026-07-24") =>
  `arenaSlotLocks/arena1_${court}_${date}_h${hour}`;

describe("arena-club-reschedule.changeClubSessionTime", () => {
  it("move sessão, bloqueios, travas e participantes para o novo horário", async () => {
    const {fake, db} = makeDb();
    await materializeClubSession(db, "c1", baseClub(), "2026-07-24", "series");
    seedParticipant(fake, "ath1", "confirmed");
    seedParticipant(fake, "ath2", "pending_payment");
    seedParticipant(fake, "ath3", "canceled");
    seedParticipant(fake, "guest_x", "confirmed");
    const {deps, sent} = recordingDeps();

    const result = await changeClubSessionTime(
      db, "club_c1_2026-07-24", {startTime: "16:00", endTime: "20:00"}, NOW_MS, deps,
    );

    assert.equal(result.outcome, "updated");
    const session = fake.store.get(SESSION)!;
    assert.equal(session["startTime"], "16:00");
    assert.equal(session["endTime"], "20:00");
    assert.equal(
      (session["startAt"] as Timestamp).toMillis(),
      Date.parse("2026-07-24T16:00:00-03:00"),
    );

    for (const court of ["courtA", "courtB"]) {
      const booking = fake.store.get(`arenaBookings/club_c1_2026-07-24_${court}`)!;
      assert.equal(booking["startTime"], "16:00");
      assert.equal(booking["endTime"], "20:00");
      const slot = fake.store.get(`arenaSlots/club_c1_2026-07-24_${court}`)!;
      assert.equal(slot["startTime"], "16:00");
      assert.equal(slot["endTime"], "20:00");
      // 15h sai; 16–18 continuam; 19h entra.
      assert.equal(fake.store.has(lockPath(court, "15")), false);
      for (const h of ["16", "17", "18", "19"]) {
        const lock = fake.store.get(lockPath(court, h))!;
        assert.equal(lock["bookingId"], `club_c1_2026-07-24_${court}`);
        assert.equal(lock["clubSessionId"], "club_c1_2026-07-24");
      }
    }

    const p1 = fake.store.get(`${SESSION}/clubParticipants/ath1`)!;
    assert.equal(p1["startTime"], "16:00");
    assert.equal(p1["endTime"], "20:00");
    assert.equal(
      (p1["startAt"] as Timestamp).toMillis(),
      Date.parse("2026-07-24T16:00:00-03:00"),
    );

    // Avisa confirmados e pendentes; nem cancelado nem convidado sem conta.
    assert.deepEqual(sent.map((s) => s.userId).sort(), ["ath1", "ath2"]);
    assert.match(sent[0]!.body, /24\/07.*16:00.*20:00/);
  });

  it("horário novo em conflito com reserva fixa: nada muda", async () => {
    const {fake, db} = makeDb();
    await materializeClubSession(db, "c1", baseClub(), "2026-07-24", "series");
    fake.seedDoc(lockPath("courtB", "19"), {bookingId: "outra-reserva"});
    seedParticipant(fake, "ath1", "confirmed");
    const {deps, sent} = recordingDeps();

    const result = await changeClubSessionTime(
      db, "club_c1_2026-07-24", {startTime: "16:00", endTime: "20:00"}, NOW_MS, deps,
    );

    assert.equal(result.outcome, "conflict");
    assert.equal(fake.store.get(SESSION)!["startTime"], "15:00");
    assert.equal(fake.store.get(BOOKING_A)!["startTime"], "15:00");
    assert.ok(fake.store.has(lockPath("courtA", "15")));
    assert.equal(fake.store.has(lockPath("courtA", "19")), false);
    assert.equal(fake.store.get(lockPath("courtB", "19"))!["bookingId"], "outra-reserva");
    assert.equal(fake.store.get(`${SESSION}/clubParticipants/ath1`)!["startTime"], "15:00");
    assert.equal(sent.length, 0);
  });

  it("sessão que já começou não muda", async () => {
    const {fake, db} = makeDb();
    await materializeClubSession(db, "c1", baseClub(), "2026-07-24", "series");
    const during = Date.parse("2026-07-24T15:30:00-03:00");

    const result = await changeClubSessionTime(
      db, "club_c1_2026-07-24", {startTime: "16:00", endTime: "20:00"}, during, recordingDeps().deps,
    );

    assert.equal(result.outcome, "started");
    assert.equal(fake.store.get(SESSION)!["startTime"], "15:00");
  });

  it("segue a quadra atual do bloqueio (trocada depois de criado)", async () => {
    const {fake, db} = makeDb();
    await materializeClubSession(
      db, "c1", baseClub({courtIds: ["courtA"], courtNames: ["Quadra 1"]}), "2026-07-24", "series",
    );
    // Equipe trocou o bloqueio para a quadra C: o id continua com "courtA".
    fake.store.set(BOOKING_A, {...fake.store.get(BOOKING_A)!, courtId: "courtC"});
    for (const h of ["15", "16", "17", "18"]) {
      const lock = fake.store.get(lockPath("courtA", h))!;
      fake.store.delete(lockPath("courtA", h));
      fake.seedDoc(lockPath("courtC", h), {...lock, courtId: "courtC"});
    }

    const result = await changeClubSessionTime(
      db, "club_c1_2026-07-24", {startTime: "17:00", endTime: "19:00"}, NOW_MS, recordingDeps().deps,
    );

    assert.equal(result.outcome, "updated");
    assert.equal(fake.store.has(lockPath("courtC", "15")), false);
    assert.equal(fake.store.has(lockPath("courtC", "16")), false);
    assert.ok(fake.store.has(lockPath("courtC", "17")));
    assert.ok(fake.store.has(lockPath("courtC", "18")));
    assert.equal(fake.store.has(lockPath("courtA", "17")), false);
  });

  it("mantém a trava flutuante (arena que define a quadra)", async () => {
    const {fake, db} = makeDb();
    fake.seedDoc("arenas/arena1", {bookingAllocation: {mode: "capacity"}});
    await materializeClubSession(db, "c1", baseClub(), "2026-07-24", "series");
    assert.equal(fake.store.get(lockPath("courtA", "15"))!["floating"], true);

    await changeClubSessionTime(
      db, "club_c1_2026-07-24", {startTime: "16:00", endTime: "20:00"}, NOW_MS, recordingDeps().deps,
    );

    assert.equal(fake.store.get(lockPath("courtA", "19"))!["floating"], true);
    assert.equal(fake.store.get(lockPath("courtA", "16"))!["floating"], true);
  });
});

describe("arena-club-reschedule.propagateClubTimeChange", () => {
  it("atualiza só as sessões futuras agendadas fora do horário do clubinho", async () => {
    const {fake, db} = makeDb();
    const club = baseClub();
    await materializeClubSession(db, "c1", club, "2026-07-24", "series");
    await materializeClubSession(db, "c1", club, "2026-07-31", "series");
    await materializeClubSession(db, "c1", club, "2026-08-07", "series");
    await materializeClubSession(db, "c1", club, "2026-07-17", "series"); // passada
    fake.store.set("arenaClubSessions/club_c1_2026-07-31", {
      ...fake.store.get("arenaClubSessions/club_c1_2026-07-31")!,
      status: "canceled",
    });
    // Conflito só em 07/08.
    fake.seedDoc(lockPath("courtA", "19", "2026-08-07"), {bookingId: "outra"});

    const result = await propagateClubTimeChange(
      db,
      "c1",
      {startTime: "16:00", endTime: "20:00"},
      "2026-07-20",
      NOW_MS,
      recordingDeps().deps,
    );

    assert.deepEqual(result.updatedDates, ["2026-07-24"]);
    assert.deepEqual(result.conflictDates, ["2026-08-07"]);
    assert.equal(fake.store.get(SESSION)!["startTime"], "16:00");
    assert.equal(fake.store.get("arenaClubSessions/club_c1_2026-07-31")!["startTime"], "15:00");
    assert.equal(fake.store.get("arenaClubSessions/club_c1_2026-08-07")!["startTime"], "15:00");
    assert.equal(fake.store.get("arenaClubSessions/club_c1_2026-07-17")!["startTime"], "15:00");
  });

  it("sessões já no horário do clubinho não mudam nem geram aviso", async () => {
    const {db} = makeDb();
    await materializeClubSession(db, "c1", baseClub(), "2026-07-24", "series");
    const {deps, sent} = recordingDeps();

    const result = await propagateClubTimeChange(
      db, "c1", {startTime: "15:00", endTime: "19:00"}, "2026-07-20", NOW_MS, deps,
    );

    assert.deepEqual(result, {updatedDates: [], conflictDates: []});
    assert.equal(sent.length, 0);
  });

  it("sessão aberta com horário próprio (timeOverride) não segue o clubinho", async () => {
    const {fake, db} = makeDb();
    await materializeClubSession(db, "c1", baseClub(), "2026-07-24", "series");
    await materializeClubSession(
      db, "c1", baseClub({startTime: "08:00", endTime: "10:00"}), "2026-07-25", "manual",
      {timeOverride: true},
    );
    await materializeClubSession(db, "c1", baseClub(), "2026-07-26", "manual");

    const result = await propagateClubTimeChange(
      db, "c1", {startTime: "16:00", endTime: "20:00"}, "2026-07-20", NOW_MS, recordingDeps().deps,
    );

    assert.deepEqual(result.updatedDates, ["2026-07-24", "2026-07-26"]);
    assert.equal(fake.store.get("arenaClubSessions/club_c1_2026-07-25")!["startTime"], "08:00");
    assert.equal(fake.store.get("arenaClubSessions/club_c1_2026-07-25")!["timeOverride"], true);
  });

  it("avulsa que ficou para trás numa edição anterior segue o clubinho ao salvar de novo", async () => {
    // Caso Vegeton (09/12): o horário do clubinho mudou de 09–22 para 09–17 antes de existir a
    // propagação; a sessão avulsa ficou em 09–22. Salvar de novo (09–17 → 09–17) tem de levá-la.
    const {fake, db} = makeDb();
    await materializeClubSession(
      db, "c1", baseClub({weekday: null, startTime: "09:00", endTime: "22:00"}), "2026-07-24", "manual",
    );
    seedParticipant(fake, "ath1", "confirmed");
    const {deps, sent} = recordingDeps();

    const result = await propagateClubTimeChange(
      db, "c1", {startTime: "09:00", endTime: "17:00"}, "2026-07-20", NOW_MS, deps,
    );

    assert.deepEqual(result.updatedDates, ["2026-07-24"]);
    const session = fake.store.get(SESSION)!;
    assert.equal(session["startTime"], "09:00");
    assert.equal(session["endTime"], "17:00");
    for (const h of ["17", "18", "19", "20", "21"]) {
      assert.equal(fake.store.has(lockPath("courtA", h)), false);
    }
    assert.ok(fake.store.has(lockPath("courtA", "16")));
    assert.deepEqual(sent.map((s) => s.userId), ["ath1"]);
  });

  it("duas sessões no mesmo dia: a que segue o clubinho muda, a de horário próprio fica", async () => {
    const {fake, db} = makeDb();
    await materializeClubSession(db, "c1", baseClub(), "2026-07-24", "series");
    await materializeClubSession(
      db, "c1", baseClub({startTime: "08:00", endTime: "10:00"}), "2026-07-24", "manual",
      {seq: 2, timeOverride: true},
    );

    const result = await propagateClubTimeChange(
      db, "c1", {startTime: "16:00", endTime: "20:00"}, "2026-07-20", NOW_MS, recordingDeps().deps,
    );

    assert.deepEqual(result.updatedDates, ["2026-07-24"]);
    assert.equal(fake.store.get("arenaClubSessions/club_c1_2026-07-24")!["startTime"], "16:00");
    assert.equal(fake.store.get("arenaClubSessions/club_c1_2026-07-24_r2")!["startTime"], "08:00");
  });

  it("salvar de novo depois de liberar a quadra move a sessão que ficou para trás", async () => {
    const {fake, db} = makeDb();
    await materializeClubSession(db, "c1", baseClub(), "2026-07-24", "series");
    fake.seedDoc(lockPath("courtA", "19"), {bookingId: "outra"});
    const next = {startTime: "16:00", endTime: "20:00"};

    const first = await propagateClubTimeChange(
      db, "c1", next, "2026-07-20", NOW_MS, recordingDeps().deps,
    );
    assert.deepEqual(first.conflictDates, ["2026-07-24"]);

    fake.store.delete(lockPath("courtA", "19"));
    const second = await propagateClubTimeChange(
      db, "c1", next, "2026-07-20", NOW_MS, recordingDeps().deps,
    );
    assert.deepEqual(second.updatedDates, ["2026-07-24"]);
    assert.equal(fake.store.get(SESSION)!["startTime"], "16:00");
  });
});
