import {after, before, describe, it} from "node:test";
import assert from "node:assert/strict";
import * as adminFirestore from "firebase-admin/firestore";
import type {Firestore} from "firebase-admin/firestore";
import {FakeFirestore} from "./fake-firestore.test-helper";
import {artifactsInscriptionsPath, artifactsMatchesPath, artifactsTeamsPath} from "./firebase-paths";
import {tryAwardLeagueStagePointsForMatch} from "./league-ranking";
import {onMatchLiveScoreChanged} from "./match-live-follow-notify";
import {isDuelMatch} from "./match-status";
import {advanceBracketWinnerInternal, shouldPropagateMatchAdvance} from "./organizer-match-ops";
import {shouldProcessRatingUpdate} from "./rating-engine";
import {isFinalMatchType} from "./tournament-completion";
import {shouldProcessTournamentMatchXp} from "./tournament-match-gamification";
import {tryAwardGlobalRankingForMatch} from "./tournament-ranking";

/**
 * DECISÃO DE PRODUTO: o Rei/Rainha da Praia não pontua ranking global, rating,
 * XP, liga nem palpites. Os lados são duplas de um jogo só (`kobside_…`), sem
 * doc em `teams`. Mas a partida segue sendo duelo para placar, mesa e W.O., e a
 * final fecha a categoria.
 */

const PROJECT_ID = "test-project";
const MATCHES = artifactsMatchesPath(PROJECT_ID);
const BEFORE = {matchType: "kob_final", status: "In Progress"};

const KOB_FINAL_COMPLETED = {
  matchType: "kob_final",
  status: "Completed",
  winnerId: "kobside_a_c",
  teamAId: "kobside_a_c",
  teamBId: "kobside_b_d",
  kobTeamIds: ["a", "c", "b", "d"],
  kobFinalists: {A: "a", B: "b"},
  isGroupMatch: false,
  tournamentId: "t1",
  categoryId: "rei",
  round: 1,
  matchNumber: 7,
};

/** O mesmo jogo como final comum: controle de que o cenário pontuaria. */
const FIXED_FINAL = {...KOB_FINAL_COMPLETED, matchType: "final", winnerId: "a", teamAId: "a", teamBId: "b"};

const asDb = (fake: FakeFirestore): Firestore => fake as unknown as Firestore;

/** Torneio de liga com quatro atletas pagos na categoria. */
function seededLeagueStage(): FakeFirestore {
  const fake = new FakeFirestore();
  fake.seedDoc("tournaments/t1", {
    leagueId: "l1",
    leagueStageId: "s1",
    leagueStageOrder: 1,
    sport: "beach_volleyball",
    categories: [{id: "rei"}],
  });
  fake.seedDoc("leagues/l1", {countingStagesMode: "all_stages"});
  for (const id of ["a", "b", "c", "d"]) {
    fake.seedDoc(`${artifactsTeamsPath(PROJECT_ID)}/${id}`, {memberUids: [`uid-${id}`], teamSize: 1});
    fake.seedDoc(`${artifactsInscriptionsPath(PROJECT_ID)}/i-${id}`, {
      tournamentId: "t1", categoryId: "rei", teamId: id, isPaid: true,
    });
  }
  return fake;
}

describe("Rei/Rainha da Praia não pontua", () => {
  it("não entra no rating nem no ranking global (mesmo predicado)", () => {
    assert.equal(shouldProcessRatingUpdate(BEFORE, KOB_FINAL_COMPLETED), false);
  });

  it("não gera XP nem pontua palpites (mesmo predicado)", () => {
    assert.equal(shouldProcessTournamentMatchXp(BEFORE, KOB_FINAL_COMPLETED), false);
  });

  it("não avança chave nem entra na liga", () => {
    assert.equal(shouldPropagateMatchAdvance(BEFORE, KOB_FINAL_COMPLETED), false);
  });

  it("uma final comum no mesmo torneio segue pontuando", () => {
    const beforeFinal = {matchType: "final", status: "In Progress"};
    assert.equal(shouldProcessRatingUpdate(beforeFinal, FIXED_FINAL), true);
    assert.equal(shouldProcessTournamentMatchXp(beforeFinal, FIXED_FINAL), true);
    assert.equal(shouldPropagateMatchAdvance(beforeFinal, FIXED_FINAL), true);
  });
});

