import assert from "node:assert/strict";
import {test} from "node:test";
import * as adminFirestore from "firebase-admin/firestore";
import {HttpsError} from "firebase-functions/v2/https";

import {FakeFirestore} from "./fake-firestore.test-helper";
import {artifactsMatchesPath, getFirebaseProjectId} from "./firebase-paths";
import {
  assertPickIsAllowed,
  bracketPredictionEntryPath,
  bracketPredictionEventId,
  buildPredictionEntryPatch,
  comparePredictionRanking,
  computeChampionPickPoints,
  computeMatchPickPoints,
  processBracketPredictionScoring,
  rankPredictionEntries,
  revokeBracketPredictionCredits,
  snapshotPredictionRanks,
  submitBracketPrediction,
  CHAMPION_PICK_POINTS,
  MATCH_PICK_POINTS,
  RANK_SNAPSHOT_BATCH_SIZE,
  XP_PREDICTION_CHAMPION_CORRECT,
  XP_PREDICTION_MATCH_CORRECT,
  type PredictionRankingEntry,
} from "./tournament-predictions";

function assertThrowsHttpsError(fn: () => void, code: string): void {
  try {
    fn();
  } catch (error) {
    assert.ok(error instanceof HttpsError, "esperava HttpsError");
    assert.equal((error as HttpsError).code, code);
    return;
  }
  assert.fail("esperava que a função lançasse HttpsError");
}

// —— assertPickIsAllowed: pick aceito enquanto Scheduled ——

test("assertPickIsAllowed aceita pick em partida Scheduled pertencente ao torneio", () => {
  assert.doesNotThrow(() =>
    assertPickIsAllowed(
      {tournamentId: "t1", status: "Scheduled", teamAId: "team-a", teamBId: "team-b"},
      "t1",
      "team-a",
    ),
  );
});

test("assertPickIsAllowed aceita escolha do time B", () => {
  assert.doesNotThrow(() =>
    assertPickIsAllowed(
      {tournamentId: "t1", status: "Scheduled", teamAId: "team-a", teamBId: "team-b"},
      "t1",
      "team-b",
    ),
  );
});

test("assertPickIsAllowed recusa partida do Rei/Rainha da Praia, que não vale palpite", () => {
  assertThrowsHttpsError(
    () =>
      assertPickIsAllowed(
        {
          tournamentId: "t1", status: "Scheduled", matchType: "kob_round",
          teamAId: "kobside_a_c", teamBId: "kobside_b_d",
        },
        "t1",
        "kobside_a_c",
      ),
    "failed-precondition",
  );
});

// —— pick rejeitado após início da partida ——

test("assertPickIsAllowed rejeita partida In Progress", () => {
  assertThrowsHttpsError(
    () =>
      assertPickIsAllowed(
        {tournamentId: "t1", status: "In Progress", teamAId: "team-a", teamBId: "team-b"},
        "t1",
        "team-a",
      ),
    "failed-precondition",
  );
});

test("assertPickIsAllowed rejeita partida Completed", () => {
  assertThrowsHttpsError(
    () =>
      assertPickIsAllowed(
        {tournamentId: "t1", status: "Completed", teamAId: "team-a", teamBId: "team-b"},
        "t1",
        "team-a",
      ),
    "failed-precondition",
  );
});

test("assertPickIsAllowed rejeita partida inexistente", () => {
  assertThrowsHttpsError(
    () => assertPickIsAllowed(undefined, "t1", "team-a"),
    "not-found",
  );
});

test("assertPickIsAllowed rejeita partida de outro torneio", () => {
  assertThrowsHttpsError(
    () =>
      assertPickIsAllowed(
        {tournamentId: "t2", status: "Scheduled", teamAId: "team-a", teamBId: "team-b"},
        "t1",
        "team-a",
      ),
    "invalid-argument",
  );
});

test("assertPickIsAllowed rejeita id de vencedor que não é nenhum dos dois competidores", () => {
  assertThrowsHttpsError(
    () =>
      assertPickIsAllowed(
        {tournamentId: "t1", status: "Scheduled", teamAId: "team-a", teamBId: "team-b"},
        "t1",
        "team-c",
      ),
    "invalid-argument",
  );
});

