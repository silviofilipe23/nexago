/**
 * Geração da categoria Rei/Rainha da Praia pela callable REAL (`.run()`, contra o emulador do
 * Firestore): partidas gravadas, retrato em `categoryOps`, recusas e equipe solo "em chave".
 *
 * Uso: `npm run test:callables`.
 */
import {beforeEach, test} from 'node:test';
import assert from 'node:assert/strict';
import {execFile} from 'node:child_process';
import {fileURLToPath} from 'node:url';
import {promisify} from 'node:util';
import {initializeApp} from 'firebase-admin/app';
import {getFirestore} from 'firebase-admin/firestore';

const PROJECT_ID = process.env.GCLOUD_PROJECT ?? 'nexago-callables-test';
if (!process.env.FIRESTORE_EMULATOR_HOST) {
  throw new Error('FIRESTORE_EMULATOR_HOST ausente — rode via `npm run test:callables`.');
}
initializeApp({projectId: PROJECT_ID});
const db = getFirestore();

const {generateCategoryBracket} = await import('../lib/organizer-category-ops.js');
const {teamAppearsInAnyMatch} = await import('../lib/tournament-team-matches.js');

const TID = 't1';
const MANAGER = 'uManager';
const KOB = 'rei';
const PAIRS = 'duplas';
const BASE = `artifacts/${PROJECT_ID}/public/data`;
const KOB_CONFIG = {groupCount: 2, groupSize: 4, qualifiers: 4, pointsPerWin: 3};
const ATHLETES = 8;

const soloId = (n) => `solo_${n}`;
const soloIds = (from, to) => Array.from({length: to - from + 1}, (_, i) => soloId(from + i));

function generate(data) {
  return generateCategoryBracket.run({
    auth: {uid: MANAGER, token: {}},
    data: {tournamentId: TID, categoryId: KOB, format: 'king_of_beach', ...data},
    rawRequest: {headers: {}},
    acceptsStreaming: false,
  });
}

async function clearFirestore() {
  const url = `http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${PROJECT_ID}/databases/(default)/documents`;
  const res = await fetch(url, {method: 'DELETE'});
  if (!res.ok) throw new Error(`Falha ao limpar o emulador: ${res.status}`);
}

async function seedSolo(n, {isPaid = true} = {}) {
  const uid = `u${n}`;
  await db.doc(`public_profiles/${uid}`).set({nickname: `Atleta${n}`, fullName: `Nome Completo ${n}`});
  await db.doc(`${BASE}/teams/${soloId(n)}`).set({
    tournamentId: TID, categoryId: KOB, teamSize: 1, captainUid: uid,
    memberUids: [uid], player1Id: uid, player2Id: '',
  });
  await db.doc(`${BASE}/inscriptions/insc_${n}`).set({
    tournamentId: TID, categoryId: KOB, teamId: soloId(n), teamSize: 1,
    isPaid, waitlist: false, partnerPending: false, participantUids: [uid],
  });
}

async function seed() {
  await db.doc(`tournaments/${TID}`).set({
    managerId: MANAGER,
    name: 'Torneio com Rei da Praia',
    status: 'open',
    sport: 'beach_volleyball',
    categories: [
      {
        id: KOB, name: 'Rei da Praia', bracketFormat: 'king_of_beach', teamSize: 1,
        disputeType: 'individual', genderType: 'male', maxTeams: 16, kobConfig: KOB_CONFIG,
      },
      {id: PAIRS, name: 'Duplas', bracketFormat: 'groups_knockout', maxTeams: 16},
    ],
  });
  for (let n = 1; n <= ATHLETES; n++) await seedSolo(n);
}

async function matches() {
  const snap = await db.collection(`${BASE}/matches`)
    .where('tournamentId', '==', TID).where('categoryId', '==', KOB).get();
  return snap.docs.map((d) => d.data()).sort((a, b) => a.matchNumber - b.matchNumber);
}

async function kobOps() {
  return (await db.doc(`tournaments/${TID}`).get()).data().categoryOps[KOB];
}

async function rejection(promise) {
  try {
    await promise;
  } catch (error) {
    return {code: error?.code, reason: error?.details?.reason, details: error?.details};
  }
  return null;
}

