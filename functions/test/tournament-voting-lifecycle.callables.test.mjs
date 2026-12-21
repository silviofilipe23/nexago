/**
 * Ciclo de vida da votação do destaque contra o emulador do Firestore: abre
 * quando a chave é publicada, fecha quando a final termina (ou na rede de
 * segurança da meia-noite) e a recontagem de cada minuto atualiza a parcial,
 * entra na reta final e anuncia sozinha 2 horas depois do fechamento.
 * `now` e a entrega de push são injetados (sem relógio nem push real).
 */

import {beforeEach, describe, test} from 'node:test';
import assert from 'node:assert/strict';
import {initializeApp} from 'firebase-admin/app';
import {getFirestore, Timestamp} from 'firebase-admin/firestore';

const PROJECT_ID = process.env.GCLOUD_PROJECT ?? 'nexago-callables-test';
if (!process.env.FIRESTORE_EMULATOR_HOST) {
  throw new Error('FIRESTORE_EMULATOR_HOST ausente — rode via emulators:exec.');
}
initializeApp({projectId: PROJECT_ID});
const db = getFirestore();

const {
  closeCategoryVoting, recountCategoryVoting, runTournamentVotingRecount, writeActiveStandings,
} = await import('../lib/tournament-voting-lifecycle.js');
const {castTournamentVoteCore, defaultVotingDeps} = await import('../lib/tournament-voting-callables.js');
const {votingPaths, computeTally, loadCategoryMatches} = await import('../lib/tournament-voting-data.js');
const {runGenerateCategoryBracket} = await import('../lib/organizer-category-ops.js');
const {onTournamentMatchCompletedAdvance} = await import('../lib/organizer-match-ops.js');

const TID = 't1';
const BASE = `artifacts/${PROJECT_ID}/public/data`;
const P = votingPaths(TID);
const OPENED_AT = Timestamp.fromDate(new Date('2026-12-01T12:00:00Z'));
const NOW = Date.parse('2026-12-20T15:00:00Z');
const OLD_ACCOUNT = Date.parse('2025-01-01T00:00:00Z');
const NEW_ACCOUNT = Date.parse('2026-12-10T00:00:00Z');
const HOUR = 60 * 60 * 1000;

function fakeDeps(nowMs = NOW) {
  const sent = [];
  const calls = {loadMatches: 0, computeTally: 0, tallyWithMatches: 0};
  return {sent, calls, deps: {
    now: () => nowMs,
    deliver: async (input) => {
      sent.push(input);
    },
    loadMatches: async (...args) => {
      calls.loadMatches += 1;
      return loadCategoryMatches(...args);
    },
    computeTally: async (...args) => {
      calls.computeTally += 1;
      if (args[4]) calls.tallyWithMatches += 1;
      return computeTally(...args);
    },
  }};
}

async function clearFirestore() {
  const url = `http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${PROJECT_ID}/databases/(default)/documents`;
  const res = await fetch(url, {method: 'DELETE'});
  if (!res.ok) throw new Error(`Falha ao limpar o emulador: ${res.status}`);
}

async function seedTournament(extra = {}) {
  await db.doc(`tournaments/${TID}`).set({
    name: 'Open Verão',
    sport: 'Vôlei de Praia',
    managerId: 'mgr',
    startAt: Timestamp.fromDate(new Date('2026-12-19T00:00:00Z')),
    endAt: Timestamp.fromDate(new Date('2026-12-21T00:00:00Z')),
    categories: [
      {id: 'c1', categoryName: 'Masculino Open', genderType: 'male'},
      {id: 'c2', categoryName: 'Feminino B', genderType: 'female'},
    ],
    categoryOps: {c1: {bracketStatus: 'published'}},
    ...extra,
  });
}

const PEOPLE = {
  tA: ['a1', 'a2'], tB: ['b1', 'b2'], tC: ['c1u', 'c2u'], tD: ['d1', 'd2'], tF: ['f1', 'f2'],
};

async function seedPeople() {
  for (const [teamId, uids] of Object.entries(PEOPLE)) {
    const categoryId = teamId === 'tF' ? 'c2' : 'c1';
    for (const uid of uids) {
      await db.doc(`public_profiles/${uid}`).set({nickname: uid.toUpperCase()});
    }
    await db.doc(`${BASE}/teams/${teamId}`).set({
      tournamentId: TID, categoryId, registrationPaid: true, player1Id: uids[0], player2Id: uids[1],
    });
    await db.doc(`${BASE}/inscriptions/i_${teamId}`).set({
      tournamentId: TID, categoryId, teamId, isPaid: true, waitlist: false, partnerPending: false,
    });
  }
}