// —— pontuação correta quando resultado bate/não bate com o palpite ——

test("computeMatchPickPoints soma pontos quando o palpite acerta o vencedor", () => {
  assert.equal(
    computeMatchPickPoints({picks: {"m1": "team-a"}}, "m1", "team-a"),
    MATCH_PICK_POINTS,
  );
});

test("computeMatchPickPoints não soma pontos quando o palpite erra o vencedor", () => {
  assert.equal(
    computeMatchPickPoints({picks: {"m1": "team-b"}}, "m1", "team-a"),
    0,
  );
});

test("computeMatchPickPoints não soma pontos quando não há palpite para a partida", () => {
  assert.equal(computeMatchPickPoints({picks: {}}, "m1", "team-a"), 0);
  assert.equal(computeMatchPickPoints({}, "m1", "team-a"), 0);
});

// —— bônus de campeão: o palpite dado em CADA final ——

test("computeChampionPickPoints paga o bônus pelo palpite dado naquela final", () => {
  assert.equal(
    computeChampionPickPoints({picks: {"final-a": "team-a"}}, "final-a", true, "team-a"),
    CHAMPION_PICK_POINTS,
  );
});

test("torneio com duas finais: cada final paga o bônus pelo próprio palpite", () => {
  // O app e o portal gravam em `championPick` o palpite de UMA das finais.
  const entry = {picks: {"final-a": "team-a", "final-b": "team-c"}, championPick: "team-a"};
  assert.equal(computeChampionPickPoints(entry, "final-a", true, "team-a"), CHAMPION_PICK_POINTS);
  assert.equal(computeChampionPickPoints(entry, "final-b", true, "team-c"), CHAMPION_PICK_POINTS);
});

test("palpite errado na final não leva bônus, mesmo com championPick apontando o vencedor", () => {
  const entry = {picks: {"final-b": "team-d"}, championPick: "team-c"};
  assert.equal(computeChampionPickPoints(entry, "final-b", true, "team-c"), 0);
});

test("sem palpite naquela final, vale o championPick já gravado", () => {
  assert.equal(
    computeChampionPickPoints({championPick: "team-a"}, "final-a", true, "team-a"),
    CHAMPION_PICK_POINTS,
  );
  assert.equal(
    computeChampionPickPoints({picks: {"outra": "team-a"}, championPick: "team-a"}, "final-a", true, "team-a"),
    CHAMPION_PICK_POINTS,
  );
});

test("computeChampionPickPoints não soma bônus fora da final mesmo acertando o palpite", () => {
  const entry = {picks: {"semi": "team-a"}, championPick: "team-a"};
  assert.equal(computeChampionPickPoints(entry, "semi", false, "team-a"), 0);
});

test("computeChampionPickPoints não soma bônus quando erra o campeão", () => {
  assert.equal(
    computeChampionPickPoints({picks: {"final-a": "team-b"}}, "final-a", true, "team-a"),
    0,
  );
  assert.equal(computeChampionPickPoints({championPick: "team-b"}, "final-a", true, "team-a"), 0);
});

test("computeChampionPickPoints não soma bônus sem palpite nem championPick", () => {
  assert.equal(computeChampionPickPoints({}, "final-a", true, "team-a"), 0);
  assert.equal(computeChampionPickPoints({picks: {"final-a": "  "}}, "final-a", true, "team-a"), 0);
});

// —— formato gravado no doc de entrada ——

test("buildPredictionEntryPatch grava picks como MAPA aninhado, não como campo com ponto no nome", () => {
  const patch = buildPredictionEntryPatch({
    userId: "u1",
    picks: {m1: "team-a", m2: "team-b"},
    isNewEntry: true,
  });

  // Regressão: `set(..., {merge: true})` NÃO interpreta pontos como caminho de
  // campo (só `update()` faz isso). Um patch com a chave `picks.m1` criava um
  // campo de nome literal "picks.m1" e o mapa `picks` nunca existia — o app
  // lia `data['picks']` vazio e o palpite "sumia" ao reabrir a tela.
  assert.deepEqual(patch.picks, {m1: "team-a", m2: "team-b"});
  for (const key of Object.keys(patch)) {
    assert.ok(
      !key.includes("."),
      `chave de topo "${key}" tem ponto — viraria um campo literal no Firestore`,
    );
  }
});

