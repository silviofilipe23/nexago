/**
 * Segunda fase e final do Rei/Rainha da Praia pelas callables REAIS (`.run()`, contra o emulador do
 * Firestore): vagas preenchidas sem perder a agenda, retratos em `categoryOps`, recusas, final
 * desfeita ao regerar a fase e campeão gravado pelo gatilho de conclusão.
 *
 * Uso: `npm run test:callables`.
 */
import {beforeEach, test} from 'node:test';
import assert from 'node:assert/strict';
import {initializeApp} from 'firebase-admin/app';
import {getAuth} from 'firebase-admin/auth';
import {getFirestore, Timestamp} from 'firebase-admin/firestore';

const PROJECT_ID = process.env.GCLOUD_PROJECT ?? 'nexago-callables-test';
if (!process.env.FIRESTORE_EMULATOR_HOST) {
  throw new Error('FIRESTORE_EMULATOR_HOST ausente — rode via `npm run test:callables`.');
}
initializeApp({projectId: PROJECT_ID});
const db = getFirestore();
// Quem não é dono do torneio é procurado no Auth, que este conjunto não sobe.
getAuth().getUser = async (uid) => ({uid, customClaims: {}});

const {generateCategoryBracket} = await import('../lib/organizer-category-ops.js');
const {kobBuildFinal, kobBuildSecondStage} = await import('../lib/king-of-beach-ops.js');
const {onTournamentMatchCompletedAdvance, submitMatchResult, updateLiveMatchScore} = await import('../lib/organizer-match-ops.js');
const {createDrawSession} = await import('../lib/draw-sessions.js');

const TID = 't1';
const MANAGER = 'uManager';
const KOB = 'rei';
const PAIRS = 'duplas';
const BASE = `artifacts/${PROJECT_ID}/public/data`;
const KOB_CONFIG = {groupCount: 2, groupSize: 4, qualifiers: 4, pointsPerWin: 3};
const ATHLETES = 8;
const AGENDA = {
  scheduledAt: Timestamp.fromDate(new Date('2026-12-20T15:00:00Z')),
  courtId: 'q1',
  courtName: 'Quadra 1',
};
/** Pontos do perdedor conforme o parceiro do cabeça: abre saldos distintos no grupo. */
const LOSER_POINTS = [0, 10, 15, 19];

const soloId = (n) => `solo_${n}`;
const nameOf = (id) => id.replace('solo_', 'Atleta');
const describe = (side) => side.map(nameOf).join(' / ');

function call(callable, data, uid = MANAGER) {
  return callable.run({
    auth: uid ? {uid, token: {}} : undefined,
    data: {tournamentId: TID, categoryId: KOB, ...data},
    rawRequest: {headers: {}},
    acceptsStreaming: false,
  });
}
const buildStage2 = (data, uid) => call(kobBuildSecondStage, data, uid);
const buildFinal = (data, uid) => call(kobBuildFinal, data, uid);

async function clearFirestore() {
  const url = `http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${PROJECT_ID}/databases/(default)/documents`;
  const res = await fetch(url, {method: 'DELETE'});
  if (!res.ok) throw new Error(`Falha ao limpar o emulador: ${res.status}`);
}

async function seedSolo(n, {isPaid = true} = {}) {
  const uid = `u${n}`;
  await db.doc(`public_profiles/${uid}`).set({nickname: `Atleta${n}`});
  await db.doc(`${BASE}/teams/${soloId(n)}`).set({
    tournamentId: TID, categoryId: KOB, teamSize: 1, captainUid: uid,
    memberUids: [uid], player1Id: uid, player2Id: '',
  });
  await db.doc(`${BASE}/inscriptions/insc_${n}`).set({
    tournamentId: TID, categoryId: KOB, teamId: soloId(n), teamSize: 1,
    isPaid, waitlist: false, partnerPending: false, participantUids: [uid],
  });
}

