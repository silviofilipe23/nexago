/**
 * Callables da votação do destaque (configurar, votar, anunciar) contra o
 * emulador do Firestore. Os núcleos recebem `deps` (criação da conta no Auth,
 * gate de gestão, entrega de push) para rodar sem o emulador do Auth.
 */

import {beforeEach, describe, test} from 'node:test';
import assert from 'node:assert/strict';
import {initializeApp} from 'firebase-admin/app';
import {getFirestore, Timestamp} from 'firebase-admin/firestore';
import {HttpsError} from 'firebase-functions/v2/https';

const PROJECT_ID = process.env.GCLOUD_PROJECT ?? 'nexago-callables-test';
if (!process.env.FIRESTORE_EMULATOR_HOST) {
  throw new Error('FIRESTORE_EMULATOR_HOST ausente — rode via emulators:exec.');
}
initializeApp({projectId: PROJECT_ID});
const db = getFirestore();

const {
  saveTournamentVotingConfigCore, castTournamentVoteCore, announceTournamentVotingCore,
  openCategoryVoting, defaultVotingDeps, authAccountCreatedMs,
} = await import('../lib/tournament-voting-callables.js');
const {votingPaths, computeTally, writeTally} = await import('../lib/tournament-voting-data.js');
const {sportProfileCode} = await import('../lib/sports/catalog.js');

const TID = 't1';
const BASE = `artifacts/${PROJECT_ID}/public/data`;
const P = votingPaths(TID);
const OPENED_AT = Timestamp.fromDate(new Date('2026-12-01T12:00:00Z'));
const OLD_ACCOUNT = Date.parse('2025-01-01T00:00:00Z');
const NEW_ACCOUNT = Date.parse('2026-12-10T00:00:00Z');
const NEW_UIDS = new Set(['n1', 'n2']);

async function fakeAssertCanManage(database, uid, tournamentId) {
  const data = (await database.doc(`tournaments/${tournamentId}`).get()).data();
  if (data?.managerId !== uid) throw new HttpsError('permission-denied', 'Sem permissão para este torneio');
  return data;
}

const deps = {
  ...defaultVotingDeps,
  assertCanManage: fakeAssertCanManage,
  accountCreatedMs: async (uid) => (NEW_UIDS.has(uid) ? NEW_ACCOUNT : OLD_ACCOUNT),
};

async function clearFirestore() {
  const url = `http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${PROJECT_ID}/databases/(default)/documents`;
  const res = await fetch(url, {method: 'DELETE'});
  if (!res.ok) throw new Error(`Falha ao limpar o emulador: ${res.status}`);
}

async function rejectsWith(promise, code, reason) {
  await assert.rejects(promise, (err) => {
    assert.equal(err.code, code, `code: ${err.code} (${err.message})`);
    if (reason) assert.equal(err.details?.reason, reason, `reason: ${JSON.stringify(err.details)}`);
    return true;
  });
}

async function seedTournament(extra = {}) {
  await db.doc(`tournaments/${TID}`).set({
    name: 'Open Verão',
    sport: 'Vôlei de Praia',
    managerId: 'mgr',
    startAt: Timestamp.fromDate(new Date('2027-03-13T00:00:00Z')),
    categories: [
      {id: 'c1', categoryName: 'Masculino Open', genderType: 'male'},
      {id: 'c2', categoryName: 'Feminino B', genderType: 'female'},
      {id: 'cq', categoryName: 'Qualify Masculino', genderType: 'male'},
      {id: 'c3', categoryName: 'Misto C', genderType: 'mixed'},
    ],
    qualify: {cq: {mainCategoryId: 'c1', spots: 2}},
    categoryOps: {c1: {bracketStatus: 'published'}, c3: {bracketStatus: 'completed'}},
    ...extra,
  });
}

async function seedTeam(id, categoryId, uids) {
  await db.doc(`${BASE}/teams/${id}`).set({
    tournamentId: TID, categoryId, registrationPaid: true, player1Id: uids[0], player2Id: uids[1],
  });
}

async function seedPeople() {
  const names = {a1: 'Ana', a2: 'Bia', b1: 'Caio', b2: 'Davi', f1: 'Fê', f2: 'Gabi'};
  for (const [uid, nickname] of Object.entries(names)) {
    await db.doc(`public_profiles/${uid}`).set({nickname, photoURL: `http://x/${uid}.jpg`});
  }
  await seedTeam('tA', 'c1', ['a1', 'a2']);
  await seedTeam('tB', 'c1', ['b1', 'b2']);
  await seedTeam('tF', 'c2', ['f1', 'f2']);
}

