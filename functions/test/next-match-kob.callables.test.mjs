/**
 * Card da tela bloqueada no Rei/Rainha da Praia pela callable REAL (`.run()`, contra o emulador do
 * Firestore): a consulta acha os jogos do atleta pelo elenco, já que o lado não é equipe dele.
 *
 * Uso: `npm run test:callables`.
 */
import {before, test} from 'node:test';
import assert from 'node:assert/strict';
import {initializeApp} from 'firebase-admin/app';
import {getFirestore, Timestamp} from 'firebase-admin/firestore';

const PROJECT_ID = process.env.GCLOUD_PROJECT ?? 'nexago-callables-test';
if (!process.env.FIRESTORE_EMULATOR_HOST) {
  throw new Error('FIRESTORE_EMULATOR_HOST ausente — rode via `npm run test:callables`.');
}
initializeApp({projectId: PROJECT_ID});
const db = getFirestore();

const {startNextMatchActivity} = await import('../lib/next-match-live-activity.js');
const {dayKeyFromEventDate} = await import('../lib/event-timezone.js');

const TID = 'tKob';
const BASE = `artifacts/${PROJECT_ID}/public/data`;
const NAMES = {s1: 'Ana Lima', s2: 'Bia Costa', s3: 'Duda Reis', s4: 'Fabi Souza', s5: 'Gabi Melo'};
const now = new Date();
const dayKey = dayKeyFromEventDate(now);

function game({round, sideA, sideB, ...rest}) {
  const key = (ids) => `kobside_${ids.join('_')}`;
  const label = (ids) => ids.map((id) => NAMES[id]).join(' / ');
  return {
    tournamentId: TID, categoryId: 'rainha', matchType: 'kob_round', kobStage: 1, kobGroupId: 'A',
    round, matchNumber: round, status: 'Scheduled', courtName: '1', dayKey,
    scheduleTime: Timestamp.fromDate(now),
    teamAId: key(sideA), teamBId: key(sideB),
    teamADescription: label(sideA), teamBDescription: label(sideB),
    kobSideA: sideA, kobSideB: sideB, kobTeamIds: [...sideA, ...sideB], ...rest,
  };
}

const start = (uid, teamIds) => startNextMatchActivity.run({
  auth: {uid, token: {}}, data: {tournamentId: TID, teamIds}, rawRequest: {headers: {}}, acceptsStreaming: false,
});

before(async () => {
  await db.doc(`${BASE}/tournaments/${TID}`).set({
    name: 'Torneio de teste', categories: [{id: 'rainha', name: 'Rainha da Praia'}],
  });
  await Promise.all(Object.keys(NAMES).map((id) => db.doc(`${BASE}/teams/${id}`).set({
    tournamentId: TID, categoryId: 'rainha', teamSize: 1, memberUids: [`u_${id}`], player1Id: `u_${id}`, player2Id: '',
  })));
  await db.doc(`${BASE}/matches/g1`).set(game({
    round: 1, sideA: ['s1', 's4'], sideB: ['s2', 's3'],
    status: 'Completed', winnerId: 'kobside_s2_s3', sets: [{a: 15, b: 21}],
  }));
  await db.doc(`${BASE}/matches/g2`).set(game({round: 2, sideA: ['s2', 's5'], sideB: ['s3', 's4']}));
  await db.doc(`${BASE}/matches/g3`).set(game({round: 3, sideA: ['s3', 's5'], sideB: ['s1', 's2']}));
});

test('o card nasce com o jogo do elenco, pulando a rodada de folga', async () => {
  const {state, attributes} = await start('u_s1', ['s1']);

  assert.equal(state.matchId, 'g3');
  assert.equal(state.opponent, 'Duda Reis / Gabi Melo');
  assert.equal(state.phaseLabel, 'Com Bia · Grupo A · Rodada 3');
  assert.equal(state.day[0].label, 'D 0–1');
  assert.equal(attributes.categoryName, 'Rainha da Praia');
  const saved = (await db.doc(`nextMatchActivities/u_s1_${TID}`).get()).data();
  assert.deepEqual(saved.teamIds, ['s1']);
});

test('equipe solo de outra pessoa não abre card', async () => {
  assert.deepEqual(await start('u_s1', ['s2']), {state: null});
});