// `declareMatchWalkover` chama liga e avanço direto, sem passar pelos predicados.
describe("chamadas diretas também não pontuam", () => {
  for (const [label, award] of [
    ["liga", tryAwardLeagueStagePointsForMatch],
    ["ranking global", tryAwardGlobalRankingForMatch],
  ] as const) {
    it(`${label}: partida de Rei não grava nada; a final comum grava`, async () => {
      const fake = seededLeagueStage();
      const docsBefore = fake.store.size;

      const kob = await award(asDb(fake), PROJECT_ID, {...KOB_FINAL_COMPLETED, id: "m1"});
      assert.deepEqual(kob, {awarded: false, teamsUpdated: 0});
      assert.equal(fake.store.size, docsBefore);

      const control = await award(asDb(fake), PROJECT_ID, {...FIXED_FINAL, id: "m1"});
      assert.equal(control.awarded, true);
    });
  }

  it("avanço legado não escreve a chave de lado em outro jogo da categoria", async () => {
    // A numeração é global e a rodada reinicia na 2ª fase: o jogo 7 (rodada 1)
    // aponta, pela conta legada, para o jogo 4 (rodada 2).
    const fake = new FakeFirestore();
    const other = {tournamentId: "t1", categoryId: "rei", round: 2, matchNumber: 4, teamAId: "", teamBId: ""};
    fake.seedDoc(`${MATCHES}/m4`, other);

    const result = await advanceBracketWinnerInternal(asDb(fake), PROJECT_ID, {
      ...KOB_FINAL_COMPLETED, matchType: "kob_round",
    });

    assert.deepEqual(result, {advanced: false});
    assert.deepEqual(fake.store.get(`${MATCHES}/m4`), other);
  });
});

describe("seguir ao vivo", () => {
  const original = adminFirestore.getFirestore;
  const mutable = adminFirestore as unknown as {getFirestore: () => Firestore};
  let firestoreCalls = 0;

  before(() => {
    mutable.getFirestore = () => {
      firestoreCalls += 1;
      return asDb(new FakeFirestore());
    };
  });
  after(() => {
    (adminFirestore as unknown as {getFirestore: typeof original}).getFirestore = original;
  });

  async function runScoreChange(match: Record<string, unknown>): Promise<number> {
    firestoreCalls = 0;
    const live = {...match, status: "In Progress", winnerId: ""};
    await onMatchLiveScoreChanged.run({
      params: {appId: PROJECT_ID, matchId: "m1"},
      // Sem mudança de placar: o controle chega ao banco e para na decisão, sem enviar push.
      data: {before: {data: () => live}, after: {data: () => live}},
    } as unknown as Parameters<typeof onMatchLiveScoreChanged.run>[0]);
    return firestoreCalls;
  }

  it("para antes de ler o banco na partida de Rei; o duelo comum segue", async () => {
    assert.equal(await runScoreChange(KOB_FINAL_COMPLETED), 0);
    assert.equal(await runScoreChange(FIXED_FINAL), 1);
  });
});

describe("mas a partida de Rei continua fazendo o resto", () => {
  it("é duelo para placar, mesa e W.O.", () => {
    assert.equal(isDuelMatch("kob_round"), true);
    assert.equal(isDuelMatch("kob_final"), true);
  });

  it("a final fecha a categoria; o jogo do rodízio não", () => {
    assert.equal(isFinalMatchType("kob_final"), true);
    assert.equal(isFinalMatchType("kob_round"), false);
  });
});