async function seedAndGenerate({config = KOB_CONFIG, athletes = ATHLETES} = {}) {
  await clearFirestore();
  await db.doc(`tournaments/${TID}`).set({
    managerId: MANAGER,
    name: 'Torneio com Rei da Praia',
    status: 'open',
    sport: 'beach_volleyball',
    categories: [
      {
        id: KOB, name: 'Rei da Praia', bracketFormat: 'king_of_beach', teamSize: 1,
        disputeType: 'individual', genderType: 'male', maxTeams: 16, kobConfig: config,
      },
      {id: PAIRS, name: 'Duplas', bracketFormat: 'groups_knockout', maxTeams: 16},
    ],
  });
  for (let n = 1; n <= athletes; n++) await seedSolo(n);
  await call(generateCategoryBracket, {
    format: 'king_of_beach', seeds: Array.from({length: athletes}, (_, i) => soloId(i + 1)),
  });
}

async function matches() {
  const snap = await db.collection(`${BASE}/matches`)
    .where('tournamentId', '==', TID).where('categoryId', '==', KOB).get();
  return snap.docs.map((d) => ({ref: d.ref, id: d.id, ...d.data()}))
    .sort((a, b) => a.matchNumber - b.matchNumber);
}
const stage = async (n) => (await matches()).filter((m) => m.kobStage === n);
const finalMatch = async () => (await matches()).find((m) => m.matchType === 'kob_final');

async function kobOps() {
  return (await db.doc(`tournaments/${TID}`).get()).data().categoryOps[KOB];
}

/** O cabeça de cada grupo ganha tudo; os demais se ordenam pelo saldo, na ordem de `rosters`. */
async function finishStage(n, rosters, {walkover = false} = {}) {
  for (const m of await stage(n)) {
    const roster = rosters[m.kobGroupId];
    const headInA = m.kobSideA.includes(roster[0]);
    const headSide = headInA ? m.kobSideA : m.kobSideB;
    const partner = headSide.find((id) => id !== roster[0]);
    const loserPoints = LOSER_POINTS[roster.indexOf(partner)];
    await m.ref.update({
      status: 'Completed',
      winnerId: headInA ? m.teamAId : m.teamBId,
      ...(walkover ? {} : {sets: [headInA ? {a: 21, b: loserPoints} : {a: loserPoints, b: 21}]}),
    });
  }
}

async function finishStage1(options) {
  const {groupsPreview} = await kobOps();
  await finishStage(1, Object.fromEntries(groupsPreview.map((g) => [g.id, g.teamIds])), options);
}

async function reachFinal() {
  await finishStage1();
  const {qualified} = await buildStage2();
  await finishStage(2, {2: qualified});
  return qualified;
}

async function rejection(promise) {
  try {
    await promise;
  } catch (error) {
    return {code: error?.code, reason: error?.details?.reason, details: error?.details};
  }
  return null;
}

beforeEach(() => seedAndGenerate());

test('segunda fase: preenche as vagas, mantém agenda e quadra e grava o retrato', async () => {
  for (const m of await stage(2)) {
    await m.ref.update({...AGENDA, checkIn: {teamA: {status: 'present'}, teamB: {status: 'present'}}});
  }
  await finishStage1();

  const {qualified} = await buildStage2();

  // Os dois melhores de cada grupo: A = 1, 4, 5, 8 e B = 2, 3, 6, 7.
  assert.deepEqual([...qualified].sort(), [1, 2, 3, 4].map(soloId));
  const games = await stage(2);
  assert.equal(games.length, 3);
  for (const m of games) {
    assert.deepEqual([...m.kobTeamIds].sort(), [...qualified].sort());
    assert.match(m.teamAId, /^kobside_solo_\d_solo_\d$/);
    assert.equal(m.teamADescription, describe(m.kobSideA));
    assert.equal(m.teamBDescription, describe(m.kobSideB));
    assert.ok(!('kobSlots' in m), 'deixou de ser vaga');
    assert.ok(!('checkIn' in m), 'a presença era de um jogo sem atletas');
    assert.equal(m.scheduledAt.toMillis(), AGENDA.scheduledAt.toMillis());
    assert.equal(m.courtId, AGENDA.courtId);
    assert.equal(m.courtName, AGENDA.courtName);
    assert.equal(m.status, 'Scheduled');
  }
  const ops = await kobOps();
  assert.deepEqual(Object.keys(ops.kobStage2).sort(), ['builtAt', 'groups', 'qualified']);
  assert.deepEqual(ops.kobStage2.groups, [{id: '2', teamIds: qualified}]);
  assert.deepEqual(ops.kobStage2.qualified, qualified);
  assert.ok(ops.kobStage2.builtAt instanceof Timestamp);
  assert.deepEqual(ops.bracketConfig, KOB_CONFIG, 'o resto de categoryOps fica como estava');
});