test("buildPredictionEntryPatch omite `picks` quando não há pick novo", () => {
  const patch = buildPredictionEntryPatch({
    userId: "u1",
    picks: {},
    championPick: "team-a",
    isNewEntry: false,
  });

  // Um `picks: {}` explícito entra no document mask como o caminho `picks` e
  // o merge SUBSTITUIRIA o mapa inteiro por vazio, apagando os palpites já
  // salvos (ex.: envio só do campeão depois que a final travou).
  assert.ok(!("picks" in patch), "não deve enviar `picks` vazio");
  assert.equal(patch.championPick, "team-a");
});

test("buildPredictionEntryPatch só inicializa score/submittedAt em entrada nova", () => {
  const novo = buildPredictionEntryPatch({
    userId: "u1",
    picks: {m1: "team-a"},
    isNewEntry: true,
  });
  assert.equal(novo.score, 0);
  assert.ok("submittedAt" in novo);

  const existente = buildPredictionEntryPatch({
    userId: "u1",
    picks: {m1: "team-a"},
    isNewEntry: false,
  });
  // Reescrever score zeraria os pontos já creditados pelo trigger.
  assert.ok(!("score" in existente));
  assert.ok(!("submittedAt" in existente));
  assert.equal(existente.userId, "u1");
});

test("buildPredictionEntryPatch omite championPick quando não informado", () => {
  const patch = buildPredictionEntryPatch({
    userId: "u1",
    picks: {m1: "team-a"},
    isNewEntry: false,
  });
  assert.ok(!("championPick" in patch));
});

// —— helpers de path/ids ——

test("bracketPredictionEntryPath monta o caminho do doc de entrada", () => {
  assert.equal(
    bracketPredictionEntryPath(" t1 ", " u1 "),
    "tournamentPredictions/t1/entries/u1",
  );
});

test("bracketPredictionEventId é estável e determinístico por (match, usuário)", () => {
  assert.equal(
    bracketPredictionEventId(" m1 ", " u1 "),
    "bracket_prediction_m1_u1",
  );
  assert.equal(
    bracketPredictionEventId("m1", "u1"),
    bracketPredictionEventId("m1", "u1"),
  );
});

// —— ordem canônica do ranking (tem de bater com web e app) ——

function entry(
  userId: string,
  score: number,
  picksCount = 0,
): PredictionRankingEntry {
  return {userId, score, picksCount};
}

test("comparePredictionRanking ordena por pontuação decrescente", () => {
  assert.ok(comparePredictionRanking(entry("a", 10), entry("b", 4)) < 0);
  assert.ok(comparePredictionRanking(entry("a", 4), entry("b", 10)) > 0);
});

test("comparePredictionRanking desempata por número de palpites", () => {
  assert.ok(comparePredictionRanking(entry("a", 5, 9), entry("b", 5, 3)) < 0);
});

// O desempate por id compara code units, nunca `localeCompare`: uids do Firebase
// misturam maiúsculas e minúsculas, e `localeCompare` põe 'a' antes de 'B'
// enquanto o `compareTo` do Dart (app) põe 'B' antes de 'a'.
test("comparePredictionRanking desempata por id em code unit, não por locale", () => {
  assert.ok(comparePredictionRanking(entry("B1", 5, 2), entry("a1", 5, 2)) < 0);
  assert.equal("B1".localeCompare("a1") > 0, true, "premissa: localeCompare discordaria");
});

test("rankPredictionEntries numera as posições de 1 a N", () => {
  const ranks = rankPredictionEntries([
    entry("meio", 5, 4),
    entry("topo", 9, 2),
    entry("fundo", 1, 7),
  ]);
  assert.equal(ranks.get("topo"), 1);
  assert.equal(ranks.get("meio"), 2);
  assert.equal(ranks.get("fundo"), 3);
});

// —— foto das posições ——

interface FakeWrite {
  path: string;
  data: Record<string, unknown>;
}

