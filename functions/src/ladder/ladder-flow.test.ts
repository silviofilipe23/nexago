import {describe, it} from "node:test";
import assert from "node:assert/strict";
import {Timestamp, type Firestore} from "firebase-admin/firestore";
import {FakeFirestore, type DocData} from "../fake-firestore.test-helper";
import {ATHLETE_ACTIONS, ORGANIZER_ACTIONS, dispatchLadderAction} from "./ladder-callables";
import {roundWindow} from "./ladder-calendar";
import {sweepLadder} from "./ladder-sweeper";

const ORGANIZER = {roles: ["organizer"]};
const ATHLETE = {roles: ["athlete"]};
const W1 = roundWindow("2027-02-01", 21, "America/Sao_Paulo");
const BEFORE_START = Date.UTC(2027, 0, 20, 15);
const HOUR = 3600_000;

function db(fake: FakeFirestore): Firestore {
  return fake as unknown as Firestore;
}

function organizer(fake: FakeFirestore, action: string, input: DocData, nowMs = BEFORE_START) {
  return dispatchLadderAction(ORGANIZER_ACTIONS, db(fake), "org", ORGANIZER, {action, ...input}, nowMs);
}

function athlete(fake: FakeFirestore, uid: string, action: string, input: DocData, nowMs: number) {
  return dispatchLadderAction(ATHLETE_ACTIONS, db(fake), uid, ATHLETE, {action, ...input}, nowMs);
}

function doc(fake: FakeFirestore, path: string): DocData {
  const data = fake.store.get(path);
  assert.ok(data, `doc ausente: ${path}`);
  return data;
}

const ATHLETES = ["a1", "a2", "a3", "a4", "a5", "a6", "a7", "a8"];

async function setup(): Promise<{fake: FakeFirestore; ladderId: string}> {
  const fake = new FakeFirestore();
  for (const uid of ATHLETES) {
    fake.seedDoc(`public_profiles/${uid}`, {fullName: `Atleta ${uid}`});
    fake.seedDoc(`users/${uid}`, {phoneNumber: "(62) 99999-0000"});
  }
  const created = await organizer(fake, "create", {
    name: "Ranking Teste",
    sport: "padel",
    divisions: [{label: "Masculino", categories: ["A", "B", "C"]}],
    firstRoundStartsOn: "2027-02-01",
  });
  const ladderId = String(created.result.ladderId);
  await organizer(fake, "importEntries", {
    ladderId,
    divisionId: "masculino",
    rows: ATHLETES.map((uid, i) => ({athleteId: uid, category: i < 2 ? "A" : "C"})),
  });
  return {fake, ladderId};
}

