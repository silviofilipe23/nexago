/**
 * Remanejamento principal ↔ qualify por nível (callables REAIS, `.run()`, contra o emulador do
 * Firestore): prévia e aplicação da "Distribuir por nível" e "Trocar com…" com os dois lados
 * cheios. Uso: `npm run test:callables`.
 */
import {beforeEach, test} from 'node:test';
import assert from 'node:assert/strict';
import {initializeApp} from 'firebase-admin/app';
import {getFirestore} from 'firebase-admin/firestore';

const PROJECT_ID = process.env.GCLOUD_PROJECT ?? 'nexago-callables-test';
if (!process.env.FIRESTORE_EMULATOR_HOST) {
  throw new Error('FIRESTORE_EMULATOR_HOST ausente — rode via `npm run test:callables`.');
}
initializeApp({projectId: PROJECT_ID});
const db = getFirestore();

const {organizerDistributeQualifyByLevel, organizerSwapQualifySides} =
  await import('../lib/organizer-qualify-rebalance.js');

const TID = 't1';
const MANAGER = 'uManager';
const MAIN = 'main';
const QUALIFY = 'q';
const BASE = `artifacts/${PROJECT_ID}/public/data`;

function run(fn, data) {
  return fn.run({auth: {uid: MANAGER, token: {}}, data, rawRequest: {headers: {}}, acceptsStreaming: false});
}

async function clearFirestore() {
  const url = `http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${PROJECT_ID}/databases/(default)/documents`;
  const res = await fetch(url, {method: 'DELETE'});
  if (!res.ok) throw new Error(`Falha ao limpar o emulador: ${res.status}`);
}

/** Dupla com os dois atletas no mesmo nível (código legado `level` do perfil). */
async function seedPair(categoryId, key, level, extra = {}) {
  const uids = [`${key}_a`, `${key}_b`];
  for (const uid of uids) await db.doc(`public_profiles/${uid}`).set({level});
  await db.doc(`${BASE}/teams/team_${key}`).set({
    tournamentId: TID, categoryId, player1Id: uids[0], player2Id: uids[1],
  });
  await db.doc(`${BASE}/inscriptions/insc_${key}`).set({
    tournamentId: TID, categoryId, teamId: `team_${key}`, isPaid: true, participantUids: uids, ...extra,
  });
}

/** Principal e qualify cheios (2 + 2): a mais forte está no qualify e a mais fraca na principal. */
async function seed({categoryOps} = {}) {
  await db.doc(`tournaments/${TID}`).set({
    managerId: MANAGER,
    name: 'Torneio com qualify',
    status: 'open',
    categories: [
      {id: MAIN, name: 'Open Masculino', maxTeams: 2},
      {id: QUALIFY, name: 'Open Masculino · Qualify', maxTeams: 2},
    ],
    qualify: {[QUALIFY]: {mainCategoryId: MAIN, spots: 2, directSpots: 2}},
    ...(categoryOps ? {categoryOps} : {}),
  });
  await seedPair(MAIN, 'm_low', 'iniciante_1');
  await seedPair(MAIN, 'm_mid', 'avancado_1');
  await seedPair(QUALIFY, 'q_top', 'open');
  await seedPair(QUALIFY, 'q_low', 'intermediario_1');
}

async function categoryOf(key) {
  return (await db.doc(`${BASE}/inscriptions/insc_${key}`).get()).data()?.categoryId;
}

async function rejectReason(promise) {
  try {
    await promise;
  } catch (error) {
    return error?.details?.reason ?? error?.code;
  }
  return undefined;
}

const EXPECTED = [
  {registrationId: 'insc_q_top', toSide: 'main'},
  {registrationId: 'insc_m_low', toSide: 'qualify'},
];

beforeEach(async () => {
  await clearFirestore();
});

test('prévia: a mais forte sobe, a mais fraca desce, sem gravar nada', async () => {
  await seed();
  const out = await run(organizerDistributeQualifyByLevel, {tournamentId: TID, categoryId: MAIN});
  assert.equal(out.applied, false);
  assert.deepEqual(out.moves.map((m) => ({registrationId: m.registrationId, toSide: m.toSide})), EXPECTED);
  assert.equal(out.moves[0].points, 14);
  assert.equal(out.moves[1].points, 2);
  assert.equal(await categoryOf('q_top'), QUALIFY);
});

