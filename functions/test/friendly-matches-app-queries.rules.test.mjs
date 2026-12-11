import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { after, before, test } from 'node:test';
import { assertFails, assertSucceeds, initializeTestEnvironment } from '@firebase/rules-unit-testing';
import { collection, doc, getDoc, getDocs, orderBy, query, setDoc, Timestamp, where } from 'firebase/firestore';

/**
 * Bora Jogar — cada consulta que o app Flutter faz em `friendlyMatches`
 * (nexago_app/lib/features/friendly_match/data/friendly_match_repository.dart)
 * tem de passar nas rules. A rule só libera leitura a quem é organizador,
 * participante ou convidado pendente; uma consulta que filtra por outro campo
 * (como o `toUid`/`fromUid` do schema 1:1 antigo) toma permission-denied
 * inteira, mesmo que os docs fossem legíveis um a um.
 */

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const rules = fs.readFileSync(path.join(__dirname, '../../firestore.rules'), 'utf8');

const ORGANIZADORA = 'ana';
const ACEITOU = 'bia';
const CONVIDADO = 'cris';
const RECUSOU = 'duda';
const ESTRANHO = 'edu';

const testEnv = await initializeTestEnvironment({
  projectId: 'nexago-friendly-matches-app-queries',
  firestore: { rules },
});

after(() => testEnv.cleanup());

const at = (days) => Timestamp.fromMillis(Date.UTC(2026, 11, 20 + days, 18));

/** Doc como `sendFriendlyMatchInviteCore` grava depois de uma aceita e uma recusa. */
function fillingMatch() {
  return {
    organizerUid: ORGANIZADORA,
    organizerName: 'Ana',
    slotsTotal: 3,
    slots: [
      { uid: ACEITOU, name: 'Bia', status: 'accepted', expiresAt: at(0) },
      { uid: CONVIDADO, name: 'Cris', status: 'invited', expiresAt: at(0) },
      { uid: RECUSOU, name: 'Duda', status: 'declined', expiresAt: at(0) },
    ],
    participantUids: [ORGANIZADORA, ACEITOU],
    pendingSlotUids: [CONVIDADO],
    sport: 'VOLEI_PRAIA',
    objective: 'friendly',
    status: 'filling',
    scheduledAt: at(1),
    location: { freeText: 'Praia' },
    createdAt: at(-1),
  };
}

function confirmedMatch() {
  return {
    ...fillingMatch(),
    slotsTotal: 1,
    slots: [{ uid: ACEITOU, name: 'Bia', status: 'accepted', expiresAt: at(0) }],
    participantUids: [ORGANIZADORA, ACEITOU],
    pendingSlotUids: [],
    status: 'confirmed',
    scheduledAt: at(2),
  };
}

function reviewedMatch() {
  return { ...confirmedMatch(), status: 'reviewed', scheduledAt: at(-3) };
}

before(async () => {
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'friendlyMatches/montando'), fillingMatch());
    await setDoc(doc(db, 'friendlyMatches/confirmado'), confirmedMatch());
    await setDoc(doc(db, 'friendlyMatches/concluido'), reviewedMatch());
    await setDoc(doc(db, 'appConfig/friendlyMatch'), { enabled: true });
  });
});

const dbOf = (uid) => testEnv.authenticatedContext(uid).firestore();
const matches = (db) => collection(db, 'friendlyMatches');

// --- As consultas do app, uma a uma (mesmos filtros do repositório) ---------

/** `invitedMatches`: convites com vaga pendente minha. */
const invitedQuery = (db, uid) =>
  query(matches(db), where('pendingSlotUids', 'array-contains', uid));

/** `fillingMatches`: jogos montando que organizo ou em que já aceitei. */
const fillingQuery = (db, uid) =>
  query(
    matches(db),
    where('participantUids', 'array-contains', uid),
    where('status', '==', 'filling'),
    orderBy('scheduledAt'),
  );

/** `activeMatches`: confirmados e aguardando avaliação. */
const activeQuery = (db, uid) =>
  query(
    matches(db),
    where('participantUids', 'array-contains', uid),
    where('status', 'in', ['confirmed', 'completed']),
    orderBy('scheduledAt'),
  );

