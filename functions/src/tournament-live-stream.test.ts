import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {Timestamp, type Firestore} from "firebase-admin/firestore";
import {FakeFirestore} from "./fake-firestore.test-helper";
import type {DeliverNotificationInput, UserNotificationPrefs} from "./notification-delivery";
import {
  handleLiveStreamWritten,
  liveStreamMirrorUpdate,
  liveStreamPushContent,
  liveStreamPushLockId,
  liveStreamStateOf,
  mirroredStateOf,
  shouldAnnounceLiveStream,
} from "./tournament-live-stream";

const PROJECT = "test-project";
const BASE = `artifacts/${PROJECT}/public/data`;
// 14h em São Paulo, 03/12/2026.
const NOW = Date.UTC(2026, 11, 3, 17, 0, 0);
const VIDEO = "dQw4w9WgXcQ";
const OTHER_VIDEO = "aBcDeFgHiJ0";

const live = (extra: Record<string, unknown> = {}) => ({
  provider: "youtube", videoId: VIDEO, status: "live", courtId: "q1", ...extra,
});

function asDb(fake: FakeFirestore): Firestore {
  return fake as unknown as Firestore;
}

const PUSH_ON: UserNotificationPrefs = {pushEnabled: true, availableSlotsTopic: false, bookingsAndGamesTopic: true};

function setup(prefs: Record<string, UserNotificationPrefs> = {}) {
  const fake = new FakeFirestore({applyFieldTransforms: true});
  fake.seedDoc("tournaments/t1", {name: "Copa Verão", managerId: "org-1"});
  // Dupla paga, trio pago com equipe nomeada, inscrição pendente e lista de espera.
  fake.seedDoc(`${BASE}/inscriptions/i1`, {tournamentId: "t1", teamId: "team-1", isPaid: true});
  fake.seedDoc(`${BASE}/teams/team-1`, {player1Id: "a1", player2Id: "a2"});
  fake.seedDoc(`${BASE}/inscriptions/i2`, {tournamentId: "t1", teamId: "team-2", isPaid: true});
  fake.seedDoc(`${BASE}/teams/team-2`, {memberUids: ["a3", "a4", "a5"]});
  fake.seedDoc(`${BASE}/inscriptions/i3`, {tournamentId: "t1", teamId: "team-3", isPaid: false});
  fake.seedDoc(`${BASE}/teams/team-3`, {player1Id: "pendente", player2Id: "pendente-2"});
  fake.seedDoc(`${BASE}/inscriptions/i4`, {tournamentId: "t1", player1Id: "espera", isPaid: true, waitlist: true});
  fake.seedDoc(`${BASE}/inscriptions/i5`, {tournamentId: "outro", player1Id: "outro-torneio", isPaid: true});
  // Seguidores: de partida deste torneio (um já inscrito), de outro torneio e do organizador.
  fake.seedDoc("users/f1/followedMatches/m1", {tournamentId: "t1", matchId: "m1"});
  fake.seedDoc("users/a1/followedMatches/m2", {tournamentId: "t1", matchId: "m2"});
  fake.seedDoc("users/f2/followedMatches/m9", {tournamentId: "outro", matchId: "m9"});
  fake.seedDoc("organizerPublicProfiles/org-1/followers/o1", {userId: "o1"});
  fake.seedDoc("organizerPublicProfiles/org-1/followers/org-1", {userId: "org-1"});

  const sent: DeliverNotificationInput[] = [];
  const deps = {
    notify: async (input: DeliverNotificationInput) => {
      sent.push(input);
    },
    loadPrefs: async (uid: string) => prefs[uid] ?? PUSH_ON,
    projectId: PROJECT,
  };
  return {fake, db: asDb(fake), sent, deps};
}

describe("liveStreamStateOf", () => {
  it("live do YouTube com id válido", () => {
    assert.deepEqual(liveStreamStateOf(live()), {provider: "youtube", videoId: VIDEO, courtId: "q1"});
    assert.deepEqual(liveStreamStateOf(live({courtId: null})), {provider: "youtube", videoId: VIDEO, courtId: null});
  });

  it("encerrada, sem doc ou fora do contrato não é live", () => {
    assert.equal(liveStreamStateOf(null), null);
    assert.equal(liveStreamStateOf(live({status: "ended"})), null);
    assert.equal(liveStreamStateOf(live({provider: "twitch"})), null);
    assert.equal(liveStreamStateOf(live({videoId: "curto"})), null);
    assert.equal(liveStreamStateOf(live({videoId: "https://youtu.be/dQw4w9WgXcQ"})), null);
  });

  it("lê o espelho do torneio", () => {
    assert.deepEqual(mirroredStateOf({liveStream: {provider: "youtube", videoId: VIDEO, courtId: null}}),
      {provider: "youtube", videoId: VIDEO, courtId: null});
    assert.equal(mirroredStateOf({}), null);
  });
});