async function seedConfig(categories = {c1: {enabled: true, prizeText: 'R$ 200', customAwardName: null}}) {
  await db.doc(P.config).set({
    enabled: true, awardName: 'Melhor jogador da competição', firstOpenedAt: OPENED_AT, categories,
  });
}

async function seedStandings(cat, phase, extra = {}) {
  await db.doc(P.standings(cat)).set({
    tournamentId: TID, categoryId: cat, phase, awardLabel: 'Melhor jogador da competição',
    prizeText: 'R$ 200', openedAt: OPENED_AT, closedAt: null, announcedAt: null, ...extra,
  });
}

async function seedBallot(voterUid, candidateUid, weight, extra = {}) {
  await db.doc(P.ballot('c1', voterUid)).set({
    categoryId: 'c1', voterUid, candidateUid, weight, phoneKey: '', pendingPhone: false, newAccount: false,
    createdAt: Timestamp.fromMillis(NOW - HOUR), updatedAt: Timestamp.fromMillis(NOW - HOUR),
    ...extra,
  });
}

async function seedMatch(id, data) {
  await db.doc(`${BASE}/matches/${id}`).set({tournamentId: TID, categoryId: 'c1', ...data});
}

async function doc(path) {
  const snap = await db.doc(path).get();
  return snap.exists ? snap.data() : null;
}

async function notifications(uid) {
  const snap = await db.collection(`users/${uid}/notifications`).get();
  return snap.docs.map((d) => d.data());
}

describe('abertura pela chave publicada', () => {
  beforeEach(async () => {
    await clearFirestore();
    await seedTournament({categoryOps: {}});
    await seedPeople();
  });

  test('publicar a chave com votação ligada → standings open', async () => {
    await seedConfig();
    await db.doc(P.config).update({firstOpenedAt: null});
    await runGenerateCategoryBracket('mgr', {tournamentId: TID, categoryId: 'c1', format: 'single_elimination'});
    const s = await doc(P.standings('c1'));
    assert.equal(s?.phase, 'open');
    assert.equal(s.candidateCount, 8);
    assert.ok((await doc(P.config)).firstOpenedAt, 'firstOpenedAt gravado');
  });

  test('publicar a chave sem votação → nada', async () => {
    await runGenerateCategoryBracket('mgr', {tournamentId: TID, categoryId: 'c1', format: 'single_elimination'});
    assert.equal(await doc(P.standings('c1')), null);
  });
});