test('aplicar a prévia move as duas duplas e as equipes, sem mexer no torneio', async () => {
  await seed();
  const out = await run(organizerDistributeQualifyByLevel, {
    tournamentId: TID, categoryId: QUALIFY, apply: true, expectedMoves: EXPECTED,
  });
  assert.equal(out.applied, true);
  assert.equal(await categoryOf('q_top'), MAIN);
  assert.equal(await categoryOf('m_low'), QUALIFY);
  assert.equal(await categoryOf('m_mid'), MAIN);
  assert.equal((await db.doc(`${BASE}/teams/team_q_top`).get()).data()?.categoryId, MAIN);
  const t = (await db.doc(`tournaments/${TID}`).get()).data();
  assert.deepEqual(t.qualify[QUALIFY], {mainCategoryId: MAIN, spots: 2, directSpots: 2});

  const again = await run(organizerDistributeQualifyByLevel, {tournamentId: TID, categoryId: MAIN});
  assert.deepEqual(again.moves, [], 'já distribuída: nada a mover');
});

test('prévia desatualizada é recusada e nada muda', async () => {
  await seed();
  assert.equal(await rejectReason(run(organizerDistributeQualifyByLevel, {
    tournamentId: TID, categoryId: MAIN, apply: true, expectedMoves: [EXPECTED[0]],
  })), 'plan_changed');
  assert.equal(await categoryOf('q_top'), QUALIFY);
});

test('distribuição recusa quando um atleta movido já tem inscrição do lado de destino', async () => {
  await seed();
  // m_low desceria para o qualify, mas um atleta dela já tem reserva (fila de espera) lá.
  await db.doc(`${BASE}/inscriptions/insc_x`).set({
    tournamentId: TID, categoryId: QUALIFY, participantUids: ['m_low_a'], waitlist: true,
  });
  assert.equal(await rejectReason(run(organizerDistributeQualifyByLevel, {tournamentId: TID, categoryId: MAIN})),
    'athlete_on_other_side');
});

test('aplicar com movimento repetido é recusado', async () => {
  await seed();
  assert.equal(await rejectReason(run(organizerDistributeQualifyByLevel, {
    tournamentId: TID, categoryId: MAIN, apply: true, expectedMoves: [EXPECTED[0], EXPECTED[0]],
  })), 'invalid-argument');
});

test('distribuição recusa com chave publicada', async () => {
  await seed({categoryOps: {[QUALIFY]: {bracketStatus: 'published'}}});
  assert.equal(await rejectReason(run(organizerDistributeQualifyByLevel, {tournamentId: TID, categoryId: MAIN})),
    'bracket_published');
});

test('troca com os dois lados cheios, mesmo invertendo o nível', async () => {
  await seed();
  const out = await run(organizerSwapQualifySides, {registrationId: 'insc_m_mid', otherRegistrationId: 'insc_q_low'});
  assert.equal(out.ok, true);
  assert.equal(await categoryOf('m_mid'), QUALIFY);
  assert.equal(await categoryOf('q_low'), MAIN);
  assert.equal((await db.doc(`${BASE}/teams/team_q_low`).get()).data()?.categoryId, MAIN);
});

test('troca recusa duas duplas do mesmo lado', async () => {
  await seed();
  assert.equal(await rejectReason(run(organizerSwapQualifySides, {
    registrationId: 'insc_m_low', otherRegistrationId: 'insc_m_mid',
  })), 'not_counterparts');
});

test('troca recusa atleta que já tem outra dupla do lado de destino', async () => {
  await seed();
  await db.doc(`${BASE}/inscriptions/insc_x`).set({
    tournamentId: TID, categoryId: QUALIFY, participantUids: ['m_low_a', 'outro'], waitlist: true,
  });
  assert.equal(await rejectReason(run(organizerSwapQualifySides, {
    registrationId: 'insc_m_low', otherRegistrationId: 'insc_q_low',
  })), 'athlete_on_other_side');
  assert.equal(await categoryOf('m_low'), MAIN);
});