describe("liveStreamMirrorUpdate", () => {
  const started = Timestamp.fromMillis(NOW);
  const state = {provider: "youtube" as const, videoId: VIDEO, courtId: "q1"};

  it("não regrava o torneio quando o espelho já está certo", () => {
    assert.equal(liveStreamMirrorUpdate(state, {...state}, started), null);
    assert.equal(liveStreamMirrorUpdate(null, null, started), null);
  });

  it("grava ao entrar no ar e ao trocar link ou quadra", () => {
    assert.deepEqual(liveStreamMirrorUpdate(state, null, started), {...state, startedAt: started});
    assert.deepEqual(liveStreamMirrorUpdate({...state, courtId: "q2"}, state, started),
      {...state, courtId: "q2", startedAt: started});
  });

  it("tira ao encerrar", () => {
    assert.equal(liveStreamMirrorUpdate(null, state, started), "delete");
  });
});

describe("shouldAnnounceLiveStream", () => {
  it("avisa só na passagem para no ar", () => {
    assert.equal(shouldAnnounceLiveStream(null, live()), true);
    assert.equal(shouldAnnounceLiveStream(live({status: "ended"}), live()), true);
    assert.equal(shouldAnnounceLiveStream(live(), live({videoId: OTHER_VIDEO})), false);
    assert.equal(shouldAnnounceLiveStream(live(), live({status: "ended"})), false);
  });
});

describe("liveStreamPushContent e trava", () => {
  it("leva o torneio no corpo e abre /torneios/{id} no app e no portal", () => {
    const content = liveStreamPushContent("t1", {name: "Copa Verão"});
    assert.equal(content.title, "Começou a transmissão");
    assert.equal(content.body, "Copa Verão está ao vivo. Toque para assistir.");
    assert.equal(content.type, "tournament_live_stream");
    assert.deepEqual(content.data, {url: "/torneios/t1", webUrl: "/torneios/t1", tournamentId: "t1"});
  });

  it("trava pelo dia do evento em São Paulo, não pelo dia UTC", () => {
    assert.equal(liveStreamPushLockId("t1", NOW), "t1_2026-12-03");
    // 23h30 em São Paulo já é o dia seguinte em UTC.
    assert.equal(liveStreamPushLockId("t1", Date.UTC(2026, 11, 4, 2, 30)), "t1_2026-12-03");
  });
});

const STREAM = "tournaments/t1/broadcast/stream";

/** Como o gatilho de verdade: o doc já tem o `after` gravado quando o evento roda. */
async function fire(
  ctx: ReturnType<typeof setup>,
  before: Record<string, unknown> | null,
  after: Record<string, unknown> | null,
  nowMs: number = NOW,
  deps = ctx.deps,
): Promise<void> {
  if (after) ctx.fake.seedDoc(STREAM, after);
  else ctx.fake.store.delete(STREAM);
  await handleLiveStreamWritten(ctx.db, "t1", before, after, nowMs, deps);
}

