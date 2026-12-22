import {describe, it, afterEach} from "node:test";
import assert from "node:assert/strict";
import * as adminAuth from "firebase-admin/auth";
import {FieldValue, type Firestore} from "firebase-admin/firestore";
import {FakeFirestore, type DocData} from "./fake-firestore.test-helper";
import {
  bracketSlotRevertAction,
  revertMatchWalkoverCore,
  revertWalkoverFields,
} from "./match-walkover-revert";
import {withoutMatchStageResult} from "./league-ranking";
import {artifactsMatchesPath, getFirebaseProjectId} from "./firebase-paths";

/**
 * Reverter um W.O. lançado por engano: a partida volta a "agendada" e o que o
 * W.O. propagou (vaga na partida seguinte, campeão da final, XP, palpites,
 * pontos de liga) é desfeito. Mesmo padrão de `organizer-match-ops.revert-live.test.ts`.
 */

function db(fake: FakeFirestore): Firestore {
  return fake as unknown as Firestore;
}

function mockAuthUser(customClaims: Record<string, unknown> = {}): void {
  (adminAuth as unknown as {getAuth: () => {getUser: (uid: string) => Promise<{customClaims: Record<string, unknown>}>}}).getAuth =
    () => ({
      getUser: async () => ({customClaims}),
    });
}

const projectId = getFirebaseProjectId();
const matchesPath = artifactsMatchesPath(projectId);
const OWNER = "owner-1";

function isDelete(value: unknown): boolean {
  return value instanceof FieldValue && value.isEqual(FieldValue.delete());
}

/** W.O. pro time A (B ausente) na partida #1 da rodada 1. */
function woMatch(overrides: DocData = {}): DocData {
  return {
    tournamentId: "t1",
    categoryId: "c1",
    teamAId: "teamA",
    teamBId: "teamB",
    round: 1,
    matchNumber: 1,
    matchType: "Quarterfinal",
    status: "Completed",
    winnerId: "teamA",
    resultA: "W.O.",
    resultB: "0",
    queueStatus: "completed",
    checkIn: {teamA: {status: "present"}, teamB: {status: "wo"}},
    ...overrides,
  };
}

function seed(fake: FakeFirestore, match: DocData, tournament: DocData = {}): void {
  fake.seedDoc("tournaments/t1", {managerId: OWNER, name: "Copa Teste", ...tournament});
  fake.seedDoc(`${matchesPath}/m1`, match);
}

async function assertHttpsError(promise: Promise<unknown>, code: string): Promise<void> {
  await assert.rejects(promise, (err: {code?: string}) => {
    assert.equal(err.code, code, `esperava HttpsError ${code}, veio ${err.code}`);
    return true;
  });
}

describe("revertWalkoverFields", () => {
  it("volta a Scheduled sem vencedor, resultado nem check-in do W.O.", () => {
    const patch = revertWalkoverFields();
    assert.equal(patch.status, "Scheduled");
    for (const key of ["winnerId", "resultA", "resultB", "matchEndedAt", "queueStatus", "checkIn", "sets"]) {
      assert.ok(isDelete(patch[key]), `${key} precisa ser apagado`);
    }
  });
});

describe("bracketSlotRevertAction", () => {
  it("limpa a vaga que ainda não virou jogo", () => {
    assert.equal(bracketSlotRevertAction({teamAId: "teamA", status: "Scheduled"}, "teamAId", "teamA"), "clear");
  });
  it("ignora vaga que não tem a dupla do W.O.", () => {
    assert.equal(bracketSlotRevertAction({teamAId: "outra", status: "Scheduled"}, "teamAId", "teamA"), "skip");
  });
  it("bloqueia quando a dupla já está em quadra, jogando ou já jogou", () => {
    assert.equal(bracketSlotRevertAction({teamAId: "teamA", status: "In Progress"}, "teamAId", "teamA"), "blocked");
    assert.equal(bracketSlotRevertAction({teamAId: "teamA", status: "Completed"}, "teamAId", "teamA"), "blocked");
    assert.equal(
      bracketSlotRevertAction({teamAId: "teamA", status: "Scheduled", queueStatus: "on_court"}, "teamAId", "teamA"),
      "blocked",
    );
  });
});

