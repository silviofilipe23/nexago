/**
 * Troca de lado no qualify (callable REAL, `.run()`, contra o emulador do Firestore): a dupla vai
 * da principal para o qualify e volta, a equipe acompanha, e as travas (lotado, chave publicada)
 * seguram. A permissão é o `assertCanManageTournament` compartilhado, que consulta o Auth para
 * quem não é o dono — fora do emulador do Firestore, por isso não testada aqui.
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

const {organizerMoveQualifySide} = await import('../lib/organizer-qualify-side-move.js');

const TID = 't1';
const MANAGER = 'uManager';
const MAIN = 'main';
const QUALIFY = 'q';
const BASE = `artifacts/${PROJECT_ID}/public/data`;

function call(data) {
  return organizerMoveQualifySide.run({auth: {uid: MANAGER, token: {}}, data, rawRequest: {headers: {}}, acceptsStreaming: false});
}

async function clearFirestore() {
  const url = `http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${PROJECT_ID}/databases/(default)/documents`;
  const res = await fetch(url, {method: 'DELETE'});
  if (!res.ok) throw new Error(`Falha ao limpar o emulador: ${res.status}`);
}

async function seedPair(categoryId, key, extra = {}) {
  await db.doc(`${BASE}/teams/team_${key}`).set({
    tournamentId: TID, categoryId, participantUids: [`${key}_a`, `${key}_b`],
  });
  await db.doc(`${BASE}/inscriptions/insc_${key}`).set({
    tournamentId: TID, categoryId, teamId: `team_${key}`, isPaid: true, paidAmount: 100,
    participantUids: [`${key}_a`, `${key}_b`], ...extra,
  });
}

async function seed({mainMax = 2, qualifyMax = 3, categoryOps} = {}) {
  await db.doc(`tournaments/${TID}`).set({
    managerId: MANAGER,
    name: 'Torneio com qualify',
    status: 'open',
    categories: [
      {id: MAIN, name: 'Open Masculino', maxTeams: mainMax, entryFee: 100},
      {id: QUALIFY, name: 'Open Masculino · Qualify', maxTeams: qualifyMax, entryFee: 120},
    ],
    qualify: {[QUALIFY]: {mainCategoryId: MAIN, spots: 2, directSpots: mainMax}},
    ...(categoryOps ? {categoryOps} : {}),
  });
  await seedPair(MAIN, 'm1');
  await seedPair(MAIN, 'm2');
  await seedPair(QUALIFY, 'q1');
}

async function inscription(key) {
  return (await db.doc(`${BASE}/inscriptions/insc_${key}`).get()).data();
}

async function team(key) {
  return (await db.doc(`${BASE}/teams/team_${key}`).get()).data();
}

async function rejectReason(promise) {
  try {
    await promise;
  } catch (error) {
    return error?.details?.reason ?? error?.code;
  }
  return undefined;
}

beforeEach(async () => {
  await clearFirestore();
});

test('move a dupla da principal para o qualify e de volta, com a equipe junto', async () => {
  await seed();

  const out = await call({registrationId: 'insc_m1'});
  assert.deepEqual(out, {ok: true, toCategoryId: QUALIFY, toSide: 'qualify'});
  assert.equal((await inscription('m1')).categoryId, QUALIFY);
  assert.equal((await inscription('m1')).paidAmount, 100, 'o valor pago fica como está');
  assert.equal((await team('m1')).categoryId, QUALIFY);

  const back = await call({registrationId: 'insc_m1'});
  assert.equal(back.toSide, 'main');
  assert.equal((await inscription('m1')).categoryId, MAIN);
  assert.equal((await team('m1')).categoryId, MAIN);

  const t = (await db.doc(`tournaments/${TID}`).get()).data();
  assert.deepEqual(t.qualify[QUALIFY], {mainCategoryId: MAIN, spots: 2, directSpots: 2}, 'o torneio não muda');
});

test('recusa quando o destino está lotado', async () => {
  await seed({mainMax: 2});
  assert.equal(await rejectReason(call({registrationId: 'insc_q1'})), 'category_full');
  assert.equal((await inscription('q1')).categoryId, QUALIFY);
});

test('cobrança paga fica intacta; a aberta vira "cancelled"', async () => {
  await seed();
  const pix = `${BASE}/inscriptions/insc_m1/pixPending`;
  await db.doc(`${pix}/m1_a`).set({status: 'paid'});
  await db.doc(`${pix}/m1_b`).set({status: 'pending'});

  await call({registrationId: 'insc_m1'});

  assert.equal((await db.doc(`${pix}/m1_a`).get()).data()?.status, 'paid');
  const open = (await db.doc(`${pix}/m1_b`).get()).data();
  assert.equal(open?.status, 'cancelled');
  assert.equal(open?.cancelledReason, 'qualifySideMoved');
});

test('troca recusada (lotado) não mexe nas cobranças', async () => {
  await seed({mainMax: 2});
  const pix = `${BASE}/inscriptions/insc_q1/pixPending`;
  await db.doc(`${pix}/q1_a`).set({status: 'pending'});

  assert.equal(await rejectReason(call({registrationId: 'insc_q1'})), 'category_full');
  assert.equal((await db.doc(`${pix}/q1_a`).get()).data()?.status, 'pending');
});

test('recusa quando um atleta já tem outra dupla do outro lado', async () => {
  await seed({qualifyMax: 5});
  await db.doc(`${BASE}/inscriptions/insc_x`).set({
    tournamentId: TID, categoryId: QUALIFY, participantUids: ['m1_a', 'outro'],
  });
  assert.equal(await rejectReason(call({registrationId: 'insc_m1'})), 'athlete_on_other_side');
  assert.equal((await inscription('m1')).categoryId, MAIN);
});

test('lista de espera não conta como vaga ocupada no destino', async () => {
  await seed({mainMax: 2});
  await db.doc(`${BASE}/inscriptions/insc_m2`).update({waitlist: true});
  const out = await call({registrationId: 'insc_q1'});
  assert.equal(out.toSide, 'main');
});

test('recusa com a chave publicada', async () => {
  await seed({categoryOps: {[QUALIFY]: {bracketStatus: 'published'}}});
  assert.equal(await rejectReason(call({registrationId: 'insc_m1'})), 'bracket_published');
});

test('pede o registrationId', async () => {
  await seed();
  assert.equal(await rejectReason(call({})), 'invalid-argument');
});