async function seedUser(uid, data = {}) {
  await db.doc(`users/${uid}`).set(data);
}

async function setFlag(enabled) {
  await db.doc('appConfig/tournamentVoting').set({enabled});
}

const cfg = (categories, extra = {}) => ({
  tournamentId: TID, enabled: true, awardName: 'Melhor jogador da competição', categories, ...extra,
});
const on = (prizeText = 'R$ 200,00 + Medalha') => ({enabled: true, prizeText, customAwardName: null});
const off = () => ({enabled: false, prizeText: '', customAwardName: null});

async function standings(cat) {
  const snap = await db.doc(P.standings(cat)).get();
  return snap.exists ? snap.data() : null;
}

async function seedOpenVoting(phase = 'open') {
  await seedTournament();
  await seedPeople();
  await db.doc(P.config).set({
    enabled: true, awardName: 'Melhor jogador da competição', firstOpenedAt: OPENED_AT,
    categories: {c1: on()},
  });
  await db.doc(P.standings('c1')).set({tournamentId: TID, categoryId: 'c1', phase});
}

describe('saveTournamentVotingConfig', () => {
  beforeEach(async () => {
    await clearFirestore();
    await seedTournament();
    await seedPeople();
    await setFlag(true);
  });

  test('quem não é da gestão → permission-denied', async () => {
    await rejectsWith(saveTournamentVotingConfigCore(db, PROJECT_ID, 'intruso', cfg({c1: on()}), deps), 'permission-denied');
  });

  test('sem login → unauthenticated', async () => {
    await rejectsWith(saveTournamentVotingConfigCore(db, PROJECT_ID, null, cfg({c1: on()}), deps), 'unauthenticated');
  });

  test('chave desligada e enabled:true → flag_off; desligar continua permitido', async () => {
    await setFlag(false);
    await rejectsWith(saveTournamentVotingConfigCore(db, PROJECT_ID, 'mgr', cfg({c1: on()}), deps), 'failed-precondition', 'flag_off');
    const res = await saveTournamentVotingConfigCore(db, PROJECT_ID, 'mgr', cfg({c1: off()}, {enabled: false}), deps);
    assert.deepEqual(res, {opened: [], cancelled: []});
  });

  test('chave publicada abre; qualify é ignorada; sem chave fica waiting com candidatos', async () => {
    const res = await saveTournamentVotingConfigCore(db, PROJECT_ID, 'mgr', cfg({c1: on(), cq: on(), c2: on('Troféu')}), deps);
    assert.deepEqual(res, {opened: ['c1'], cancelled: []});

    const c1 = await standings('c1');
    assert.equal(c1.phase, 'open');
    assert.equal(c1.awardLabel, 'Melhor jogador da competição');
    assert.equal(c1.prizeText, 'R$ 200,00 + Medalha');
    assert.equal(c1.candidates.length, 4);
    assert.equal(c1.candidateCount, 4);
    assert.ok(c1.openedAt instanceof Timestamp);

    assert.equal(await standings('cq'), null);
    const config = (await db.doc(P.config).get()).data();
    assert.equal('cq' in config.categories, false);
    assert.ok(config.firstOpenedAt instanceof Timestamp);
    assert.equal(config.updatedBy, 'mgr');

    const c2 = await standings('c2');
    assert.equal(c2.phase, 'waiting');
    assert.equal(c2.awardLabel, 'Melhor jogadora da competição');
    assert.equal(c2.prizeText, 'Troféu');
    assert.deepEqual(c2.candidates.map((c) => c.uid).sort(), ['f1', 'f2']);
    assert.equal('leaders' in c2, false);
    assert.equal('voterCount' in c2, false, 'ruling T5-e');
  });

  test('chave "completed" nunca abre e não deixa "Aguardando a chave" para sempre', async () => {
    const res = await saveTournamentVotingConfigCore(db, PROJECT_ID, 'mgr',
      cfg({c3: {enabled: true, prizeText: 'Medalha', customAwardName: 'Destaque do misto'}}), deps);
    assert.deepEqual(res, {opened: [], cancelled: []});
    assert.equal(await standings('c3'), null, 'sem doc waiting: a final já passou');
  });

  test('waiting que sobrou de antes da chave concluir some ao salvar de novo', async () => {
    await db.doc(P.standings('c3')).set({tournamentId: TID, categoryId: 'c3', phase: 'waiting', awardLabel: 'x', prizeText: ''});
    await saveTournamentVotingConfigCore(db, PROJECT_ID, 'mgr', cfg({c3: on()}), deps);
    assert.equal(await standings('c3'), null);
  });

  test('mista sem chave fica waiting com o nome do organizador', async () => {
    await seedTournament({categoryOps: {c1: {bracketStatus: 'published'}}});
    await saveTournamentVotingConfigCore(db, PROJECT_ID, 'mgr',
      cfg({c3: {enabled: true, prizeText: 'Medalha', customAwardName: 'Destaque do misto'}}), deps);
    const c3 = await standings('c3');
    assert.equal(c3.phase, 'waiting');
    assert.equal(c3.awardLabel, 'Destaque do misto');
  });

  test('desligar categoria aberta → cancelled, doc mínimo sem candidatos', async () => {
    await saveTournamentVotingConfigCore(db, PROJECT_ID, 'mgr', cfg({c1: on()}), deps);
    const res = await saveTournamentVotingConfigCore(db, PROJECT_ID, 'mgr', cfg({c1: off()}), deps);
    assert.deepEqual(res, {opened: [], cancelled: ['c1']});
    const c1 = await standings('c1');
    assert.equal(c1.phase, 'cancelled');
    assert.equal(c1.tournamentId, TID);
    assert.equal(c1.categoryId, 'c1');
    assert.equal(c1.awardLabel, 'Melhor jogador da competição');
    for (const f of ['candidates', 'candidateCount', 'voterCount', 'leaders']) assert.equal(f in c1, false, f);

    const again = await saveTournamentVotingConfigCore(db, PROJECT_ID, 'mgr', cfg({c1: on()}), deps);
    assert.deepEqual(again, {opened: [], cancelled: []});
    assert.equal((await standings('c1')).phase, 'cancelled');
  });

  test('desligar a votação inteira cancela as abertas', async () => {
    await saveTournamentVotingConfigCore(db, PROJECT_ID, 'mgr', cfg({c1: on()}), deps);
    const res = await saveTournamentVotingConfigCore(db, PROJECT_ID, 'mgr', cfg({c1: on()}, {enabled: false}), deps);
    assert.deepEqual(res, {opened: [], cancelled: ['c1']});
  });

  test('desligar categoria em waiting apaga o doc (nunca abriu)', async () => {
    await saveTournamentVotingConfigCore(db, PROJECT_ID, 'mgr', cfg({c2: on()}), deps);
    assert.equal((await standings('c2')).phase, 'waiting');
    const res = await saveTournamentVotingConfigCore(db, PROJECT_ID, 'mgr', cfg({c2: off()}), deps);
    assert.deepEqual(res, {opened: [], cancelled: []});
    assert.equal(await standings('c2'), null);
  });

  test('categoria closed não muda', async () => {
    await db.doc(P.standings('c1')).set({tournamentId: TID, categoryId: 'c1', phase: 'closed', prizeText: 'velho', awardLabel: 'velho'});
    const res = await saveTournamentVotingConfigCore(db, PROJECT_ID, 'mgr', cfg({c1: off()}), deps);
    assert.deepEqual(res, {opened: [], cancelled: []});
    const res2 = await saveTournamentVotingConfigCore(db, PROJECT_ID, 'mgr', cfg({c1: on('novo')}), deps);
    assert.deepEqual(res2, {opened: [], cancelled: []});
    const c1 = await standings('c1');
    assert.equal(c1.phase, 'closed');
    assert.equal(c1.prizeText, 'velho');
  });

  test('prizeText e awardName editáveis com a categoria aberta', async () => {
    await saveTournamentVotingConfigCore(db, PROJECT_ID, 'mgr', cfg({c1: on()}), deps);
    const res = await saveTournamentVotingConfigCore(db, PROJECT_ID, 'mgr',
      cfg({c1: on('R$ 500,00')}, {awardName: 'Craque da competição'}), deps);
    assert.deepEqual(res, {opened: [], cancelled: []});
    const c1 = await standings('c1');
    assert.equal(c1.phase, 'open');
    assert.equal(c1.prizeText, 'R$ 500,00');
    assert.equal(c1.awardLabel, 'Craque da competição');
    assert.equal(c1.candidates.length, 4);
  });

  test('categoria ausente do envio mantém a configuração anterior', async () => {
    await saveTournamentVotingConfigCore(db, PROJECT_ID, 'mgr', cfg({c1: on(), c2: on()}), deps);
    const res = await saveTournamentVotingConfigCore(db, PROJECT_ID, 'mgr', cfg({c2: on('Troféu')}), deps);
    assert.deepEqual(res, {opened: [], cancelled: []});
    assert.equal((await standings('c1')).phase, 'open');
    const config = (await db.doc(P.config).get()).data();
    assert.equal(config.categories.c1.enabled, true);
    assert.equal(config.categories.c2.prizeText, 'Troféu');
  });

  test('entrada inválida → invalid-argument', async () => {
    await rejectsWith(saveTournamentVotingConfigCore(db, PROJECT_ID, 'mgr', {tournamentId: TID, enabled: 'sim', categories: {}}, deps), 'invalid-argument');
    await rejectsWith(saveTournamentVotingConfigCore(db, PROJECT_ID, 'mgr', cfg({c1: {enabled: true, prizeText: 'x'.repeat(500), customAwardName: null}}), deps), 'invalid-argument');
  });
});

