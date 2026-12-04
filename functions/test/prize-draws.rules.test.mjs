import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { after, before, test } from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import { collection, deleteDoc, doc, getDoc, getDocs, setDoc, updateDoc } from 'firebase/firestore';

/**
 * Sorteio de brindes: o doc do sorteio é público (telão sem login) e ninguém
 * escreve pelo cliente; a entrada do atleta (com @ do Instagram e código de
 * retirada) só o próprio atleta e quem gerencia o torneio leem.
 */

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const rules = fs.readFileSync(path.join(__dirname, '../../firestore.rules'), 'utf8');

const PROJECT_ID = 'nexago-prize-draws-rules-test';
const APP_ID = 'volley-track-2dd3b';
const ORGANIZER = 'organizer-uid';
const STAFF = 'staff-uid';
const ATHLETE = 'athlete-uid';
const OTHER = 'other-uid';
const DRAW_PATH = `artifacts/${APP_ID}/public/data/prizeDraws/tour1`;
const ENTRY_PATH = `${DRAW_PATH}/entries/${ATHLETE}`;

const testEnv = await initializeTestEnvironment({
  projectId: PROJECT_ID,
  firestore: { rules },
});

before(async () => {
  await testEnv.clearFirestore();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'tournaments/tour1'), { name: 'Copa', managerId: ORGANIZER });
    await setDoc(doc(db, `tournaments/tour1/staff/${STAFF}`), { status: 'active', role: 'manager' });
    await setDoc(doc(db, DRAW_PATH), { tournamentId: 'tour1', status: 'live', prizes: [], log: [] });
    await setDoc(doc(db, ENTRY_PATH), {
      uid: ATHLETE,
      luckyNumber: 1,
      instagramHandle: '@ana',
      prizeIds: ['p1'],
      wins: [{ prizeId: 'p1', awardIndex: 0, pickupCode: 'BR-7K2M' }],
    });
  });
});

after(async () => {
  await testEnv.cleanup();
});

test('anônimo lê o sorteio — telão sem login', async () => {
  const db = testEnv.unauthenticatedContext().firestore();
  await assertSucceeds(getDoc(doc(db, DRAW_PATH)));
});

test('ninguém escreve no sorteio pelo cliente, nem o organizador', async () => {
  const anon = testEnv.unauthenticatedContext().firestore();
  const org = testEnv.authenticatedContext(ORGANIZER).firestore();
  await assertFails(setDoc(doc(anon, `artifacts/${APP_ID}/public/data/prizeDraws/forjado`), { status: 'live' }));
  await assertFails(updateDoc(doc(org, DRAW_PATH), { status: 'closed' }));
  await assertFails(deleteDoc(doc(org, DRAW_PATH)));
});

test('o próprio atleta lê a sua entrada', async () => {
  const db = testEnv.authenticatedContext(ATHLETE).firestore();
  await assertSucceeds(getDoc(doc(db, ENTRY_PATH)));
});

test('organizador e staff manager leem e listam as entradas', async () => {
  for (const uid of [ORGANIZER, STAFF]) {
    const db = testEnv.authenticatedContext(uid).firestore();
    await assertSucceeds(getDoc(doc(db, ENTRY_PATH)));
    await assertSucceeds(getDocs(collection(db, `${DRAW_PATH}/entries`)));
  }
});

test('admin lê a entrada', async () => {
  const db = testEnv.authenticatedContext('admin-uid', { roles: ['admin'] }).firestore();
  await assertSucceeds(getDoc(doc(db, ENTRY_PATH)));
});

test('outro atleta e anônimo NÃO leem a entrada (código de retirada)', async () => {
  const other = testEnv.authenticatedContext(OTHER).firestore();
  const anon = testEnv.unauthenticatedContext().firestore();
  await assertFails(getDoc(doc(other, ENTRY_PATH)));
  await assertFails(getDoc(doc(anon, ENTRY_PATH)));
  await assertFails(getDocs(collection(other, `${DRAW_PATH}/entries`)));
});

test('ninguém escreve na entrada pelo cliente, nem o dono', async () => {
  const me = testEnv.authenticatedContext(ATHLETE).firestore();
  const org = testEnv.authenticatedContext(ORGANIZER).firestore();
  await assertFails(updateDoc(doc(me, ENTRY_PATH), { luckyNumber: 99 }));
  await assertFails(setDoc(doc(me, `${DRAW_PATH}/entries/${OTHER}`), { uid: OTHER }));
  await assertFails(updateDoc(doc(org, ENTRY_PATH), { wins: [] }));
  await assertFails(deleteDoc(doc(me, ENTRY_PATH)));
});