test('final: preenche a partida, aceita parceiro eliminado na fase 1 e grava o retrato', async () => {
  const qualified = await reachFinal();
  await (await finalMatch()).ref.update(AGENDA);
  const partners = [soloId(8), qualified[2]];

  const {finalists} = await buildFinal({partners});

  assert.deepEqual(finalists, qualified.slice(0, 2));
  const final = await finalMatch();
  assert.deepEqual(final.kobSideA, [finalists[0], partners[0]]);
  assert.deepEqual(final.kobSideB, [finalists[1], partners[1]]);
  assert.deepEqual(final.kobFinalists, {A: finalists[0], B: finalists[1]});
  assert.equal(final.teamADescription, describe(final.kobSideA));
  assert.ok(!('kobSlots' in final));
  assert.equal(final.courtId, AGENDA.courtId);
  assert.equal(final.scheduledAt.toMillis(), AGENDA.scheduledAt.toMillis());
  const {builtAt, ...snapshot} = (await kobOps()).kobFinal;
  assert.ok(builtAt instanceof Timestamp);
  assert.deepEqual(snapshot, {finalists, partners, third: qualified[2]});
});

test('concluir a final grava o atleta campeão (id solo), não a chave do lado', async () => {
  const qualified = await reachFinal();
  const {finalists} = await buildFinal({partners: [soloId(8), qualified[2]]});
  const before = await finalMatch();
  await before.ref.update({status: 'Completed', winnerId: before.teamBId, sets: [{a: 15, b: 21}]});
  const after = await before.ref.get();

  await onTournamentMatchCompletedAdvance.run({
    params: {appId: PROJECT_ID, matchId: before.id},
    data: {before: {data: () => before}, after: {data: () => after.data()}},
  });

  const ops = await kobOps();
  assert.equal(ops.championTeamId, finalists[1]);
  assert.equal(ops.bracketStatus, 'completed');
});

test('regerar a segunda fase desfaz a final ainda não jogada', async () => {
  const slot = await finalMatch();
  const qualified = await reachFinal();
  await slot.ref.update(AGENDA);
  await buildFinal({partners: [soloId(8), qualified[2]]});
  for (const m of await stage(2)) {
    await m.ref.update({status: 'Scheduled', winnerId: '', sets: []});
  }

  await buildStage2();

  const {updatedAt: _a, ref: _b, ...reopened} = await finalMatch();
  const {updatedAt: _c, ref: _d, ...original} = slot;
  assert.deepEqual(reopened, {...original, ...AGENDA}, 'volta a ser a vaga da geração, com a agenda');
  const ops = await kobOps();
  assert.ok(!('kobFinal' in ops));
  assert.deepEqual(ops.kobStage2.qualified, qualified);
});

test('com a final em andamento a segunda fase não é regerada, e nada muda', async () => {
  const qualified = await reachFinal();
  await buildFinal({partners: [soloId(8), qualified[2]]});
  for (const m of await stage(2)) {
    await m.ref.update({status: 'Scheduled', winnerId: '', sets: []});
  }
  await (await finalMatch()).ref.update({status: 'In Progress'});
  const before = await kobOps();

  const error = await rejection(buildStage2());

  assert.equal(error?.code, 'failed-precondition');
  assert.equal(error?.reason, 'kob_next_stage_started');
  assert.deepEqual(await kobOps(), before);
  assert.equal((await finalMatch()).kobTeamIds.length, 4);
  assert.equal((await rejection(buildFinal({partners: [soloId(8), qualified[2]]})))?.reason,
    'kob_next_stage_started');
});