describe('openCategoryVoting', () => {
  beforeEach(async () => {
    await clearFirestore();
    await seedTournament();
    await seedPeople();
  });

  test('sem votação ligada → false e nada gravado', async () => {
    assert.equal(await openCategoryVoting(db, PROJECT_ID, TID, 'c1'), false);
    assert.equal(await standings('c1'), null);
  });

  test('waiting → open uma vez; firstOpenedAt não é sobrescrito', async () => {
    await db.doc(P.config).set({enabled: true, awardName: 'Melhor jogador da competição', firstOpenedAt: OPENED_AT, categories: {c1: on()}});
    assert.equal(await openCategoryVoting(db, PROJECT_ID, TID, 'c1'), true);
    assert.equal(await openCategoryVoting(db, PROJECT_ID, TID, 'c1'), false);
    assert.equal((await standings('c1')).phase, 'open');
    const config = (await db.doc(P.config).get()).data();
    assert.equal(config.firstOpenedAt.toMillis(), OPENED_AT.toMillis());
  });
});

describe('authAccountCreatedMs', () => {
  test('conta inexistente → null; outra falha do Auth → unavailable; ok → ms', async () => {
    const fail = (code) => async () => { throw Object.assign(new Error(code), {code}); };
    assert.equal(await authAccountCreatedMs('u', fail('auth/user-not-found')), null);
    await rejectsWith(authAccountCreatedMs('u', fail('auth/internal-error')), 'unavailable');
    const ok = async () => ({metadata: {creationTime: 'Wed, 01 Jan 2025 00:00:00 GMT'}});
    assert.equal(await authAccountCreatedMs('u', ok), OLD_ACCOUNT);
  });
});