describe('fechamento pela final', () => {
  const final = {tournamentId: TID, categoryId: 'c1', matchType: 'Final', teamAId: 'tA', teamBId: 'tB', status: 'Completed', winnerId: 'tA'};
  const event = (before, after) => ({
    params: {appId: PROJECT_ID, matchId: 'mFinal'},
    data: {before: {data: () => before}, after: {data: () => after}},
  });

  beforeEach(async () => {
    await clearFirestore();
    await seedTournament();
    await seedPeople();
    await seedConfig();
    await seedStandings('c1', 'final_stretch');
    await seedBallot('b1', 'a1', 3);
    await seedBallot('x1', 'a1', 1);
    await seedBallot('x2', 'b2', 1);
    await seedMatch('mFinal', final);
  });

  test('concluir a final → closed, tally com vencedor, push à gestão; corrigir o placar não muda nada', async () => {
    await onTournamentMatchCompletedAdvance.run(event({...final, status: 'Scheduled', winnerId: ''}, final));

    const s = await doc(P.standings('c1'));
    assert.equal(s.phase, 'closed');
    assert.ok(s.closedAt, 'closedAt gravado');
    assert.equal(s.leaders, undefined, 'público sem números');
    assert.equal(s.othersPct, undefined);
    assert.equal(s.candidates.length, 8);
    const tally = await doc(P.tallies('c1'));
    assert.equal(tally.closedBy, 'final');
    assert.deepEqual(tally.winnerUids, ['a1']);
    assert.equal(tally.closedAt.toMillis(), s.closedAt.toMillis());
    const pushes = (await notifications('mgr')).filter((n) => n.type === 'tournament_voting_closed');
    assert.equal(pushes.length, 1);
    assert.equal(pushes[0].data?.webUrl ?? pushes[0].webUrl, `/painel/eventos/${TID}/destaque/c1`);
    assert.equal((await doc(`tournaments/${TID}`)).categoryOps.c1.bracketStatus, 'completed', 'conclusão intacta');

    // Placar corrigido (outro vencedor): o trigger roda de novo e a votação não muda.
    await seedBallot('x3', 'b2', 1);
    await onTournamentMatchCompletedAdvance.run(event(final, {...final, winnerId: 'tB'}));
    const again = await doc(P.tallies('c1'));
    assert.deepEqual(again.winnerUids, ['a1']);
    assert.equal(again.publicVoters, tally.publicVoters);
    assert.equal((await doc(P.standings('c1'))).closedAt.toMillis(), s.closedAt.toMillis());
    assert.equal((await notifications('mgr')).filter((n) => n.type === 'tournament_voting_closed').length, 1);
  });

  test('closeCategoryVoting é idempotente e não reabre', async () => {
    const {deps, sent} = fakeDeps();
    assert.equal(await closeCategoryVoting(db, PROJECT_ID, TID, 'c1', 'final', deps), true);
    assert.equal(await closeCategoryVoting(db, PROJECT_ID, TID, 'c1', 'deadline', deps), false);
    assert.equal((await doc(P.tallies('c1'))).closedBy, 'final');
    assert.equal(sent.length, 1);
    assert.equal(sent[0].userId, 'mgr');
    assert.equal(sent[0].type, 'tournament_voting_closed');
    assert.deepEqual(sent[0].data, {
      tournamentId: TID, categoryId: 'c1',
      url: `/organizer/tournaments/${TID}`, webUrl: `/painel/eventos/${TID}/destaque/c1`,
    });
  });

  test('categoria sem votação ativa (waiting/cancelled/sem doc) → não fecha', async () => {
    const {deps, sent} = fakeDeps();
    await seedStandings('c1', 'cancelled');
    assert.equal(await closeCategoryVoting(db, PROJECT_ID, TID, 'c1', 'final', deps), false);
    assert.equal(await closeCategoryVoting(db, PROJECT_ID, TID, 'c2', 'final', deps), false);
    assert.equal((await doc(P.standings('c1'))).phase, 'cancelled');
    assert.equal(await doc(P.tallies('c1')), null);
    assert.equal(sent.length, 0);
  });
});