describe("withoutMatchStageResult", () => {
  it("tira só a entrada do torneio carimbada com a partida", () => {
    const rows = [
      {tournamentId: "t1", matchId: "m1", points: 50},
      {tournamentId: "t0", matchId: "m9", points: 80},
    ];
    assert.deepEqual(withoutMatchStageResult(rows, "t1", "m1"), [{tournamentId: "t0", matchId: "m9", points: 80}]);
  });
  it("devolve o MESMO array quando não há o que tirar", () => {
    const rows = [{tournamentId: "t1", matchId: "m2", points: 50}];
    assert.equal(withoutMatchStageResult(rows, "t1", "m1"), rows);
  });
});

describe("revertMatchWalkoverCore", () => {
  afterEach(() => mockAuthUser({}));

  it("chave sem fiação: tira o vencedor da próxima partida e devolve o placeholder", async () => {
    const fake = new FakeFirestore();
    seed(fake, woMatch());
    fake.seedDoc(`${matchesPath}/m2`, {
      tournamentId: "t1", categoryId: "c1", round: 2, matchNumber: 1,
      status: "Scheduled", teamAId: "teamA", teamADescription: "Dupla A", teamBId: "",
    });

    const result = await revertMatchWalkoverCore(db(fake), OWNER, {matchId: "m1"});

    assert.equal(result.clearedSlots, 1);
    const match = fake.store.get(`${matchesPath}/m1`)!;
    assert.equal(match.status, "Scheduled");
    assert.ok(isDelete(match.winnerId));
    const next = fake.store.get(`${matchesPath}/m2`)!;
    assert.equal(next.teamAId, "");
    assert.equal(next.teamADescription, "Vencedor Jogo #1");
  });

  it("Rei/Rainha da Praia: reverte mesmo que a mesma dupla já tenha jogado no jogo que a conta antiga aponta", async () => {
    // Jogo 7 (2ª fase, rodada 1) → pela conta antiga, vaga A do jogo 4 (rodada 2),
    // que é um jogo encerrado da 1ª fase, com a mesma dupla.
    const kob = {matchType: "kob_round", teamAId: "kobside_a_c", teamBId: "kobside_b_d", winnerId: "kobside_a_c"};
    const fake = new FakeFirestore();
    seed(fake, woMatch({...kob, kobStage: 2, round: 1, matchNumber: 7}));
    const earlier = {...kob, tournamentId: "t1", categoryId: "c1", kobStage: 1, round: 2, matchNumber: 4, status: "Completed"};
    fake.seedDoc(`${matchesPath}/m4`, earlier);

    const result = await revertMatchWalkoverCore(db(fake), OWNER, {matchId: "m1"});

    assert.equal(result.clearedSlots, 0);
    assert.equal(fake.store.get(`${matchesPath}/m1`)!.status, "Scheduled");
    assert.equal(fake.store.get(`${matchesPath}/m1`)!.teamAId, "kobside_a_c");
    assert.deepEqual(fake.store.get(`${matchesPath}/m4`), earlier);
  });

  it("dupla eliminação: desfaz a vaga do vencedor E a do perdedor", async () => {
    const fake = new FakeFirestore();
    seed(fake, woMatch({
      matchType: "WB",
      winnerAdvance: {matchNumber: 5, teamSlot: "teamBId"},
      loserAdvance: {matchNumber: 7, teamSlot: "teamAId"},
    }));
    fake.seedDoc(`${matchesPath}/m5`, {tournamentId: "t1", categoryId: "c1", matchNumber: 5, status: "Scheduled", teamBId: "teamA"});
    fake.seedDoc(`${matchesPath}/m7`, {tournamentId: "t1", categoryId: "c1", matchNumber: 7, status: "Scheduled", teamAId: "teamB"});

    const result = await revertMatchWalkoverCore(db(fake), OWNER, {matchId: "m1"});

    assert.equal(result.clearedSlots, 2);
    assert.equal(fake.store.get(`${matchesPath}/m5`)!.teamBId, "");
    assert.equal(fake.store.get(`${matchesPath}/m5`)!.teamBDescription, "Vencedor Jogo #1");
    assert.equal(fake.store.get(`${matchesPath}/m7`)!.teamAId, "");
    assert.equal(fake.store.get(`${matchesPath}/m7`)!.teamADescription, "Perdedor Jogo #1");
  });

  it("recusa sem escrever nada quando a próxima partida já começou com a dupla", async () => {
    const fake = new FakeFirestore();
    seed(fake, woMatch());
    fake.seedDoc(`${matchesPath}/m2`, {
      tournamentId: "t1", categoryId: "c1", round: 2, matchNumber: 1, status: "In Progress", teamAId: "teamA",
    });

    await assertHttpsError(revertMatchWalkoverCore(db(fake), OWNER, {matchId: "m1"}), "failed-precondition");

    assert.equal(fake.store.get(`${matchesPath}/m1`)!.status, "Completed");
    assert.equal(fake.store.get(`${matchesPath}/m2`)!.teamAId, "teamA");
  });

  it("recusa partida encerrada com placar de verdade", async () => {
    const fake = new FakeFirestore();
    seed(fake, woMatch({resultA: "2", resultB: "0", sets: [{a: 21, b: 10}, {a: 21, b: 12}]}));

    await assertHttpsError(revertMatchWalkoverCore(db(fake), OWNER, {matchId: "m1"}), "failed-precondition");
  });

  it("recusa quem não gerencia o torneio", async () => {
    const fake = new FakeFirestore();
    seed(fake, woMatch());

    await assertHttpsError(revertMatchWalkoverCore(db(fake), "intruso", {matchId: "m1"}), "permission-denied");
  });

  it("final: tira o campeão da categoria e reabre o torneio encerrado", async () => {
    const fake = new FakeFirestore();
    seed(fake, woMatch({matchType: "Final"}), {
      listingStatus: "completed",
      status: "completed",
      categoryOps: {c1: {bracketStatus: "completed", championTeamId: "teamA"}},
    });

    await revertMatchWalkoverCore(db(fake), OWNER, {matchId: "m1"});

    const tournament = fake.store.get("tournaments/t1")!;
    const ops = (tournament.categoryOps as Record<string, Record<string, unknown>>).c1;
    assert.equal(ops.bracketStatus, "published");
    assert.ok(isDelete(ops.championTeamId));
    assert.equal(tournament.listingStatus, "closed");
    assert.equal(tournament.status, "closed");
  });

  it("final: torneio cancelado continua cancelado", async () => {
    const fake = new FakeFirestore();
    seed(fake, woMatch({matchType: "Final"}), {listingStatus: "cancelled"});

    await revertMatchWalkoverCore(db(fake), OWNER, {matchId: "m1"});

    assert.equal(fake.store.get("tournaments/t1")!.listingStatus, "cancelled");
  });

  it("grupo que fechou com o W.O.: o mata-mata volta a 'a definir'", async () => {
    const fake = new FakeFirestore();
    seed(fake, woMatch({isGroupMatch: true, matchType: "Group", poolId: "g1", round: 0}), {
      categoryOps: {c1: {groupsPreview: [{id: "g1", teamIds: ["teamA", "teamB"]}]}},
    });
    fake.seedDoc(`${matchesPath}/k1`, {
      tournamentId: "t1", categoryId: "c1", round: 1, matchNumber: 2, status: "Scheduled",
      teamAId: "teamA", teamAQualifier: {poolId: "g1", place: 1},
      teamBId: "teamB", teamBQualifier: {poolId: "g1", place: 2},
    });

    const result = await revertMatchWalkoverCore(db(fake), OWNER, {matchId: "m1"});

    assert.equal(result.clearedSlots, 2);
    const ko = fake.store.get(`${matchesPath}/k1`)!;
    assert.equal(ko.teamAId, "");
    assert.equal(ko.teamBId, "");
  });

  it("grupo: recusa se o mata-mata preenchido já começou", async () => {
    const fake = new FakeFirestore();
    seed(fake, woMatch({isGroupMatch: true, matchType: "Group", poolId: "g1", round: 0}), {
      categoryOps: {c1: {groupsPreview: [{id: "g1", teamIds: ["teamA", "teamB"]}]}},
    });
    fake.seedDoc(`${matchesPath}/k1`, {
      tournamentId: "t1", categoryId: "c1", round: 1, matchNumber: 2, status: "In Progress",
      teamAId: "teamA", teamAQualifier: {poolId: "g1", place: 1},
    });

    await assertHttpsError(revertMatchWalkoverCore(db(fake), OWNER, {matchId: "m1"}), "failed-precondition");
  });

  it("devolve o XP de vitória e o crédito de palpite que o W.O. rendeu", async () => {
    const fake = new FakeFirestore();
    seed(fake, woMatch());
    fake.seedDoc(`artifacts/${projectId}/public/data/teams/teamA`, {player1Id: "u1"});
    fake.seedDoc("users/u1/gamification/summary", {xp: 120, level: 1, totalGames: 3});
    fake.seedDoc("users/u1/gamification_events/tournament_match_m1", {xp: 50, matchId: "m1"});
    fake.seedDoc("tournamentPredictions/t1/entries/fan1", {score: 10, picks: {m1: "teamA"}});
    fake.seedDoc("users/fan1/gamification/summary", {xp: 30, level: 0});
    fake.seedDoc("users/fan1/gamification_events/bracket_prediction_m1_fan1", {xp: 10, scorePoints: 10});

    await revertMatchWalkoverCore(db(fake), OWNER, {matchId: "m1"});

    const athlete = fake.store.get("users/u1/gamification/summary")!;
    assert.equal(athlete.xp, 70);
    assert.equal(athlete.level, 0);
    assert.equal(athlete.totalGames, 2);
    assert.equal(fake.store.has("users/u1/gamification_events/tournament_match_m1"), false);

    assert.equal(fake.store.get("users/fan1/gamification/summary")!.xp, 20);
    assert.equal(fake.store.has("users/fan1/gamification_events/bracket_prediction_m1_fan1"), false);
    const entry = fake.store.get("tournamentPredictions/t1/entries/fan1")!;
    assert.ok(entry.score instanceof FieldValue && entry.score.isEqual(FieldValue.increment(-10)));
  });

  it("tira os pontos de liga que a partida deu às duas duplas", async () => {
    const fake = new FakeFirestore();
    seed(fake, woMatch(), {leagueId: "L1"});
    fake.seedDoc("leagues/L1", {countingStagesMode: "all_stages"});
    const teamDoc = `artifacts/${projectId}/public/data/leagueTeamRankings/L1_c1_teamB`;
    fake.seedDoc(teamDoc, {
      stageResults: [
        {tournamentId: "t1", matchId: "m1", points: 40},
        {tournamentId: "t0", matchId: "x", points: 100},
      ],
      totalPoints: 140,
    });

    await revertMatchWalkoverCore(db(fake), OWNER, {matchId: "m1"});

    const ranking = fake.store.get(teamDoc)!;
    assert.deepEqual(ranking.stageResults, [{tournamentId: "t0", matchId: "x", points: 100}]);
    assert.equal(ranking.totalPoints, 100);
  });
});