function fakeDb(): {db: unknown; writes: FakeWrite[]; commits: number} {
  const writes: FakeWrite[] = [];
  const state = {commits: 0};
  const db = {
    doc: (path: string) => ({path}),
    batch: () => ({
      set: (ref: {path: string}, data: Record<string, unknown>) => {
        writes.push({path: ref.path, data});
      },
      commit: async () => {
        state.commits++;
      },
    }),
  };
  return {
    db,
    writes,
    get commits() {
      return state.commits;
    },
  } as {db: unknown; writes: FakeWrite[]; commits: number};
}

test("snapshotPredictionRanks grava previousRank em TODAS as entries", async () => {
  const fake = fakeDb();
  await snapshotPredictionRanks(fake.db as never, {
    tournamentId: "t1",
    entries: [entry("u-topo", 9), entry("u-meio", 5), entry("u-fundo", 0)],
  });

  assert.equal(fake.writes.length, 3, "quem não pontuou também muda de posição");
  const byPath = new Map(fake.writes.map((w) => [w.path, w.data]));
  assert.equal(byPath.get("tournamentPredictions/t1/entries/u-topo")?.previousRank, 1);
  assert.equal(byPath.get("tournamentPredictions/t1/entries/u-meio")?.previousRank, 2);
  assert.equal(byPath.get("tournamentPredictions/t1/entries/u-fundo")?.previousRank, 3);
});

test("snapshotPredictionRanks não grava a posição atual, só a anterior", async () => {
  const fake = fakeDb();
  await snapshotPredictionRanks(fake.db as never, {
    tournamentId: "t1",
    entries: [entry("u1", 3)],
  });
  assert.deepEqual(Object.keys(fake.writes[0].data).sort(), ["previousRank", "rankUpdatedAt"]);
});

test("snapshotPredictionRanks fatia em lotes abaixo do limite do Firestore", async () => {
  const fake = fakeDb();
  const entries = Array.from({length: RANK_SNAPSHOT_BATCH_SIZE + 10}, (_, i) =>
    entry(`u${String(i).padStart(4, "0")}`, i),
  );
  await snapshotPredictionRanks(fake.db as never, {tournamentId: "t1", entries});

  assert.equal(fake.writes.length, entries.length);
  assert.equal(fake.commits, 2);
});

test("snapshotPredictionRanks ignora torneio ou lista vazios", async () => {
  const fake = fakeDb();
  await snapshotPredictionRanks(fake.db as never, {tournamentId: "  ", entries: [entry("u1", 1)]});
  await snapshotPredictionRanks(fake.db as never, {tournamentId: "t1", entries: []});
  assert.equal(fake.writes.length, 0);
  assert.equal(fake.commits, 0);
});

// ─────────────── submitBracketPrediction com partidas de Rei/Rainha ───────────────

const PREDICTION_MATCHES = artifactsMatchesPath(getFirebaseProjectId());

async function submitPicks(picks: Record<string, string>, championPick?: string) {
  const fake = new FakeFirestore();
  const match = {tournamentId: "t1", status: "Scheduled", teamAId: "dupla1", teamBId: "dupla2"};
  fake.seedDoc(`${PREDICTION_MATCHES}/comum`, {...match, matchType: "Final"});
  fake.seedDoc(`${PREDICTION_MATCHES}/iniciada`, {...match, matchType: "Final", status: "In Progress"});
  for (const id of ["rei1", "rei2"]) {
    fake.seedDoc(`${PREDICTION_MATCHES}/${id}`, {
      ...match, matchType: "kob_round", teamAId: "kobside_a_c", teamBId: "kobside_b_d",
    });
  }
  const mutable = adminFirestore as unknown as {getFirestore: unknown};
  const original = mutable.getFirestore;
  mutable.getFirestore = () => fake;
  try {
    const result = await submitBracketPrediction.run({
      auth: {uid: "u1", token: {}}, data: {tournamentId: "t1", picks, championPick},
    } as unknown as Parameters<typeof submitBracketPrediction.run>[0]);
    return {result, entry: fake.store.get("tournamentPredictions/t1/entries/u1")};
  } catch (error) {
    assert.equal(fake.store.has("tournamentPredictions/t1/entries/u1"), false, "recusa não grava");
    throw error;
  } finally {
    mutable.getFirestore = original;
  }
}