/** O que a mesa deixa ao lançar placar direto no doc da vaga. */
const RESIDUE = {
  status: 'Completed', winnerId: '', sets: [{a: 21, b: 10}], resultA: '1', resultB: '0',
  liveScore: {setsA: 1, setsB: 0}, matchStartedAt: AGENDA.scheduledAt, matchEndedAt: AGENDA.scheduledAt,
  currentGame: {a: 0, b: 0}, queueStatus: 'completed',
};
const LIVE_FIELDS = Object.keys(RESIDUE).filter((field) => field !== 'status');

function assertClean(m) {
  assert.equal(m.status, 'Scheduled');
  // A vaga que nunca teve placar mantém o `resultA: ''` da geração.
  for (const field of LIVE_FIELDS) assert.ok(!m[field], `${field} da vaga ficou`);
  assert.equal(m.kobTeamIds.length, 4);
}

test('placar em vaga é recusado e nada muda', async () => {
  const slot = await finalMatch();
  for (const attempt of [
    () => call(submitMatchResult, {matchId: slot.id, sets: [{a: 21, b: 10}], bestOf: 1}),
    () => call(updateLiveMatchScore, {matchId: slot.id, setsA: 0, setsB: 0, currentGamesA: 1, currentGamesB: 0}),
  ]) {
    const error = await rejection(attempt());
    assert.equal(error?.code, 'failed-precondition');
    assert.equal(error?.reason, 'kob_match_vacant');
  }
  const {ref: _a, ...after} = await finalMatch();
  const {ref: _b, ...before} = slot;
  assert.deepEqual(after, before);
});

test('vaga com resíduo da mesa é consertada pela montagem da segunda fase e da final', async () => {
  const [slot] = await stage(2);
  await slot.ref.update({...AGENDA, ...RESIDUE});
  await slot.ref.collection('pointEvents').add({team: 'A'});
  await (await finalMatch()).ref.update({...RESIDUE, status: 'In Progress'});
  await db.doc(`tournaments/${TID}`).update({liveMatchesNow: 1});
  await finishStage1();

  const {qualified} = await buildStage2();

  const games = await stage(2);
  games.forEach(assertClean);
  const fixed = games.find((m) => m.id === slot.id);
  assert.equal(fixed.courtId, AGENDA.courtId);
  assert.equal(fixed.scheduledAt.toMillis(), AGENDA.scheduledAt.toMillis());
  assert.equal((await slot.ref.collection('pointEvents').get()).size, 0);

  await finishStage(2, {2: qualified});
  await buildFinal({partners: [soloId(8), qualified[2]]});
  assertClean(await finalMatch());
  assert.equal((await db.doc(`tournaments/${TID}`).get()).data().liveMatchesNow, 0);
});

test('trocar o elenco da final apaga presença e lembrete; o mesmo elenco mantém', async () => {
  const qualified = await reachFinal();
  await buildFinal({partners: [soloId(8), qualified[2]]});
  const marks = {sentReminder: true, checkIn: {teamA: {status: 'present'}}};
  await (await finalMatch()).ref.update(marks);

  await buildFinal({partners: [soloId(8), qualified[2]]});
  assert.equal((await finalMatch()).sentReminder, true);

  await buildFinal({partners: [soloId(8), qualified[3]]});
  const final = await finalMatch();
  assert.ok(!('sentReminder' in final));
  assert.ok(!('checkIn' in final));
});

test('fase anterior em aberto: kob_stage_incomplete, sem gravar nada', async () => {
  const stage2 = await rejection(buildStage2());
  assert.equal(stage2?.code, 'failed-precondition');
  assert.equal(stage2?.reason, 'kob_stage_incomplete');
  const final = await rejection(buildFinal({partners: [soloId(1), soloId(2)]}));
  assert.equal(final?.reason, 'kob_stage_incomplete');
  assert.ok((await stage(2)).every((m) => m.kobSlots && m.teamAId === ''));
  assert.ok(!('kobStage2' in await kobOps()));
});