describe('recontagem', () => {
  beforeEach(async () => {
    await clearFirestore();
    await seedTournament({endAt: Timestamp.fromDate(new Date('2027-03-14T00:00:00Z'))});
    await seedPeople();
    await seedConfig();
    await seedMatch('mSemi1', {matchType: 'Semifinal', teamAId: 'tA', teamBId: 'tC', status: 'Scheduled'});
    await seedMatch('mFinal', {matchType: 'Final', teamAId: '', teamBId: '', status: 'Scheduled'});
  });

  test('open com votos → leaders e tally atualizados', async () => {
    await seedStandings('c1', 'open');
    await seedBallot('b1', 'a1', 3);
    await seedBallot('x1', 'c1u', 1);
    const {deps} = fakeDeps();
    assert.equal(await recountCategoryVoting(db, PROJECT_ID, TID, 'c1', deps), 'updated');
    const s = await doc(P.standings('c1'));
    assert.equal(s.phase, 'open');
    // Só quem tem voto aparece: candidato com 0 ponto não vira "na frente".
    assert.deepEqual(s.leaders.map((l) => [l.uid, l.pct]), [['a1', 75], ['c1u', 25]]);
    assert.equal(s.othersCount, 0);
    assert.equal(s.othersPct, 0);
    assert.equal(s.voterCount, 2);
    assert.equal(s.awardLabel, 'Melhor jogador da competição', 'rótulo preservado');
    assert.equal(s.openedAt.toMillis(), OPENED_AT.toMillis(), 'openedAt preservado');
    const tally = await doc(P.tallies('c1'));
    assert.equal(tally.closedBy, null);
    assert.equal(tally.totalPoints, 4);

    const updatedAt = s.updatedAt.toMillis();
    assert.equal(await recountCategoryVoting(db, PROJECT_ID, TID, 'c1', deps), 'unchanged');
    assert.equal((await doc(P.standings('c1'))).updatedAt.toMillis(), updatedAt, 'nada mudou → sem escrita');
  });

  test('final com as duas equipes → final_stretch sem números no público', async () => {
    await seedStandings('c1', 'open', {leaders: [{uid: 'a1', pct: 100}], othersCount: 0, othersPct: 0});
    await seedBallot('b1', 'a1', 3);
    await db.doc(`${BASE}/matches/mFinal`).update({teamAId: 'tA', teamBId: 'tB'});
    const {deps} = fakeDeps();
    await recountCategoryVoting(db, PROJECT_ID, TID, 'c1', deps);
    const s = await doc(P.standings('c1'));
    assert.equal(s.phase, 'final_stretch');
    assert.equal(s.leaders, undefined);
    assert.equal(s.othersCount, undefined);
    assert.equal(s.othersPct, undefined);
    assert.equal('voterCount' in s, false, 'T5-e: sem voterCount fora de open');
    assert.equal(s.candidateCount, 8, 'candidateCount fica');
    assert.equal((await doc(P.tallies('c1'))).rows[0].uid, 'a1', 'gestão segue com a apuração');
  });

  test('endAt vencido → closed com closedBy deadline e push à gestão', async () => {
    await db.doc(`tournaments/${TID}`).update({endAt: Timestamp.fromDate(new Date('2026-12-18T00:00:00Z'))});
    await seedStandings('c1', 'open');
    await seedBallot('b1', 'a1', 3);
    const {deps, sent} = fakeDeps();
    assert.equal(await recountCategoryVoting(db, PROJECT_ID, TID, 'c1', deps), 'closed');
    const s = await doc(P.standings('c1'));
    assert.equal(s.phase, 'closed');
    assert.equal(s.closedAt.toMillis(), NOW);
    assert.equal(s.leaders, undefined);
    assert.equal('voterCount' in s, false, 'T5-e: closed sem voterCount');
    const tally = await doc(P.tallies('c1'));
    assert.equal(tally.closedBy, 'deadline');
    assert.deepEqual(tally.winnerUids, ['a1']);
    assert.deepEqual(sent.map((n) => [n.userId, n.type]), [['mgr', 'tournament_voting_closed']]);
  });

  test('closed há mais de 2 h → announced; antes disso fica closed', async () => {
    await seedStandings('c1', 'open');
    await seedBallot('b1', 'a1', 3);
    await seedBallot('x1', 'a1', 1);
    const closedAtMs = NOW - 3 * HOUR;
    await closeCategoryVoting(db, PROJECT_ID, TID, 'c1', 'final', fakeDeps(closedAtMs).deps);

    const early = fakeDeps(closedAtMs + HOUR);
    assert.equal(await recountCategoryVoting(db, PROJECT_ID, TID, 'c1', early.deps), 'unchanged');
    assert.equal((await doc(P.standings('c1'))).phase, 'closed');

    const late = fakeDeps(NOW);
    const stats = await runTournamentVotingRecount(db, PROJECT_ID, late.deps);
    assert.equal(stats.announced, 1);
    const s = await doc(P.standings('c1'));
    assert.equal(s.phase, 'announced');
    assert.deepEqual(s.winners.map((w) => w.uid), ['a1']);
    assert.equal('voterCount' in s, false, 'T5-e: announced sem voterCount');
    assert.deepEqual([s.athleteVoters, s.athleteTotal, s.publicVoters], [1, 8, 1], 'campos do contrato ficam');
    const types = late.sent.map((n) => `${n.userId}:${n.type}`).sort();
    assert.deepEqual(types, ['a1:tournament_voting_winner', 'b1:tournament_voting_result', 'x1:tournament_voting_result']);

    const after = fakeDeps(NOW + HOUR);
    const again = await runTournamentVotingRecount(db, PROJECT_ID, after.deps);
    assert.equal(again.processed, 0, 'announced sai da consulta');
    assert.equal(after.sent.length, 0);
  });

  test('ballot pendente: SMS confirmado não conta sozinho; o re-voto promove e a recontagem conta', async () => {
    await seedStandings('c1', 'open');
    await seedBallot('n1', 'a1', 1, {pendingPhone: true, newAccount: true});
    await db.doc('users/n1').set({phoneVerified: true});
    const {deps} = fakeDeps();
    await recountCategoryVoting(db, PROJECT_ID, TID, 'c1', deps);
    assert.equal((await doc(P.standings('c1'))).voterCount, 0, 'a recontagem não promove o ballot');
    assert.equal((await doc(P.ballot('c1', 'n1'))).pendingPhone, true);

    const voteDeps = {...defaultVotingDeps, accountCreatedMs: async (uid) => (uid === 'n1' ? NEW_ACCOUNT : OLD_ACCOUNT)};
    const res = await castTournamentVoteCore(db, PROJECT_ID, 'n1', {tournamentId: TID, categoryId: 'c1', candidateUid: 'a1'}, voteDeps);
    assert.equal(res.status, 'counted');
    await recountCategoryVoting(db, PROJECT_ID, TID, 'c1', deps);
    const s = await doc(P.standings('c1'));
    assert.equal(s.voterCount, 1);
    assert.equal(s.leaders[0].uid, 'a1');
    assert.equal((await doc(P.tallies('c1'))).newAccountVoters, 1);
  });

  test('fechar entre a leitura e a escrita → a recontagem não grava parcial', async () => {
    await seedStandings('c1', 'open');
    await seedBallot('b1', 'a1', 3);
    const staleTally = await computeTally(db, PROJECT_ID, TID, 'c1');
    await closeCategoryVoting(db, PROJECT_ID, TID, 'c1', 'final', fakeDeps().deps);
    const closedStandings = await doc(P.standings('c1'));
    const closedTally = await doc(P.tallies('c1'));

    assert.equal(await writeActiveStandings(db, TID, 'c1', staleTally, 'open'), false);
    const s = await doc(P.standings('c1'));
    assert.equal(s.phase, 'closed');
    assert.equal(s.leaders, undefined);
    assert.equal(s.updatedAt.toMillis(), closedStandings.updatedAt.toMillis());
    const tally = await doc(P.tallies('c1'));
    assert.equal(tally.closedBy, 'final');
    assert.equal(tally.updatedAt.toMillis(), closedTally.updatedAt.toMillis());
  });

  test('a consulta acha só open/final_stretch/closed e segue mesmo sem torneio', async () => {
    await seedStandings('c1', 'open');
    await seedStandings('c2', 'waiting');
    await db.doc('tournamentVoting/t2/votingStandings/cx').set({
      tournamentId: 't2', categoryId: 'cx', phase: 'open', awardLabel: 'Destaque', prizeText: 'Troféu',
    });
    await db.doc('tournamentVoting/t3/votingStandings/cy').set({tournamentId: 't3', categoryId: 'cy', phase: 'cancelled'});
    const {deps} = fakeDeps();
    const stats = await runTournamentVotingRecount(db, PROJECT_ID, deps);
    assert.equal(stats.processed, 2);
    assert.equal(stats.failed, 0);
    assert.equal(stats.cancelled, 1);
    assert.equal((await doc(P.standings('c2'))).phase, 'waiting');
    const orphan = await doc('tournamentVoting/t2/votingStandings/cx');
    assert.equal(orphan.phase, 'cancelled', 'torneio apagado: cancela e sai da consulta');
    assert.equal(orphan.awardLabel, 'Destaque');
    assert.equal((await runTournamentVotingRecount(db, PROJECT_ID, deps)).processed, 1);
  });

  test('lê as partidas uma vez por passo e passa à apuração', async () => {
    await seedStandings('c1', 'open');
    await seedBallot('b1', 'a1', 3);
    const {deps, calls} = fakeDeps();
    await recountCategoryVoting(db, PROJECT_ID, TID, 'c1', deps);
    assert.equal(calls.loadMatches, 1);
    assert.equal(calls.computeTally, 1);
    assert.equal(calls.tallyWithMatches, 1, 'computeTally recebe as partidas já lidas');
  });

  test('sem voto novo e fase igual → não apura nem grava; voto novo ou refresh → apura', async () => {
    await seedStandings('c1', 'open');
    await seedBallot('b1', 'a1', 3);
    const first = fakeDeps();
    assert.equal(await recountCategoryVoting(db, PROJECT_ID, TID, 'c1', first.deps), 'updated');
    const tally1 = await doc(P.tallies('c1'));
    const standings1 = await doc(P.standings('c1'));
    assert.ok(tally1.recountKey, 'marca gravada no tally');

    const idle = fakeDeps(NOW + 60_000);
    assert.equal(await recountCategoryVoting(db, PROJECT_ID, TID, 'c1', idle.deps), 'unchanged');
    assert.equal(idle.calls.computeTally, 0, 'nada novo → sem computeTally');
    assert.equal((await doc(P.tallies('c1'))).updatedAt.toMillis(), tally1.updatedAt.toMillis());
    assert.equal((await doc(P.standings('c1'))).updatedAt.toMillis(), standings1.updatedAt.toMillis());

    await seedBallot('x1', 'c1u', 1, {updatedAt: Timestamp.fromMillis(NOW)});
    const fresh = fakeDeps(NOW + 120_000);
    assert.equal(await recountCategoryVoting(db, PROJECT_ID, TID, 'c1', fresh.deps), 'updated');
    assert.equal(fresh.calls.computeTally, 1);
    assert.equal((await doc(P.standings('c1'))).voterCount, 2);

    await db.doc(P.ballot('c1', 'x1')).update({candidateUid: 'a1', updatedAt: Timestamp.fromMillis(NOW + 1000)});
    const changed = fakeDeps(NOW + 180_000);
    await recountCategoryVoting(db, PROJECT_ID, TID, 'c1', changed.deps);
    assert.equal(changed.calls.computeTally, 1, 'troca de candidato muda a marca');
    assert.equal((await doc(P.standings('c1'))).leaders[0].pct, 100);

    const standings2 = await doc(P.standings('c1'));
    const refresh = fakeDeps(NOW + 180_000 + 16 * 60_000);
    assert.equal(await recountCategoryVoting(db, PROJECT_ID, TID, 'c1', refresh.deps), 'unchanged');
    assert.equal(refresh.calls.computeTally, 1, 'refresh de 15 min apura de novo');
    assert.equal((await doc(P.standings('c1'))).updatedAt.toMillis(), standings2.updatedAt.toMillis(),
      'mesmo conteúdo → standings não regravado');
    const again = fakeDeps(NOW + 180_000 + 17 * 60_000);
    await recountCategoryVoting(db, PROJECT_ID, TID, 'c1', again.deps);
    assert.equal(again.calls.computeTally, 0, 'refresh grava a marca: o minuto seguinte pula');
  });

  test('final passa a ter as duas equipes sem voto novo → reta final mesmo assim', async () => {
    await seedStandings('c1', 'open');
    await seedBallot('b1', 'a1', 3);
    await recountCategoryVoting(db, PROJECT_ID, TID, 'c1', fakeDeps().deps);
    await db.doc(`${BASE}/matches/mFinal`).update({teamAId: 'tA', teamBId: 'tB'});
    const {deps, calls} = fakeDeps(NOW + 60_000);
    assert.equal(await recountCategoryVoting(db, PROJECT_ID, TID, 'c1', deps), 'updated');
    assert.equal(calls.computeTally, 1);
    assert.equal((await doc(P.standings('c1'))).phase, 'final_stretch');
  });
});

