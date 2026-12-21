/**
 * Camada de dados da votação do destaque contra o emulador do Firestore.
 * A regra pura fica em `src/tournament-voting-logic.test.ts`.
 */

import {beforeEach, describe, test} from 'node:test';
import assert from 'node:assert/strict';
import {initializeApp} from 'firebase-admin/app';
import {getFirestore} from 'firebase-admin/firestore';

const PROJECT_ID = process.env.GCLOUD_PROJECT ?? 'nexago-callables-test';
if (!process.env.FIRESTORE_EMULATOR_HOST) {
  throw new Error('FIRESTORE_EMULATOR_HOST ausente — rode via emulators:exec.');
}
initializeApp({projectId: PROJECT_ID});
const db = getFirestore();

const {
  votingPaths, loadCategoryCandidates, loadCategoryPlacement, finalMatchState,
  computeTally, writeOpenStandings, writeTally,
} = await import('../lib/tournament-voting-data.js');

const TID = 't1';
const CAT = 'c1';
const BASE = `artifacts/${PROJECT_ID}/public/data`;

async function clearFirestore() {
  const url = `http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${PROJECT_ID}/databases/(default)/documents`;
  const res = await fetch(url, {method: 'DELETE'});
  if (!res.ok) throw new Error(`Falha ao limpar o emulador: ${res.status}`);
}

async function seedProfile(uid, data) {
  await db.doc(`public_profiles/${uid}`).set(data);
}

async function seedTeam(id, data) {
  await db.doc(`${BASE}/teams/${id}`).set({tournamentId: TID, categoryId: CAT, registrationPaid: true, ...data});
}

async function seedPairs() {
  await seedProfile('a1', {nickname: 'Ana', photoURL: 'http://x/a1.jpg'});
  await seedProfile('a2', {fullName: 'Bia Souza', avatarUrl: 'http://x/a2.jpg'});
  await seedProfile('b1', {nickname: 'Caio'});
  await seedProfile('b2', {nickname: 'Davi'});
  await seedTeam('tA', {player1Id: 'a1', player2Id: 'a2'});
  await seedTeam('tB', {player1Id: 'b1', player2Id: 'b2'});
  await seedTeam('tC', {player1Id: 'c1', player2Id: 'c2', registrationPaid: false});
}

async function seedBallot(uid, candidateUid, weight, extra = {}) {
  await db.doc(votingPaths(TID).ballot(CAT, uid)).set({
    categoryId: CAT, voterUid: uid, candidateUid, weight, phoneKey: `k${uid}`,
    pendingPhone: false, newAccount: false, ...extra,
  });
}

describe('votingPaths', () => {
  test('monta os caminhos do contrato', () => {
    const p = votingPaths('t1');
    assert.equal(p.config, 'tournamentVoting/t1');
    assert.equal(p.standings('c1'), 'tournamentVoting/t1/votingStandings/c1');
    assert.equal(p.tallies('c1'), 'tournamentVoting/t1/votingTallies/c1');
    assert.equal(p.ballot('c1', 'u1'), 'tournamentVoting/t1/votingBallots/c1_u1');
    assert.equal(p.phoneLock('c1', 'k'), 'tournamentVoting/t1/votingPhoneLocks/c1_k');
    assert.equal(p.award('c1', 'u1'), 'votingAwards/t1_c1_u1');
  });
});