beforeEach(async () => {
  await clearFirestore();
  await seed();
});

test('gera classificatória, vagas da segunda fase e final', async () => {
  const seeds = soloIds(1, ATHLETES);
  const result = await generate({seeds});

  // 2 grupos de 4 (3 jogos cada) + segunda fase de 4 (3 jogos) + final.
  assert.deepEqual(result, {matchCount: 10, format: 'king_of_beach'});
  const all = await matches();
  assert.equal(all.length, 10);
  const stage1 = all.filter((m) => m.matchType === 'kob_round' && m.kobStage === 1);
  const stage2 = all.filter((m) => m.matchType === 'kob_round' && m.kobStage === 2);
  const finals = all.filter((m) => m.matchType === 'kob_final');
  assert.equal(stage1.length, 6);
  assert.equal(stage2.length, 3);
  assert.equal(finals.length, 1);

  for (const m of stage1) {
    assert.equal(m.kobTeamIds.length, 4);
    assert.match(m.teamAId, /^kobside_solo_\d_solo_\d$/);
    // Nome vem do perfil público do atleta da equipe solo, na ordem do lado.
    assert.equal(m.teamADescription, m.kobSideA.map((id) => id.replace('solo_', 'Atleta')).join(' / '));
    assert.equal(m.kobSlots, undefined);
  }
  for (const m of [...stage2, ...finals]) {
    assert.equal(m.teamAId, '');
    assert.equal(m.teamBId, '');
    assert.deepEqual(m.kobTeamIds, []);
    assert.equal(m.kobSlots.A.length, 2);
  }
  assert.ok(all.every((m) => m.status === 'Scheduled' && m.isGroupMatch === false && m.poolId === ''));
  assert.ok(all.every((m) => m.createdAt && m.updatedAt && m.scoringProfile && m.bestOf >= 1));

  const {updatedAt, ...ops} = await kobOps();
  assert.ok(updatedAt);
  assert.deepEqual(ops, {
    bracketStatus: 'published',
    bracketFormatOverride: 'king_of_beach',
    seeds,
    bracketConfig: KOB_CONFIG,
    groupsPreview: [
      {id: 'A', teamIds: [soloId(1), soloId(4), soloId(5), soloId(8)]},
      {id: 'B', teamIds: [soloId(2), soloId(3), soloId(6), soloId(7)]},
    ],
  });
});

test('grava a configuração efetiva e os grupos montados na tela, não o planejado', async () => {
  await seedSolo(9);
  const groupsPreview = [
    {id: 'A', teamIds: soloIds(1, 5)},
    {id: 'B', teamIds: soloIds(6, 9)},
  ];
  const {matchCount} = await generate({
    groupsPreview,
    bracketConfig: {groupCount: 9, groupSize: 4, qualifiers: 5, pointsPerWin: 2, lixo: 'x'},
  });

  assert.equal(matchCount, 5 + 3 + 5 + 1);
  const ops = await kobOps();
  assert.deepEqual(ops.bracketConfig, {groupCount: 2, groupSize: 5, qualifiers: 5, pointsPerWin: 2});
  assert.deepEqual(ops.groupsPreview, groupsPreview);
});

test('regerar troca as partidas e zera os retratos das fases seguintes', async () => {
  await generate();
  const ref = db.doc(`tournaments/${TID}`);
  await ref.set({
    categoryOps: {
      [KOB]: {
        kobStage2: {qualified: soloIds(1, 4)},
        kobFinal: {finalists: [soloId(1), soloId(2)], partners: [soloId(3), soloId(4)], third: null},
        bracketConfig: {qualifiersPerGroup: 2},
        championTeamId: soloId(1),
        completedAt: new Date(),
      },
    },
  }, {merge: true});
  const played = await db.collection(`${BASE}/matches`).where('kobStage', '==', 1).limit(1).get();
  await played.docs[0].ref.update({status: 'Completed', winnerId: played.docs[0].data().teamAId});

  const refused = await rejection(generate());
  assert.equal(refused.reason, 'bracket_has_results');
  assert.ok((await kobOps()).kobStage2, 'a recusa não apaga nada');

  await generate({force: true});
  const all = await matches();
  assert.equal(all.length, 10);
  assert.ok(all.every((m) => m.status === 'Scheduled'));
  const ops = await kobOps();
  assert.ok(!('kobStage2' in ops));
  assert.ok(!('kobFinal' in ops));
  assert.ok(!('championTeamId' in ops), 'o campeão era da chave anterior');
  assert.ok(!('completedAt' in ops));
  assert.deepEqual(ops.bracketConfig, KOB_CONFIG);
});