test('empate na linha de corte devolve ties e proposed; a ordem confirmada passa', async () => {
  await finishStage1({walkover: true});

  const error = await rejection(buildStage2());
  assert.equal(error?.code, 'failed-precondition');
  assert.equal(error?.reason, 'kob_cut_tie');
  assert.ok(error.details.ties.length > 0);
  assert.equal(error.details.proposed.length, 4);

  // `null` é como o SDK web envia um campo `undefined`.
  assert.equal((await rejection(buildStage2({confirmedOrder: null})))?.reason, 'kob_cut_tie');
  const {proposed} = error.details;
  assert.deepEqual(await buildStage2({confirmedOrder: proposed}), {qualified: proposed});
});

test('parceiro finalista ou sem inscrição paga: kob_invalid_partner', async () => {
  const qualified = await reachFinal();
  await seedSolo(9, {isPaid: false});
  for (const partners of [[qualified[1], soloId(8)], [soloId(8), soloId(8)], [soloId(9), soloId(8)]]) {
    const error = await rejection(buildFinal({partners}));
    assert.equal(error?.code, 'failed-precondition');
    assert.equal(error?.reason, 'kob_invalid_partner');
  }
  assert.ok(!('kobFinal' in await kobOps()));
});

test('grupo único sem segunda fase: vai direto à final', async () => {
  await seedAndGenerate({
    athletes: 4, config: {groupCount: 1, groupSize: 4, qualifiers: 0, pointsPerWin: 3},
  });
  await finishStage1();
  assert.equal((await rejection(buildStage2()))?.reason, 'kob_no_second_stage');
  assert.deepEqual(await buildFinal({partners: [soloId(3), soloId(4)]}), {finalists: [soloId(1), soloId(2)]});
});

/** 4 grupos de 4, 8 em 2 grupos de 4, 4 num grupo só e a final em melhor de 3. */
const VARIABLE_CONFIG = {
  groupCount: 4, groupSize: 4, qualifiers: 8, pointsPerWin: 1,
  firstScoring: {bestOf: 1, setTarget: 15, decidingSetTarget: 15},
  stages: [{groupCount: 2, qualifiers: 4}, {groupCount: 1, qualifiers: 2}],
  finalScoring: {bestOf: 3, setTarget: 21, decidingSetTarget: 15},
};
const rostersOf = (groups) => Object.fromEntries(groups.map((g) => [g.id, g.teamIds]));