describe("handleLiveStreamWritten", () => {
  it("no ar: espelha no torneio e avisa inscritos confirmados e seguidores, sem repetir", async () => {
    const ctx = setup();
    const {fake, sent} = ctx;
    await fire(ctx, null, live());

    const mirror = fake.store.get("tournaments/t1")?.liveStream as Record<string, unknown>;
    assert.equal(mirror.videoId, VIDEO);
    assert.equal(mirror.courtId, "q1");
    assert.ok(mirror.startedAt instanceof Timestamp);

    const recipients = sent.map((s) => s.userId).sort();
    assert.deepEqual(recipients, ["a1", "a2", "a3", "a4", "a5", "f1", "o1"]);
    assert.ok(sent.every((s) => s.skipPush === false && s.type === "tournament_live_stream"));
    assert.equal(fake.store.get("tournamentLiveStreamPushes/t1_2026-12-03")?.status, "sent");
    assert.equal(fake.store.get("tournamentLiveStreamPushes/t1_2026-12-03")?.recipients, 7);
  });

  it("encerrar e voltar ao ar no mesmo dia não repete o aviso", async () => {
    const ctx = setup();
    const {fake, sent} = ctx;
    await fire(ctx, null, live());
    const first = sent.length;

    await fire(ctx, live(), live({status: "ended"}), NOW + 60_000);
    assert.equal(fake.store.get("tournaments/t1")?.liveStream, undefined);

    await fire(ctx, live({status: "ended"}), live(), NOW + 120_000);
    assert.equal(sent.length, first);
    assert.equal((fake.store.get("tournaments/t1")?.liveStream as Record<string, unknown>).videoId, VIDEO);
  });

  it("evento atrasado do 'Pôr no ar' não ressuscita a live já encerrada", async () => {
    const ctx = setup();
    const {fake, db, deps} = ctx;
    // "Pôr no ar" e "Encerrar" em sequência; o gatilho do "Encerrar" roda primeiro.
    await fire(ctx, live(), live({status: "ended"}));
    // O doc já diz "encerrada" quando o evento velho chega.
    await handleLiveStreamWritten(db, "t1", null, live(), NOW, deps);
    assert.equal(fake.store.get("tournaments/t1")?.liveStream, undefined);
  });

  it("gatilho reentregue não repete o aviso", async () => {
    const ctx = setup();
    await fire(ctx, null, live());
    const first = ctx.sent.length;
    await fire(ctx, null, live());
    assert.equal(ctx.sent.length, first);
  });

  it("trocar o link com a live no ar atualiza o espelho sem avisar", async () => {
    const ctx = setup();
    const {fake, sent} = ctx;
    fake.seedDoc("tournaments/t1", {
      name: "Copa Verão", managerId: "org-1",
      liveStream: {provider: "youtube", videoId: VIDEO, courtId: "q1"},
    });
    await fire(ctx, live(), live({videoId: OTHER_VIDEO}));
    assert.equal((fake.store.get("tournaments/t1")?.liveStream as Record<string, unknown>).videoId, OTHER_VIDEO);
    assert.equal(sent.length, 0);
  });

  it("consulta de destinatários falhando não queima a trava do dia", async () => {
    const ctx = setup();
    const {fake, db, sent, deps} = ctx;
    fake.seedDoc(STREAM, live());
    const broken = new Proxy(db, {
      get(target, prop, receiver) {
        if (prop === "collectionGroup") {
          return () => ({where: () => ({get: async () => {
            throw new Error("FAILED_PRECONDITION: índice em construção");
          }})});
        }
        const value = Reflect.get(target, prop, receiver);
        return typeof value === "function" ? value.bind(target) : value;
      },
    });
    await assert.rejects(handleLiveStreamWritten(broken, "t1", null, live(), NOW, deps));
    assert.equal(fake.store.has("tournamentLiveStreamPushes/t1_2026-12-03"), false);

    // O índice ficou pronto: o próximo "Pôr no ar" do dia avisa.
    await fire(ctx, live({status: "ended"}), live(), NOW + 60_000);
    assert.equal(sent.length, 7);
  });

  it("quem desligou o push ou o tema de jogos recebe só no histórico", async () => {
    const ctx = setup({
      a1: {...PUSH_ON, pushEnabled: false},
      f1: {...PUSH_ON, bookingsAndGamesTopic: false},
    });
    const {sent} = ctx;
    await fire(ctx, null, live());
    const byUid = new Map(sent.map((s) => [s.userId, s]));
    assert.equal(byUid.get("a1")?.skipPush, true);
    assert.equal(byUid.get("f1")?.skipPush, true);
    assert.equal(byUid.get("a2")?.skipPush, false);
  });

  it("um aviso que falha não impede os outros", async () => {
    const ctx = setup();
    const {sent, deps} = ctx;
    await fire(ctx, null, live(), NOW, {
      ...deps,
      notify: async (input) => {
        if (input.userId === "a1") throw new Error("sem token");
        sent.push(input);
      },
    });
    assert.equal(sent.length, 6);
  });

  it("torneio apagado não faz nada", async () => {
    const ctx = setup();
    const {fake, sent} = ctx;
    fake.store.delete("tournaments/t1");
    await fire(ctx, null, live());
    assert.equal(sent.length, 0);
    assert.equal(fake.store.has("tournamentLiveStreamPushes/t1_2026-12-03"), false);
  });
});