test("palpite em partida de Rei é descartado e os demais do lote são gravados", async () => {
  const {result, entry: saved} = await submitPicks({rei1: "kobside_a_c", comum: "dupla2"});
  assert.deepEqual(result, {ok: true, picks: {comum: "dupla2"}, championPick: null});
  assert.deepEqual(saved?.picks, {comum: "dupla2"});
});

test("lote só de partidas de Rei é recusado; com palpite de campeão, o campeão é gravado", async () => {
  const onlyKob = {rei1: "kobside_a_c", rei2: "kobside_b_d"};
  await assert.rejects(submitPicks(onlyKob), (error: {code?: string; details?: {reason?: string}}) => {
    assert.equal(error.code, "failed-precondition");
    assert.equal(error.details?.reason, "kob_no_predictions");
    return true;
  });
  const {result, entry: saved} = await submitPicks(onlyKob, "dupla1");
  assert.deepEqual(result, {ok: true, picks: {}, championPick: "dupla1"});
  assert.equal(saved?.championPick, "dupla1");
  assert.ok(!("picks" in (saved ?? {})));
});

test("os outros motivos de recusa continuam derrubando o lote", async () => {
  await assert.rejects(
    submitPicks({comum: "dupla1", iniciada: "dupla1", rei1: "kobside_a_c"}),
    (error: {code?: string}) => error.code === "failed-precondition",
  );
  await assert.rejects(
    submitPicks({comum: "dupla1", inexistente: "dupla1"}),
    (error: {code?: string}) => error.code === "not-found",
  );
});

// ─────────────── pontuação das finais (torneio com várias categorias) ───────────────

const FINAL_POINTS = MATCH_PICK_POINTS + CHAMPION_PICK_POINTS;
const FINAL_XP = XP_PREDICTION_MATCH_CORRECT + XP_PREDICTION_CHAMPION_CORRECT;
const ENTRY_PATH = "tournamentPredictions/t1/entries/u1";
const SUMMARY_PATH = "users/u1/gamification/summary";

function finalEventPath(matchId: string): string {
  return `users/u1/gamification_events/${bracketPredictionEventId(matchId, "u1")}`;
}

/** Entrada de quem palpitou nas duas finais; `championPick` é o palpite de uma só. */
function seedTwoFinalsEntry(extra: Record<string, unknown> = {}): FakeFirestore {
  const fake = new FakeFirestore({applyFieldTransforms: true});
  fake.seedDoc(ENTRY_PATH, {
    userId: "u1",
    score: 0,
    picks: {"final-a": "dupla-a1", "final-b": "dupla-b1"},
    championPick: "dupla-a1",
    ...extra,
  });
  return fake;
}

async function completeFinal(fake: FakeFirestore, matchId: string, winnerId: string): Promise<void> {
  await processBracketPredictionScoring({
    db: fake as never,
    matchId,
    match: {tournamentId: "t1", matchType: "Final", status: "Completed", winnerId},
  });
}

test("acertar as duas finais do torneio vale 1 + 3 em cada uma", async () => {
  const fake = seedTwoFinalsEntry();

  await completeFinal(fake, "final-a", "dupla-a1");
  await completeFinal(fake, "final-b", "dupla-b1");

  assert.equal(fake.store.get(ENTRY_PATH)?.score, 2 * FINAL_POINTS);
  assert.equal(fake.store.get(SUMMARY_PATH)?.xp, 2 * FINAL_XP);
  assert.equal(fake.store.get(finalEventPath("final-b"))?.scorePoints, FINAL_POINTS);
});

test("errar uma das finais não tira o bônus da outra", async () => {
  const fake = seedTwoFinalsEntry();

  await completeFinal(fake, "final-a", "dupla-a2");
  await completeFinal(fake, "final-b", "dupla-b1");

  assert.equal(fake.store.get(ENTRY_PATH)?.score, FINAL_POINTS);
  assert.equal(fake.store.has(finalEventPath("final-a")), false);
});