test('fases variáveis: da classificatória à final, com regeração em cascata', async () => {
  await seedAndGenerate({athletes: 16, config: VARIABLE_CONFIG});
  assert.deepEqual((await kobOps()).bracketConfig, VARIABLE_CONFIG);
  assert.deepEqual((await finalMatch()).scoringProfile.bestOf, 3);
  assert.equal((await stage(1))[0].scoringProfile.setTarget, 15);
  await finishStage1();

  await buildStage2();
  const second = (await kobOps()).kobStage2;
  assert.deepEqual(second.groups.map((g) => [g.id, g.teamIds.length]), [['A', 4], ['B', 4]]);
  assert.equal((await rejection(buildStage2({stage: 3})))?.reason, 'kob_stage_incomplete');
  await finishStage(2, rostersOf(second.groups));

  const {qualified} = await buildStage2({stage: 3});
  const third = (await kobOps()).kobStage3;
  assert.deepEqual(third.groups, [{id: '3', teamIds: qualified}]);
  await finishStage(3, {3: qualified});
  const {finalists} = await buildFinal({partners: qualified.slice(2)});
  assert.deepEqual(finalists, qualified.slice(0, 2));

  // A terceira fase já foi jogada: a segunda não volta atrás.
  assert.equal((await rejection(buildStage2()))?.reason, 'kob_next_stage_started');

  // Sem jogo iniciado nela, refazer a segunda desfaz a terceira e a final.
  for (const m of await stage(3)) {
    await m.ref.update({status: 'Scheduled', winnerId: '', sets: []});
  }
  for (const m of await stage(2)) {
    await m.ref.update({status: 'Scheduled', winnerId: '', sets: []});
  }
  await buildStage2();
  const ops = await kobOps();
  assert.ok(!('kobStage3' in ops) && !('kobFinal' in ops));
  for (const m of [...await stage(3), await finalMatch()]) {
    assert.deepEqual(m.kobTeamIds, []);
    assert.ok(m.kobSlots);
  }

  // Voltar ao plano simples não herda fases nem placares do anterior.
  await db.doc(`tournaments/${TID}`).update({
    categories: [{
      id: KOB, name: 'Rei da Praia', bracketFormat: 'king_of_beach', teamSize: 1,
      disputeType: 'individual', genderType: 'male', maxTeams: 16,
      kobConfig: {...KOB_CONFIG, groupCount: 4},
    }],
  });
  await call(generateCategoryBracket, {
    format: 'king_of_beach', force: true, seeds: Array.from({length: 16}, (_, i) => soloId(i + 1)),
  });
  const plain = await kobOps();
  assert.deepEqual(plain.bracketConfig, {...KOB_CONFIG, groupCount: 4});
  assert.ok(!('kobStage2' in plain));
});

test('fase que não existe: entrada inválida ou kob_no_second_stage', async () => {
  for (const wrong of [1, 6, 2.5, 'x']) {
    assert.equal((await rejection(buildStage2({stage: wrong})))?.code, 'invalid-argument');
  }
  assert.equal((await rejection(buildStage2({stage: 3})))?.reason, 'kob_no_second_stage');
});

test('sem login, sem gestão, entrada inválida e categoria de outro formato são recusados', async () => {
  const partners = [soloId(7), soloId(8)];
  for (const uid of ['intruso', null]) {
    const code = uid ? 'permission-denied' : 'unauthenticated';
    assert.equal((await rejection(buildStage2({}, uid)))?.code, code);
    assert.equal((await rejection(buildFinal({partners}, uid)))?.code, code);
  }
  await db.doc(`tournaments/${TID}/staff/ajudante`).set({status: 'active', role: 'manager'});
  assert.equal((await rejection(buildStage2({}, 'ajudante')))?.reason, 'kob_stage_incomplete');

  for (const data of [{}, {partners: [soloId(1)]}, {partners: ['', soloId(1)]}, {partners, confirmedOrder: ['x']}]) {
    assert.equal((await rejection(buildFinal(data)))?.code, 'invalid-argument');
  }
  assert.equal((await rejection(buildStage2({confirmedOrder: [1, 2]})))?.code, 'invalid-argument');
  assert.equal((await rejection(buildStage2({categoryId: ''})))?.code, 'invalid-argument');
  assert.equal((await rejection(buildStage2({categoryId: PAIRS})))?.reason, 'kob_format_mismatch');
});

test('chave não gerada: kob_invalid_layout', async () => {
  await db.doc(`tournaments/${TID}`).update({[`categoryOps.${KOB}`]: {}});
  assert.equal((await rejection(buildStage2()))?.reason, 'kob_invalid_layout');
});

test('Sorteio ao Vivo recusa a categoria de Rei já na criação da sessão', async () => {
  for (const format of ['groups_knockout', 'double_elimination', undefined]) {
    const error = await rejection(call(createDrawSession, {format}));
    assert.equal(error?.code, 'failed-precondition');
    assert.equal(error?.reason, 'kob_draw_unsupported');
  }
  assert.equal((await db.collection(`${BASE}/drawSessions`).get()).size, 0);
  // A categoria comum do mesmo torneio passa da trava do formato.
  const pairs = await rejection(call(createDrawSession, {categoryId: PAIRS}));
  assert.equal(pairs?.reason, 'not_enough_teams');
});