describe('castTournamentVote', () => {
  beforeEach(clearFirestore);

  const vote = (uid, candidateUid, cat = 'c1') =>
    castTournamentVoteCore(db, PROJECT_ID, uid, {tournamentId: TID, categoryId: cat, candidateUid}, deps);

  test('sem login → unauthenticated', async () => {
    await seedOpenVoting();
    await rejectsWith(vote(null, 'a1'), 'unauthenticated');
  });

  test('fase waiting ou closed → voting_closed; sem votação → voting_disabled', async () => {
    await seedOpenVoting('waiting');
    await seedUser('p1');
    await rejectsWith(vote('p1', 'a1'), 'failed-precondition', 'voting_closed');
    await db.doc(P.standings('c1')).update({phase: 'closed'});
    await rejectsWith(vote('p1', 'a1'), 'failed-precondition', 'voting_closed');
    await rejectsWith(vote('p1', 'f1', 'c2'), 'failed-precondition', 'voting_disabled');
  });

  test('em si mesmo, no parceiro e em quem não é candidato', async () => {
    await seedOpenVoting();
    await seedUser('a1');
    await rejectsWith(vote('a1', 'a1'), 'failed-precondition', 'self_vote');
    await rejectsWith(vote('a1', 'a2'), 'failed-precondition', 'teammate_vote');
    await rejectsWith(vote('a1', 'ghost'), 'failed-precondition', 'not_candidate');
  });

  test('atleta da categoria vale 3; público vale 1', async () => {
    await seedOpenVoting('final_stretch');
    await seedUser('a1');
    await seedUser('p1');
    assert.deepEqual(await vote('a1', 'b1'), {status: 'counted', weight: 3});
    assert.deepEqual(await vote('p1', 'b1'), {status: 'counted', weight: 1});
    const ballot = (await db.doc(P.ballot('c1', 'a1')).get()).data();
    assert.equal(ballot.weight, 3);
    assert.equal(ballot.candidateUid, 'b1');
    assert.equal(ballot.voterUid, 'a1');
    assert.equal(ballot.pendingPhone, false);
    assert.equal(ballot.newAccount, false);
  });

  test('conta criada depois da abertura: sem SMS fica pendente, com SMS conta', async () => {
    await seedOpenVoting();
    await seedUser('n1', {phoneNumber: '(62) 99999-0001'});
    await seedUser('n2', {phoneNumber: '(62) 99999-0002', phoneVerified: true});
    assert.deepEqual(await vote('n1', 'a1'), {status: 'pending_phone', weight: 1});
    const pending = (await db.doc(P.ballot('c1', 'n1')).get()).data();
    assert.equal(pending.pendingPhone, true);
    assert.equal(pending.newAccount, true);
    assert.deepEqual(await vote('n2', 'a1'), {status: 'counted', weight: 1});
    assert.equal((await db.doc(P.ballot('c1', 'n2')).get()).data().newAccount, true);
  });

  test('trocar o voto mantém 1 ballot com o candidato novo', async () => {
    await seedOpenVoting();
    await seedUser('p1', {phoneNumber: '62999990001'});
    await vote('p1', 'a1');
    const first = (await db.doc(P.ballot('c1', 'p1')).get()).data();
    await vote('p1', 'b1');
    const all = await db.collection(`${P.config}/votingBallots`).where('voterUid', '==', 'p1').get();
    assert.equal(all.size, 1);
    const ballot = all.docs[0].data();
    assert.equal(ballot.candidateUid, 'b1');
    assert.equal(ballot.createdAt.toMillis(), first.createdAt.toMillis());
  });

  test('segundo uid com o mesmo telefone → phone_taken', async () => {
    await seedOpenVoting();
    await seedUser('p1', {phoneNumber: '62999990001'});
    await seedUser('p2', {phoneNumber: '+55 (62) 99999-0001'});
    await vote('p1', 'a1');
    await rejectsWith(vote('p2', 'b1'), 'failed-precondition', 'phone_taken');
    assert.equal((await db.doc(P.ballot('c1', 'p2')).get()).exists, false);
  });

  test('segundo uid confirmado contra primeiro não confirmado → counted e ballot do primeiro apagado', async () => {
    await seedOpenVoting();
    await seedUser('p1', {phoneNumber: '62999990001'});
    await seedUser('p2', {phoneNumber: '62999990001', phoneVerified: true});
    await vote('p1', 'a1');
    assert.deepEqual(await vote('p2', 'b1'), {status: 'counted', weight: 1});
    assert.equal((await db.doc(P.ballot('c1', 'p1')).get()).exists, false);
    const lock = (await db.doc(P.phoneLock('c1', '62999990001')).get()).data();
    assert.deepEqual(lock, {voterUid: 'p2', verified: true});
  });

  test('primeiro confirmou o SMS depois de votar: segundo confirmado é recusado', async () => {
    await seedOpenVoting();
    await seedUser('p1', {phoneNumber: '62999990001'});
    await seedUser('p2', {phoneNumber: '62999990001', phoneVerified: true});
    await vote('p1', 'a1');
    await db.doc('users/p1').update({phoneVerified: true});
    await rejectsWith(vote('p2', 'b1'), 'failed-precondition', 'phone_taken');
  });

  test('mesmo telefone, nascimentos diferentes (pai e filho) → os dois votam, trava intacta', async () => {
    await seedOpenVoting();
    await seedUser('p1', {phoneNumber: '62999990001', birthDate: '1970-05-01'});
    await seedUser('p2', {phoneNumber: '62999990001', birthDate: '2005-08-09'});
    await vote('p1', 'a1');
    assert.deepEqual(await vote('p2', 'b1'), {status: 'counted', weight: 1});
    assert.equal((await db.doc(P.ballot('c1', 'p1')).get()).exists, true);
    const lock = (await db.doc(P.phoneLock('c1', '62999990001')).get()).data();
    assert.equal(lock.voterUid, 'p1');
  });

  test('conta nova sem SMS com telefone já travado → pending_phone, trava e ballot do outro intactos', async () => {
    await seedOpenVoting();
    await seedUser('p1', {phoneNumber: '62999990001'});
    await seedUser('n1', {phoneNumber: '62999990001'});
    await vote('p1', 'a1');
    assert.deepEqual(await vote('n1', 'b1'), {status: 'pending_phone', weight: 1});
    const lock = (await db.doc(P.phoneLock('c1', '62999990001')).get()).data();
    assert.deepEqual(lock, {voterUid: 'p1', verified: false});
    assert.equal((await db.doc(P.ballot('c1', 'p1')).get()).data().candidateUid, 'a1');
    assert.equal((await db.doc(P.ballot('c1', 'n1')).get()).data().pendingPhone, true);
  });

  test('conta nova confirma o SMS e vota de novo: takeover sobre dono não confirmado', async () => {
    await seedOpenVoting();
    await seedUser('p1', {phoneNumber: '62999990001'});
    await seedUser('n1', {phoneNumber: '62999990001'});
    await vote('p1', 'a1');
    await vote('n1', 'b1');
    await db.doc('users/n1').update({phoneVerified: true});
    assert.deepEqual(await vote('n1', 'b1'), {status: 'counted', weight: 1});
    assert.equal((await db.doc(P.ballot('c1', 'p1')).get()).exists, false);
    const ballot = (await db.doc(P.ballot('c1', 'n1')).get()).data();
    assert.equal(ballot.pendingPhone, false);
    assert.equal(ballot.newAccount, true);
    const lock = (await db.doc(P.phoneLock('c1', '62999990001')).get()).data();
    assert.deepEqual(lock, {voterUid: 'n1', verified: true});
  });

  test('conta nova confirma o SMS e vota de novo: dono confirmado → phone_taken, voto segue pendente', async () => {
    await seedOpenVoting();
    await seedUser('p1', {phoneNumber: '62999990001', phoneVerified: true});
    await seedUser('n1', {phoneNumber: '62999990001'});
    await vote('p1', 'a1');
    await vote('n1', 'b1');
    await db.doc('users/n1').update({phoneVerified: true});
    await rejectsWith(vote('n1', 'b1'), 'failed-precondition', 'phone_taken');
    assert.equal((await db.doc(P.ballot('c1', 'p1')).get()).exists, true);
    assert.equal((await db.doc(P.ballot('c1', 'n1')).get()).data().pendingPhone, true);
    const lock = (await db.doc(P.phoneLock('c1', '62999990001')).get()).data();
    assert.equal(lock.voterUid, 'p1');
  });

  test('falha do Auth (não "user-not-found") no re-voto: erro e voto contado intacto', async () => {
    await seedOpenVoting();
    await seedUser('p1', {phoneNumber: '62999990001'});
    await vote('p1', 'a1');
    const authDown = {...deps, accountCreatedMs: async () => { throw new HttpsError('unavailable', 'Auth fora'); }};
    await rejectsWith(
      castTournamentVoteCore(db, PROJECT_ID, 'p1', {tournamentId: TID, categoryId: 'c1', candidateUid: 'b1'}, authDown),
      'unavailable');
    const ballot = (await db.doc(P.ballot('c1', 'p1')).get()).data();
    assert.equal(ballot.pendingPhone, false);
    assert.equal(ballot.candidateUid, 'a1');
  });

  test('voto contado nunca volta a pendente: re-voto que daria pendente não grava', async () => {
    await seedOpenVoting();
    await seedUser('p1', {phoneNumber: '62999990001'});
    await vote('p1', 'a1');
    const unknownAccount = {...deps, accountCreatedMs: async () => null};
    const res = await castTournamentVoteCore(db, PROJECT_ID, 'p1', {tournamentId: TID, categoryId: 'c1', candidateUid: 'b1'}, unknownAccount);
    assert.deepEqual(res, {status: 'counted', weight: 1});
    const ballot = (await db.doc(P.ballot('c1', 'p1')).get()).data();
    assert.equal(ballot.pendingPhone, false);
    assert.equal(ballot.newAccount, false);
    assert.equal(ballot.candidateUid, 'a1');
  });

  test('dono trocou de celular e votou de novo: takeover no número antigo não apaga o voto dele', async () => {
    await seedOpenVoting();
    await seedUser('p1', {phoneNumber: '62999990001'});
    await seedUser('n1', {phoneNumber: '62999990001', phoneVerified: true});
    await vote('p1', 'a1');
    await db.doc('users/p1').update({phoneNumber: '62999990002'});
    await vote('p1', 'a1');
    assert.equal((await db.doc(P.phoneLock('c1', '62999990001')).get()).exists, false, 'trava antiga liberada');
    assert.equal((await db.doc(P.phoneLock('c1', '62999990002')).get()).data().voterUid, 'p1');
    assert.deepEqual(await vote('n1', 'b1'), {status: 'counted', weight: 1});
    const p1 = (await db.doc(P.ballot('c1', 'p1')).get()).data();
    assert.equal(p1.phoneKey, '62999990002');
    assert.equal(p1.candidateUid, 'a1');
    assert.equal((await db.doc(P.phoneLock('c1', '62999990001')).get()).data().voterUid, 'n1');
  });

  test('takeover com trava velha (ballot do dono já é de outro número): só a trava muda', async () => {
    await seedOpenVoting();
    await seedUser('p1', {phoneNumber: '62999990002'});
    await seedUser('n1', {phoneNumber: '62999990001', phoneVerified: true});
    await vote('p1', 'a1');
    await db.doc(P.phoneLock('c1', '62999990001')).set({voterUid: 'p1', verified: false});
    assert.deepEqual(await vote('n1', 'b1'), {status: 'counted', weight: 1});
    assert.equal((await db.doc(P.ballot('c1', 'p1')).get()).data().phoneKey, '62999990002');
    assert.deepEqual((await db.doc(P.phoneLock('c1', '62999990001')).get()).data(), {voterUid: 'n1', verified: true});
  });

  test('sem telefone no cadastro vota pela conta, sem trava', async () => {
    await seedOpenVoting();
    await seedUser('p1');
    assert.deepEqual(await vote('p1', 'a1'), {status: 'counted', weight: 1});
    const locks = await db.collection(`${P.config}/votingPhoneLocks`).get();
    assert.equal(locks.size, 0);
    assert.equal((await db.doc(P.ballot('c1', 'p1')).get()).data().phoneKey, '');
  });
});