test('categoria publicada e estragada por app antigo não vira chave de duplas', async () => {
  await generate();
  const ref = db.doc(`tournaments/${TID}`);
  const {categories} = (await ref.get()).data();
  await ref.update({
    categories: categories.map(({kobConfig, ...c}) => (c.id === KOB ? {...c, bracketFormat: 'groups_knockout'} : c)),
  });

  const error = await rejection(generate({format: 'groups_knockout'}));

  assert.equal(error?.reason, 'kob_format_mismatch');
  assert.ok((await matches()).every((m) => m.matchType.startsWith('kob_')));
});

test('grupo malformado no pedido: kob_invalid_layout, sem gravar', async () => {
  const error = await rejection(generate({groupsPreview: [{id: 'A'}, {teamIds: soloIds(5, 8)}]}));
  assert.equal(error?.code, 'failed-precondition');
  assert.equal(error?.reason, 'kob_invalid_layout');
  assert.equal((await matches()).length, 0);
});

test('limpeza de equipes: a órfã que está em jogo de Rei é preservada', async () => {
  await generate();
  await seedSolo(9);
  for (const n of [1, 9]) await db.doc(`${BASE}/inscriptions/insc_${n}`).delete();
  const script = fileURLToPath(new URL('../scripts/cleanup-incomplete-teams.js', import.meta.url));

  const {stdout} = await promisify(execFile)(
    process.execPath, [script, '--project', PROJECT_ID, '--only', 'teams']);

  assert.match(stdout, /órfã mas aparece em partida \(preservada\): 1/);
  assert.ok(!stdout.includes(soloId(1)), 'a equipe em jogo não entra na lista a apagar');
  assert.ok(stdout.includes(soloId(9)), 'a que não joga continua sendo lixo');
});

test('formato do pedido diferente do da categoria é recusado sem gravar nada', async () => {
  // O app antigo não conhece Rei e manda o padrão, ou nada.
  for (const data of [
    {format: 'single_elimination'},
    {format: 'groups_knockout'},
    {format: undefined},
    {categoryId: PAIRS},
  ]) {
    const error = await rejection(generate(data));
    assert.equal(error?.code, 'failed-precondition');
    assert.equal(error?.reason, 'kob_format_mismatch');
  }
  assert.equal((await matches()).length, 0);
  assert.equal((await db.doc(`tournaments/${TID}`).get()).data().categoryOps, undefined);
});

test('menos de 4 atletas pagos: kob_field_too_small', async () => {
  for (let n = 4; n <= ATHLETES; n++) await seedSolo(n, {isPaid: false});
  const error = await rejection(generate());
  assert.equal(error?.code, 'failed-precondition');
  assert.equal(error?.reason, 'kob_field_too_small');
  assert.equal(error?.details.teamCount, 3);
  assert.equal((await matches()).length, 0);
});

test('erro do construtor chega com `reason` e os números em `details`', async () => {
  const layout = await rejection(generate({bracketConfig: {...KOB_CONFIG, groupCount: 3}}));
  assert.equal(layout?.code, 'failed-precondition');
  assert.deepEqual(layout?.details, {reason: 'kob_invalid_layout', athleteCount: 8, groupCount: 3});

  const qualifiers = await rejection(generate({bracketConfig: {...KOB_CONFIG, qualifiers: 8}}));
  assert.equal(qualifiers?.reason, 'kob_invalid_qualifiers');
});

test('equipe solo em jogo de Rei conta como em chave; a que não joga, não', async () => {
  assert.equal(await teamAppearsInAnyMatch(db, PROJECT_ID, soloId(1)), false);
  await seedSolo(9, {isPaid: false});
  await generate();
  assert.equal(await teamAppearsInAnyMatch(db, PROJECT_ID, soloId(1)), true);
  assert.equal(await teamAppearsInAnyMatch(db, PROJECT_ID, soloId(9)), false);
});
