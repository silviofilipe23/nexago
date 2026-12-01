/**
 * Fluxo do qualify ponta a ponta (callables REAIS, `.run()`, contra o emulador do Firestore):
 * principal bloqueada enquanto o qualify não acaba, chave do qualify, promoção dos vencedores,
 * regeração do qualify devolvendo as vagas, chave da principal e trava depois de publicada.
 *
 * Uso: `npm run test:callables`.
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

const {generateCategoryBracket} = await import('../lib/organizer-category-ops.js');
const {organizerPromoteQualifiers} = await import('../lib/qualify-promotion.js');

const TID = 't1';
const MANAGER = 'uManager';
const MAIN = 'main';
const QUALIFY = 'q';
const MAIN_MAX_TEAMS = 12;
const BASE = `artifacts/${PROJECT_ID}/public/data`;

function call(fn, data) {
  return fn.run({auth: {uid: MANAGER, token: {}}, data, rawRequest: {headers: {}}, acceptsStreaming: false});
}

async function clearFirestore() {
  const url = `http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${PROJECT_ID}/databases/(default)/documents`;
  const res = await fetch(url, {method: 'DELETE'});
  if (!res.ok) throw new Error(`Falha ao limpar o emulador: ${res.status}`);
}

async function seedTeamWithInscription(categoryId, key) {
  const teamId = `team_${key}`;
  await db.doc(`${BASE}/teams/${teamId}`).set({
    name: `Dupla ${key}`, categoryId, participantUids: [`${key}_a`, `${key}_b`],
  });
  await db.doc(`${BASE}/inscriptions/insc_${key}`).set({
    tournamentId: TID, categoryId, teamId, isPaid: true, waitlist: false,
    participantUids: [`${key}_a`, `${key}_b`],
  });
}

async function seed() {
  await db.doc(`tournaments/${TID}`).set({
    managerId: MANAGER,
    name: 'Torneio com qualify',
    status: 'open',
    categories: [
      {id: MAIN, name: 'Principal', maxTeams: MAIN_MAX_TEAMS},
      {id: QUALIFY, name: 'Qualify', maxTeams: 8},
    ],
    qualify: {[QUALIFY]: {mainCategoryId: MAIN, spots: 4, directSpots: MAIN_MAX_TEAMS}},
  });
  for (let i = 1; i <= 8; i++) await seedTeamWithInscription(QUALIFY, `q${i}`);
  for (let i = 1; i <= 4; i++) await seedTeamWithInscription(MAIN, `m${i}`);
}

async function rejectReason(promise) {
  try {
    await promise;
  } catch (error) {
    return error?.details?.reason;
  }
  return undefined;
}

async function qualifyMatches() {
  const snap = await db.collection(`${BASE}/matches`)
    .where('tournamentId', '==', TID).where('categoryId', '==', QUALIFY).get();
  return snap.docs;
}

/** Fecha as partidas do qualify dando a vitória ao lado A. */
async function completeQualifyMatches() {
  for (const doc of await qualifyMatches()) {
    await doc.ref.update({status: 'Completed', winnerId: doc.data().teamAId});
  }
}

async function promotedInMain() {
  const snap = await db.collection(`${BASE}/inscriptions`)
    .where('tournamentId', '==', TID).where('categoryId', '==', MAIN).get();
  return snap.docs.filter((d) => d.data().createdVia === 'qualify');
}

async function tournament() {
  return (await db.doc(`tournaments/${TID}`).get()).data();
}

function mainCapacity(data) {
  return data.categories.find((c) => c.id === MAIN).maxTeams;
}

beforeEach(async () => {
  await clearFirestore();
  await seed();
});

test('fluxo completo: qualify, promoção, regeração, chave principal e trava', async () => {
  // 1. A principal espera o qualify.
  const pending = await rejectReason(call(generateCategoryBracket, {
    tournamentId: TID, categoryId: MAIN, format: 'single_elimination',
  }));
  assert.equal(pending, 'qualify_pending');

  // 2. Chave do qualify: 8 duplas para 4 vagas = 4 partidas.
  const generated = await call(generateCategoryBracket, {
    tournamentId: TID, categoryId: QUALIFY, format: 'qualify_knockout',
  });
  assert.equal(generated.matchCount, 4);
  let matches = await qualifyMatches();
  assert.equal(matches.length, 4);
  assert.ok(matches.every((d) => d.data().qualify === true));
  assert.ok(matches.every((d) => d.data().matchType === 'knockout'));

  // 3. Resultados + promoção.
  await completeQualifyMatches();
  await call(organizerPromoteQualifiers, {tournamentId: TID, categoryId: QUALIFY});
  assert.equal((await promotedInMain()).length, 4);
  assert.equal(mainCapacity(await tournament()), MAIN_MAX_TEAMS + 4);
  assert.equal((await tournament()).categoryOps[QUALIFY].bracketStatus, 'completed');

  // 3b. Regerar o qualify (principal ainda não publicada) devolve as vagas e zera as
  // desistências da chave anterior.
  await db.doc(`tournaments/${TID}`).set({qualify: {[QUALIFY]: {withdrawn: ['i_old']}}}, {merge: true});
  const regenerated = await call(generateCategoryBracket, {
    tournamentId: TID, categoryId: QUALIFY, format: 'qualify_knockout', force: true,
  });
  assert.equal(regenerated.matchCount, 4);
  assert.equal((await promotedInMain()).length, 0);
  const afterRegen = await tournament();
  assert.equal(mainCapacity(afterRegen), MAIN_MAX_TEAMS);
  assert.equal(afterRegen.categoryOps[QUALIFY].bracketStatus, 'published');
  assert.deepEqual(afterRegen.qualify[QUALIFY].withdrawn, []);
  assert.equal(afterRegen.qualify[QUALIFY].promoteAll, false);

  await completeQualifyMatches();
  await call(organizerPromoteQualifiers, {tournamentId: TID, categoryId: QUALIFY});
  assert.equal((await promotedInMain()).length, 4);

  // 4. Chave da principal: 4 diretas + 4 promovidas.
  const main = await call(generateCategoryBracket, {
    tournamentId: TID, categoryId: MAIN, format: 'single_elimination',
  });
  assert.ok(main.matchCount > 0);
  const mainMatches = (await db.collection(`${BASE}/matches`)
    .where('tournamentId', '==', TID).where('categoryId', '==', MAIN).get()).docs.map((d) => d.data());
  const round1 = mainMatches.filter((m) => m.round === 1);
  const teamIds = round1.flatMap((m) => [m.teamAId, m.teamBId]).filter(Boolean);
  assert.equal(new Set(teamIds).size, 8);
  assert.equal(teamIds.filter((id) => id.startsWith('qualify_')).length, 4);

  // 5. Principal publicada: o qualify não regera mais.
  const locked = await rejectReason(call(generateCategoryBracket, {
    tournamentId: TID, categoryId: QUALIFY, format: 'qualify_knockout', force: true,
  }));
  assert.equal(locked, 'main_bracket_published');

  // 6. Nada disso encerra o torneio.
  assert.notEqual((await tournament()).status, 'completed');
});