describe("ladder · fluxo de ponta a ponta (fake)", () => {
  it("só organizador cria; o perfil de placar é o do padel com set único", async () => {
    const fake = new FakeFirestore();
    await assert.rejects(
      dispatchLadderAction(ORGANIZER_ACTIONS, db(fake), "x", ATHLETE, {action: "create"}, BEFORE_START),
      /organizadores/);
    const {fake: f2, ladderId} = await setup();
    const ladder = doc(f2, `ladders/${ladderId}`);
    assert.equal(ladder.status, "draft");
    assert.deepEqual((ladder.scoringProfile as DocData).bestOf, 1);
    assert.equal((ladder.scoringProfile as DocData).noAd, true);
    assert.equal(doc(f2, `ladders/${ladderId}/ladderEntries/a8`).position, 8);
  });

  it("importar exige conta nexaGO: linha só com nome é recusada e não gera convite", async () => {
    const {fake, ladderId} = await setup();
    await assert.rejects(
      organizer(fake, "importEntries", {
        ladderId, divisionId: "masculino", rows: [{name: "Sem Conta", category: "C"}],
      }),
      /conta na nexaGO/);
    assert.equal([...fake.store.keys()].some((k) => k.startsWith("ladderInvites/")), false);
    assert.equal(fake.store.has(`ladders/${ladderId}/ladderEntries/a8`), true);
  });

  it("convite criado antes da regra ainda guarda a posição se aceito antes da 1ª rodada", async () => {
    const {fake, ladderId} = await setup();
    fake.seedDoc(`ladders/${ladderId}/ladderEntries/inv_antigo`, {
      uid: null, divisionId: "masculino", category: "C", status: "invited", name: "Sem Conta",
      photoUrl: null, consecutiveWalkovers: 0, paidManually: false, history: [], position: 9,
    });
    fake.seedDoc("ladderInvites/tok-antigo", {ladderId, entryId: "inv_antigo", createdBy: "org"});
    fake.seedDoc("public_profiles/novo", {fullName: "Novo"});
    await athlete(fake, "novo", "join", {token: "tok-antigo"}, BEFORE_START + HOUR);
    const entry = doc(fake, `ladders/${ladderId}/ladderEntries/novo`);
    assert.equal(entry.status, "active");
    assert.equal(entry.position, 9);
    assert.equal(fake.store.has(`ladders/${ladderId}/ladderEntries/inv_antigo`), false);
    await assert.rejects(athlete(fake, "a1", "join", {token: "tok-antigo"}, BEFORE_START + HOUR), /Convite/);
  });

  it("rodada completa: agendamento, placar, contestação, W.O. automático e fechamento", async () => {
    const {fake, ladderId} = await setup();
    const published = await organizer(fake, "publishFirstRound", {ladderId}, W1.startsAtMs - HOUR);
    assert.equal(published.notifications.length, 8);
    const g1 = `ladders/${ladderId}/ladderGroups/1_masculino_1`;
    const g2 = `ladders/${ladderId}/ladderGroups/1_masculino_2`;
    assert.deepEqual(doc(fake, g1).athleteIds, ["a1", "a2", "a3", "a4"]);
    assert.equal((doc(fake, g1).games as unknown[]).length, 3);
    assert.equal(doc(fake, g1).responsibleId, "a4");

    // Grupo 1: a4 propõe, todos aceitam, a data fica marcada por consenso.
    const day2 = W1.startsAtMs + 30 * HOUR;
    const gameAt = W1.startsAtMs + 4 * 24 * HOUR + 19 * HOUR;
    await athlete(fake, "a4", "proposeDate", {ladderId, groupId: "1_masculino_1", startsAtMs: gameAt, place: "Arena"}, day2);
    const proposalId = String(((doc(fake, g1).proposals as DocData[])[0]!).id);
    for (const uid of ["a1", "a2", "a3"]) {
      await athlete(fake, uid, "answerProposal", {ladderId, groupId: "1_masculino_1", proposalId, answer: "yes"}, day2 + HOUR);
    }
    assert.deepEqual(doc(fake, g1).fixed, {proposalId, by: "consensus"});

    const score = [
      {sets: [{a: 6, b: 3}]},
      {sets: [{a: 6, b: 4}]},
      {sets: [{a: 5, b: 3}], interrupted: true},
    ];
    await assert.rejects(
      athlete(fake, "a1", "reportResult", {ladderId, groupId: "1_masculino_1", games: score}, gameAt - HOUR), /depois da data/);
    await assert.rejects(
      athlete(fake, "a5", "reportResult", {ladderId, groupId: "1_masculino_1", games: score}, gameAt + 3 * HOUR), /não está neste grupo/);
    await athlete(fake, "a1", "reportResult", {ladderId, groupId: "1_masculino_1", games: score}, gameAt + 3 * HOUR);
    assert.equal(doc(fake, g1).resultStatus, "reported");
    await athlete(fake, "a3", "contestResult", {ladderId, groupId: "1_masculino_1", reason: "foi 6x2"}, gameAt + 4 * HOUR);
    assert.equal(doc(fake, g1).resultStatus, "contested");
    await organizer(fake, "setResult", {ladderId, groupId: "1_masculino_1", games: score}, gameAt + 5 * HOUR);
    assert.equal(doc(fake, g1).resultStatus, "confirmed");

    // Grupo 2: ninguém propõe. Dia 3 lembra a8; fim do dia 5, a8 leva W.O.
    const reminder = await sweepLadder(db(fake), ladderId, W1.reminderAtMs + HOUR);
    assert.ok(reminder.some((n) => n.userId === "a8" && n.type === "ladder_schedule_reminder"));
    const wo = await sweepLadder(db(fake), ladderId, W1.proposalDeadlineMs + HOUR);
    assert.ok(wo.some((n) => n.userId === "a8" && n.type === "ladder_walkover"));
    assert.deepEqual(doc(fake, g2).walkovers, [{uid: "a8", reason: "no_proposal"}]);
    assert.equal(doc(fake, g2).nextSweepAt, null);

    // Aviso de pendências e fechamento automático às 12:00 da segunda seguinte.
    const pending = await sweepLadder(db(fake), ladderId, W1.pendingNoticeAtMs + HOUR);
    assert.deepEqual(pending.filter((n) => n.type === "ladder_round_pending"), []);
    const closed = await sweepLadder(db(fake), ladderId, W1.closesAtMs + 60_000);
    assert.ok(closed.some((n) => n.type === "ladder_round_published"));
    assert.equal(doc(fake, `ladders/${ladderId}`).currentRound, 2);
    assert.equal(doc(fake, `ladders/${ladderId}/ladderRounds/1`).status, "closed");
    assert.equal(doc(fake, g1).status, "closed");

    const a8 = doc(fake, `ladders/${ladderId}/ladderEntries/a8`);
    assert.equal(a8.consecutiveWalkovers, 1);
    assert.equal((a8.history as DocData[])[0]!.walkover, true);
    const positions = ATHLETES.map((uid) => doc(fake, `ladders/${ladderId}/ladderEntries/${uid}`).position as number);
    assert.deepEqual([...positions].sort((x, y) => x - y), [1, 2, 3, 4, 5, 6, 7, 8]);
    assert.ok(doc(fake, `ladders/${ladderId}/ladderGroups/2_masculino_1`));
    // Trava: com a rodada 2 já sendo fechada (sweeper), o botão do organizador recusa.
    const r2 = `ladders/${ladderId}/ladderRounds/2`;
    fake.seedDoc(r2, {...doc(fake, r2), status: "closing", closingAt: Timestamp.fromMillis(W1.closesAtMs + 2 * HOUR - 60_000)});
    await assert.rejects(organizer(fake, "closeRound", {ladderId}, W1.closesAtMs + 2 * HOUR), /sendo fechada/);
  });

  it("aviso de quem marca o jogo traz a data do prazo, em cada rodada", async () => {
    const {fake, ladderId} = await setup();
    const bodyFor = (notifications: readonly {userId: string; type: string; body: string}[], uid: string) =>
      notifications.find((n) => n.userId === uid && n.type === "ladder_round_published")?.body;

    // Publicada 12 dias antes de começar: "sexta" sozinho seria lido como a desta semana.
    const published = await organizer(fake, "publishFirstRound", {ladderId}, BEFORE_START);
    assert.equal(bodyFor(published.notifications, "a4"),
      "Você está no Grupo 1 e é quem marca o jogo. Proponha a data até sex, 05/02.");
    assert.equal(bodyFor(published.notifications, "a1"), "Você está no Grupo 1. Atleta a4 vai propor a data.");

    const closed = await sweepLadder(db(fake), ladderId, W1.closesAtMs + 60_000);
    const responsible = String(doc(fake, `ladders/${ladderId}/ladderGroups/2_masculino_1`).responsibleId);
    assert.match(bodyFor(closed, responsible) ?? "", /Proponha a data até sex, 26\/02\.$/);
  });

  it("cobrar data: avisa só quem marca o jogo, com o prazo, e no máximo uma vez a cada 24h", async () => {
    const {fake, ladderId} = await setup();
    await organizer(fake, "publishFirstRound", {ladderId}, BEFORE_START);
    const input = {ladderId, groupId: "1_masculino_1"};
    const path = `ladders/${ladderId}/ladderGroups/1_masculino_1`;
    const sweepBefore = doc(fake, path).nextSweepAt;
    const at = W1.startsAtMs + HOUR;

    const sent = await organizer(fake, "remindScheduler", input, at);
    assert.deepEqual(sent.notifications.map((n) => ({userId: n.userId, type: n.type, body: n.body, data: n.data})), [{
      userId: "a4",
      type: "ladder_schedule_reminder",
      body: "O organizador está cobrando a data do jogo do Grupo 1. Proponha até sex, 05/02 para não levar W.O.",
      data: {ladderId, groupId: "1_masculino_1"},
    }]);
    assert.deepEqual(sent.result, {remindedAtMs: at});
    assert.deepEqual(doc(fake, path).nextSweepAt, sweepBefore);

    await assert.rejects(organizer(fake, "remindScheduler", input, at + 24 * HOUR - 1), /menos de 24 horas/);
    // O limite é por grupo: o outro grupo pode ser cobrado.
    assert.equal((await organizer(fake, "remindScheduler", {ladderId, groupId: "1_masculino_2"}, at + HOUR)).notifications[0]?.userId, "a8");
    assert.equal((await organizer(fake, "remindScheduler", input, at + 24 * HOUR)).notifications.length, 1);
  });

  it("cobrar data: o lembrete automático do dia 3 conta no limite", async () => {
    const {fake, ladderId} = await setup();
    await organizer(fake, "publishFirstRound", {ladderId}, BEFORE_START);
    const swept = await sweepLadder(db(fake), ladderId, W1.reminderAtMs);
    assert.ok(swept.some((n) => n.userId === "a4" && n.type === "ladder_schedule_reminder"));
    await assert.rejects(
      organizer(fake, "remindScheduler", {ladderId, groupId: "1_masculino_1"}, W1.reminderAtMs + HOUR), /menos de 24 horas/);
  });

  it("cobrar data: recusa grupo com data proposta, prazo vencido e quem não é o organizador", async () => {
    const {fake, ladderId} = await setup();
    await organizer(fake, "publishFirstRound", {ladderId}, BEFORE_START);
    const g1 = {ladderId, groupId: "1_masculino_1"};
    const g2 = {ladderId, groupId: "1_masculino_2"};
    await assert.rejects(
      dispatchLadderAction(ORGANIZER_ACTIONS, db(fake), "outro", ORGANIZER, {action: "remindScheduler", ...g1}, W1.startsAtMs),
      /Só o organizador/);
    await athlete(fake, "a4", "proposeDate", {...g1, startsAtMs: W1.startsAtMs + 90 * HOUR, place: "Arena"}, W1.startsAtMs);
    await assert.rejects(organizer(fake, "remindScheduler", g1, W1.startsAtMs + HOUR), /já tem data proposta/);
    await assert.rejects(organizer(fake, "remindScheduler", g2, W1.proposalDeadlineMs), /prazo para propor/);
    await organizer(fake, "setWalkover", {...g2, athleteId: "a5", walkover: true}, W1.startsAtMs);
    await assert.rejects(organizer(fake, "remindScheduler", g2, W1.startsAtMs + HOUR), /teve W\.O\./);
    assert.equal(doc(fake, `ladders/${ladderId}/ladderGroups/1_masculino_2`).schedulerRemindedAt, null);
  });

  it("contatos do grupo só para quem é do grupo e para o organizador", async () => {
    const {fake, ladderId} = await setup();
    await organizer(fake, "publishFirstRound", {ladderId}, W1.startsAtMs - HOUR);
    const own = await athlete(fake, "a1", "groupContacts", {ladderId, groupId: "1_masculino_1"}, W1.startsAtMs);
    assert.equal((own.result.contacts as unknown[]).length, 3);
    await assert.rejects(athlete(fake, "a5", "groupContacts", {ladderId, groupId: "1_masculino_1"}, W1.startsAtMs), /só para o grupo/);
    const org = await dispatchLadderAction(ATHLETE_ACTIONS, db(fake), "org", ORGANIZER,
      {action: "groupContacts", ladderId, groupId: "1_masculino_1"}, W1.startsAtMs);
    assert.equal((org.result.contacts as unknown[]).length, 4);
  });
});