/** `historyMatches`: estados terminais. */
const historyQuery = (db, uid) =>
  query(
    matches(db),
    where('participantUids', 'array-contains', uid),
    where('status', 'in', ['reviewed', 'no_show', 'cancelled', 'unfilled']),
    orderBy('scheduledAt'),
  );

const ids = (snap) => snap.docs.map((d) => d.id).sort();

test('invitedMatches: convidado pendente lista o convite', async () => {
  const snap = await assertSucceeds(getDocs(invitedQuery(dbOf(CONVIDADO), CONVIDADO)));
  if (ids(snap).join() !== 'montando') throw new Error(`recebeu ${ids(snap)}`);
});

test('invitedMatches: sem convite pendente a consulta passa vazia', async () => {
  const snap = await assertSucceeds(getDocs(invitedQuery(dbOf(ESTRANHO), ESTRANHO)));
  if (snap.size !== 0) throw new Error(`estranho recebeu ${ids(snap)}`);
});

test('fillingMatches: organizadora e quem aceitou listam o jogo montando', async () => {
  for (const uid of [ORGANIZADORA, ACEITOU]) {
    const snap = await assertSucceeds(getDocs(fillingQuery(dbOf(uid), uid)));
    if (ids(snap).join() !== 'montando') throw new Error(`${uid} recebeu ${ids(snap)}`);
  }
});

test('activeMatches: participantes listam o jogo confirmado', async () => {
  for (const uid of [ORGANIZADORA, ACEITOU]) {
    const snap = await assertSucceeds(getDocs(activeQuery(dbOf(uid), uid)));
    if (ids(snap).join() !== 'confirmado') throw new Error(`${uid} recebeu ${ids(snap)}`);
  }
});

test('historyMatches: participantes listam o jogo concluído', async () => {
  for (const uid of [ORGANIZADORA, ACEITOU]) {
    const snap = await assertSucceeds(getDocs(historyQuery(dbOf(uid), uid)));
    if (ids(snap).join() !== 'concluido') throw new Error(`${uid} recebeu ${ids(snap)}`);
  }
});

test('consultas por participante passam vazias para quem não joga', async () => {
  const db = dbOf(ESTRANHO);
  for (const q of [fillingQuery, activeQuery, historyQuery]) {
    await assertSucceeds(getDocs(q(db, ESTRANHO)));
  }
});

test('watchMatch: organizadora, participante e convidado leem o jogo', async () => {
  for (const uid of [ORGANIZADORA, ACEITOU, CONVIDADO]) {
    await assertSucceeds(getDoc(doc(dbOf(uid), 'friendlyMatches/montando')));
  }
});

test('watchMatch: quem recusou ou é estranho não lê o jogo', async () => {
  for (const uid of [RECUSOU, ESTRANHO]) {
    await assertFails(getDoc(doc(dbOf(uid), 'friendlyMatches/montando')));
  }
});

test('watchConfig: logado lê appConfig/friendlyMatch', async () => {
  await assertSucceeds(getDoc(doc(dbOf(ESTRANHO), 'appConfig/friendlyMatch')));
});

test('uid de outra pessoa na consulta é negado', async () => {
  await assertFails(getDocs(invitedQuery(dbOf(ESTRANHO), CONVIDADO)));
  await assertFails(getDocs(fillingQuery(dbOf(ESTRANHO), ORGANIZADORA)));
});

test('consultas do schema 1:1 antigo (toUid/fromUid) são negadas', async () => {
  const db = dbOf(CONVIDADO);
  await assertFails(getDocs(query(matches(db), where('toUid', '==', CONVIDADO), where('status', '==', 'sent'))));
  await assertFails(getDocs(query(matches(db), where('fromUid', '==', CONVIDADO), where('status', '==', 'countered'))));
});

test('app não escreve em friendlyMatches', async () => {
  await assertFails(setDoc(doc(dbOf(ORGANIZADORA), 'friendlyMatches/montando'), fillingMatch()));
});