describe('announceTournamentVoting', () => {
  beforeEach(clearFirestore);

  const announce = (uid = 'mgr') =>
    announceTournamentVotingCore(db, PROJECT_ID, uid, {tournamentId: TID, categoryId: 'c1'}, deps);

  async function notifications(uid) {
    const snap = await db.collection(`users/${uid}/notifications`).get();
    return snap.docs.map((d) => d.data());
  }

  async function seedClosedWithTie() {
    await seedOpenVoting();
    for (const uid of ['b1', 'b2', 'p1', 'n1']) await seedUser(uid);
    await castTournamentVoteCore(db, PROJECT_ID, 'b1', {tournamentId: TID, categoryId: 'c1', candidateUid: 'a1'}, deps);
    await castTournamentVoteCore(db, PROJECT_ID, 'b2', {tournamentId: TID, categoryId: 'c1', candidateUid: 'a2'}, deps);
    await castTournamentVoteCore(db, PROJECT_ID, 'p1', {tournamentId: TID, categoryId: 'c1', candidateUid: 'b1'}, deps);
    await castTournamentVoteCore(db, PROJECT_ID, 'n1', {tournamentId: TID, categoryId: 'c1', candidateUid: 'b1'}, deps);
    const closedAt = Timestamp.fromDate(new Date('2027-03-14T18:00:00Z'));
    await db.doc(P.standings('c1')).set({
      tournamentId: TID, categoryId: 'c1', phase: 'closed', awardLabel: 'Melhor jogador da competição',
      prizeText: 'R$ 200,00 + Medalha', candidateCount: 4, voterCount: 3,
      candidates: [
        {uid: 'a1', teamId: 'tA', name: 'Ana', photoUrl: 'http://x/a1.jpg', teamLabel: 'dupla com Bia'},
        {uid: 'a2', teamId: 'tA', name: 'Bia', photoUrl: 'http://x/a2.jpg', teamLabel: 'dupla com Ana'},
        {uid: 'b1', teamId: 'tB', name: 'Caio', photoUrl: 'http://x/b1.jpg', teamLabel: 'dupla com Davi'},
        {uid: 'b2', teamId: 'tB', name: 'Davi', photoUrl: 'http://x/b2.jpg', teamLabel: 'dupla com Caio'},
      ],
      openedAt: OPENED_AT, closedAt, announcedAt: null,
    });
    await writeTally(db, TID, 'c1', await computeTally(db, PROJECT_ID, TID, 'c1'), {closedBy: 'final', closedAt});
  }

  test('fase open → not_closed; quem não é da gestão → permission-denied', async () => {
    await seedOpenVoting();
    await rejectsWith(announce(), 'failed-precondition', 'not_closed');
    await rejectsWith(announce('intruso'), 'permission-denied');
  });

  test('closed → announced com vencedores, "Como ficou", selos e avisos', async () => {
    await seedClosedWithTie();
    assert.deepEqual(await announce(), {announced: true});

    const s = await standings('c1');
    assert.equal(s.phase, 'announced');
    assert.equal(s.sharedPrize, true);
    assert.deepEqual(s.winners.map((w) => w.uid).sort(), ['a1', 'a2']);
    const ana = s.winners.find((w) => w.uid === 'a1');
    assert.deepEqual(ana, {uid: 'a1', name: 'Ana', photoUrl: 'http://x/a1.jpg', teamLabel: 'dupla com Bia', pct: 43});
    // b2 não levou voto: fica fora do "Como ficou" (e de "Outros").
    assert.deepEqual(s.finalRows.map((r) => r.uid).sort(), ['a1', 'a2', 'b1']);
    assert.equal(s.finalRows.some((r) => r.uid === ''), false);
    assert.equal(s.athleteVoters, 2);
    assert.equal(s.athleteTotal, 4);
    assert.equal(s.publicVoters, 1);
    assert.equal('voterCount' in s, false, 'ruling T5-e: sem voterCount fora de open');
    assert.equal(s.candidates.length, 4);
    assert.equal(s.prizeText, 'R$ 200,00 + Medalha');
    assert.ok(s.announcedAt instanceof Timestamp);
    assert.ok(s.closedAt instanceof Timestamp);
    assert.equal('leaders' in s, false);

    const award = (await db.doc(P.award('c1', 'a1')).get()).data();
    assert.equal(award.uid, 'a1');
    assert.equal(award.tournamentId, TID);
    assert.equal(award.tournamentName, 'Open Verão');
    assert.equal(award.categoryId, 'c1');
    assert.equal(award.categoryName, 'Masculino Open');
    assert.equal(award.awardLabel, 'Melhor jogador da competição');
    assert.equal(award.prizeText, 'R$ 200,00 + Medalha');
    assert.equal(award.sharedPrize, true);
    assert.equal(award.sportCode, sportProfileCode('Vôlei de Praia'));
    assert.equal(award.year, 2027);
    assert.ok(award.announcedAt instanceof Timestamp);
    assert.equal((await db.doc(P.award('c1', 'a2')).get()).exists, true);
    assert.equal((await db.doc(P.award('c1', 'b1')).get()).exists, false);

    for (const uid of ['b1', 'b2', 'p1']) {
      const list = await notifications(uid);
      assert.equal(list.length, 1, uid);
      assert.equal(list[0].type, 'tournament_voting_result');
      assert.deepEqual(list[0].data, {
        tournamentId: TID, categoryId: 'c1', url: `/torneios/${TID}/destaque/c1`, webUrl: `/votacao/${TID}/c1`,
      });
    }
    assert.equal((await notifications('n1')).length, 0, 'voto pendente não recebe aviso');
    for (const uid of ['a1', 'a2']) {
      const list = await notifications(uid);
      assert.equal(list.length, 1, uid);
      assert.equal(list[0].type, 'tournament_voting_winner');
      assert.equal(list[0].data.url, `/torneios/${TID}/destaque/c1`);
    }
  });

  test('falha nos avisos depois de gravar não vira erro: o anúncio já está salvo', async () => {
    await seedClosedWithTie();
    const failing = {...deps, deliver: () => {
      throw new Error('push fora do ar');
    }};
    assert.deepEqual(
      await announceTournamentVotingCore(db, PROJECT_ID, 'mgr', {tournamentId: TID, categoryId: 'c1'}, failing),
      {announced: true});
    assert.equal((await standings('c1')).phase, 'announced');
  });

  test('anunciar de novo não duplica avisos', async () => {
    await seedClosedWithTie();
    await announce();
    assert.deepEqual(await announce(), {announced: true});
    assert.equal((await notifications('p1')).length, 1);
    assert.equal((await notifications('a1')).length, 1);
  });
});