describe('dados da votação', () => {
  beforeEach(clearFirestore);

  test('candidatos: só equipes pagas, com nome, foto e teamLabel', async () => {
    await seedPairs();
    const list = await loadCategoryCandidates(db, PROJECT_ID, TID, CAT);
    assert.deepEqual(list.map((c) => c.uid).sort(), ['a1', 'a2', 'b1', 'b2']);
    const a1 = list.find((c) => c.uid === 'a1');
    assert.equal(a1.name, 'Ana');
    assert.equal(a1.photoUrl, 'http://x/a1.jpg');
    assert.equal(a1.teamId, 'tA');
    assert.equal(a1.teamLabel, 'dupla com Bia Souza');
    const a2 = list.find((c) => c.uid === 'a2');
    assert.equal(a2.name, 'Bia Souza');
    assert.equal(a2.photoUrl, 'http://x/a2.jpg');
    assert.equal(list.find((c) => c.uid === 'b1').photoUrl, null);
  });

  test('candidatos: trio por memberUids vira 3 candidatos com "equipe com X e Y"', async () => {
    await seedProfile('m1', {nickname: 'Um'});
    await seedProfile('m2', {nickname: 'Dois'});
    await seedProfile('m3', {nickname: 'Tres'});
    await seedTeam('tT', {memberUids: ['m1', 'm2', 'm3']});
    const list = await loadCategoryCandidates(db, PROJECT_ID, TID, CAT);
    assert.equal(list.length, 3);
    assert.equal(list.find((c) => c.uid === 'm1').teamLabel, 'equipe com Dois e Tres');
  });

  test('placement: chaveado por uid do candidato, não por teamId', async () => {
    await seedPairs();
    await db.doc(`${BASE}/matches/m1`).set({
      tournamentId: TID, categoryId: CAT, matchType: 'final', status: 'completed',
      teamAId: 'tA', teamBId: 'tB', winnerId: 'tB',
    });
    const placement = await loadCategoryPlacement(db, PROJECT_ID, TID, CAT);
    assert.equal(placement.get('b1'), 1);
    assert.equal(placement.get('b2'), 1);
    assert.equal(placement.get('a1'), 2);
    assert.equal(placement.has('tA'), false);
  });

  test('finalMatchState: sem final, com as duas equipes, concluída', async () => {
    assert.deepEqual(await finalMatchState(db, PROJECT_ID, TID, CAT), {hasBothTeams: false, completed: false});
    const ref = db.doc(`${BASE}/matches/f`);
    await ref.set({tournamentId: TID, categoryId: CAT, matchType: 'final', status: 'scheduled', teamAId: 'tA', teamBId: ''});
    assert.deepEqual(await finalMatchState(db, PROJECT_ID, TID, CAT), {hasBothTeams: false, completed: false});
    await ref.update({teamBId: 'tB'});
    assert.deepEqual(await finalMatchState(db, PROJECT_ID, TID, CAT), {hasBothTeams: true, completed: false});
    await ref.update({status: 'completed', winnerId: 'tA'});
    assert.deepEqual(await finalMatchState(db, PROJECT_ID, TID, CAT), {hasBothTeams: true, completed: true});
  });

  test('computeTally: pendente e candidato removido não contam; conta eleitores', async () => {
    await seedPairs();
    await seedBallot('a2', 'b1', 3);
    await seedBallot('p1', 'b1', 1, {newAccount: true});
    await seedBallot('p2', 'a1', 1, {pendingPhone: true, newAccount: true});
    await seedBallot('p3', 'ghost', 1, {newAccount: true});
    const t = await computeTally(db, PROJECT_ID, TID, CAT);
    assert.equal(t.athleteVoters, 1);
    assert.equal(t.publicVoters, 1);
    assert.equal(t.newAccountVoters, 1);
    assert.equal(t.rows[0].uid, 'b1');
    assert.equal(t.rows[0].points, 4);
    assert.equal(t.rows.find((r) => r.uid === 'a1').points, 0);
    assert.equal(t.ballots.length, 4);
    assert.equal(t.candidates.length, 4);
  });

  test('writeOpenStandings em open: leaders e outros; em final_stretch: sem números', async () => {
    await seedPairs();
    await seedBallot('a2', 'b1', 3);
    const t = await computeTally(db, PROJECT_ID, TID, CAT);
    const base = {phase: 'open', awardLabel: 'Melhor jogador da competição', prizeText: 'Troféu', openedAt: null, closedAt: null, announcedAt: null};
    await writeOpenStandings(db, TID, CAT, t, base);
    const open = (await db.doc(votingPaths(TID).standings(CAT)).get()).data();
    assert.equal(open.phase, 'open');
    assert.equal(open.leaders.length, 1, 'só quem tem voto');
    assert.equal(open.leaders[0].pct, 100);
    assert.equal(open.othersCount, 0);
    assert.equal(open.candidates.length, 4);
    assert.equal(open.candidateCount, 4);
    assert.equal(open.voterCount, 1);

    await writeOpenStandings(db, TID, CAT, t, {...base, phase: 'final_stretch'});
    const fs = (await db.doc(votingPaths(TID).standings(CAT)).get()).data();
    assert.equal(fs.phase, 'final_stretch');
    for (const f of ['leaders', 'othersCount', 'othersPct', 'voterCount']) assert.equal(f in fs, false, f);
    assert.equal(fs.candidateCount, 4);
    assert.equal(fs.candidates.length, 4);
  });

  test('writeTally grava linhas, totais e vencedores', async () => {
    await seedPairs();
    await seedBallot('a2', 'b1', 3);
    const t = await computeTally(db, PROJECT_ID, TID, CAT);
    await writeTally(db, TID, CAT, t, {closedBy: 'final', closedAt: null});
    const d = (await db.doc(votingPaths(TID).tallies(CAT)).get()).data();
    assert.equal(d.totalPoints, 3);
    assert.equal(d.athleteVoters, 1);
    assert.equal(d.athleteTotal, 4);
    assert.equal(d.newAccountVoters, 0);
    assert.deepEqual(d.winnerUids, ['b1']);
    assert.equal(d.sharedPrize, false);
    assert.equal(d.closedBy, 'final');
    assert.equal(d.rows.length, 4);
  });
});