describe('recontagem cura categoria presa em waiting', () => {
  beforeEach(async () => {
    await clearFirestore();
    await seedPeople();
    await seedConfig({
      c1: {enabled: true, prizeText: 'R$ 200', customAwardName: null},
      c2: {enabled: true, prizeText: 'Troféu', customAwardName: null},
    });
  });

  test('waiting com a chave já publicada → a recontagem abre', async () => {
    await seedTournament();
    await seedStandings('c1', 'waiting', {openedAt: null});
    const stats = await runTournamentVotingRecount(db, PROJECT_ID, fakeDeps().deps);
    assert.equal(stats.opened, 1);
    assert.equal(stats.failed, 0);
    const s = await doc(P.standings('c1'));
    assert.equal(s.phase, 'open');
    assert.equal(s.candidateCount, 8);
    assert.deepEqual(s.leaders, []);
  });

  test('waiting sem chave publicada → continua waiting', async () => {
    await seedTournament({categoryOps: {}});
    await seedStandings('c1', 'waiting', {openedAt: null});
    await seedStandings('c2', 'waiting', {openedAt: null});
    const stats = await runTournamentVotingRecount(db, PROJECT_ID, fakeDeps().deps);
    assert.equal(stats.opened, 0);
    assert.equal(stats.failed, 0);
    assert.equal((await doc(P.standings('c1'))).phase, 'waiting');
    assert.equal((await doc(P.standings('c2'))).phase, 'waiting');
  });

  test('waiting com a chave já concluída → sai (nunca abre, ruling T4-a)', async () => {
    await seedTournament({categoryOps: {c1: {bracketStatus: 'completed'}}});
    await seedStandings('c1', 'waiting', {openedAt: null});
    const stats = await runTournamentVotingRecount(db, PROJECT_ID, fakeDeps().deps);
    assert.equal(stats.opened, 0);
    assert.equal(stats.dropped, 1);
    assert.equal(await doc(P.standings('c1')), null);
  });
});