test("reentrega do trigger não pontua a final duas vezes", async () => {
  const fake = seedTwoFinalsEntry();

  await completeFinal(fake, "final-b", "dupla-b1");
  await completeFinal(fake, "final-b", "dupla-b1");

  assert.equal(fake.store.get(ENTRY_PATH)?.score, FINAL_POINTS);
  assert.equal(fake.store.get(SUMMARY_PATH)?.xp, FINAL_XP);
});

test("final que pagou só o acerto recebe a diferença do bônus ao ser repontuada", async () => {
  // Como ficou quem acertou a segunda final antes da correção: 1 ponto e 10 de XP.
  const fake = seedTwoFinalsEntry({score: FINAL_POINTS + MATCH_PICK_POINTS});
  fake.seedDoc(SUMMARY_PATH, {xp: FINAL_XP + XP_PREDICTION_MATCH_CORRECT, level: 0});
  fake.seedDoc(finalEventPath("final-b"), {
    type: "BRACKET_PREDICTION_CORRECT",
    matchId: "final-b",
    tournamentId: "t1",
    scorePoints: MATCH_PICK_POINTS,
    xp: XP_PREDICTION_MATCH_CORRECT,
  });

  await completeFinal(fake, "final-b", "dupla-b1");
  await completeFinal(fake, "final-b", "dupla-b1");

  assert.equal(fake.store.get(ENTRY_PATH)?.score, 2 * FINAL_POINTS);
  assert.equal(fake.store.get(SUMMARY_PATH)?.xp, 2 * FINAL_XP);
  // O evento passa a registrar o total pago: é dele que a reversão de W.O. lê o que desfazer.
  assert.equal(fake.store.get(finalEventPath("final-b"))?.scorePoints, FINAL_POINTS);
  assert.equal(fake.store.get(finalEventPath("final-b"))?.xp, FINAL_XP);
});

test("evento sem o valor pago registrado não recebe complemento", async () => {
  const fake = seedTwoFinalsEntry({score: MATCH_PICK_POINTS});
  fake.seedDoc(finalEventPath("final-b"), {type: "BRACKET_PREDICTION_CORRECT", matchId: "final-b"});

  await completeFinal(fake, "final-b", "dupla-b1");

  assert.equal(fake.store.get(ENTRY_PATH)?.score, MATCH_PICK_POINTS);
});

test("reverter a final desfaz tudo o que ela pagou, inclusive o complemento do bônus", async () => {
  const fake = seedTwoFinalsEntry({score: MATCH_PICK_POINTS});
  fake.seedDoc(SUMMARY_PATH, {xp: XP_PREDICTION_MATCH_CORRECT, level: 0});
  fake.seedDoc(finalEventPath("final-b"), {
    type: "BRACKET_PREDICTION_CORRECT",
    matchId: "final-b",
    tournamentId: "t1",
    scorePoints: MATCH_PICK_POINTS,
    xp: XP_PREDICTION_MATCH_CORRECT,
  });
  await completeFinal(fake, "final-b", "dupla-b1");

  const revoked = await revokeBracketPredictionCredits({db: fake as never, matchId: "final-b", tournamentId: "t1"});

  assert.equal(revoked, 1);
  assert.equal(fake.store.get(ENTRY_PATH)?.score, 0);
  assert.equal(fake.store.get(SUMMARY_PATH)?.xp, 0);
  assert.equal(fake.store.has(finalEventPath("final-b")), false);
});

test("final do Rei/Rainha da Praia não pontua palpite, nem ao repontuar à mão", async () => {
  // O trigger já barra pelo tipo; o script de repontuação chama a função direto.
  const fake = seedTwoFinalsEntry({picks: {"final-rei": "kobside_a_c"}, championPick: "kobside_a_c"});

  await processBracketPredictionScoring({
    db: fake as never,
    matchId: "final-rei",
    match: {tournamentId: "t1", matchType: "kob_final", status: "Completed", winnerId: "kobside_a_c"},
  });

  assert.equal(fake.store.get(ENTRY_PATH)?.score, 0);
  assert.equal(fake.store.has(finalEventPath("final-rei")), false);
});
