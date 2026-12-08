import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { after, before, test } from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import { collection, doc, getDoc, getDocs, query, setDoc, updateDoc, where } from 'firebase/firestore';

/**
 * Sorteio nexaGO: o doc é público fora de rascunho (link sem login), rascunho só a
 * equipe; ninguém escreve pelo cliente; a entrada (Instagram, código de indicação)
 * só o próprio atleta e a equipe leem.
 */

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const rules = fs.readFileSync(path.join(__dirname, '../../firestore.rules'), 'utf8');

const PROJECT_ID = 'nexago-raffles-rules-test';
const APP_ID = 'volley-track-2dd3b';
const BASE = `artifacts/${APP_ID}/public/data/raffles`;
const OPEN = `${BASE}/OpenRaffle1`;
const DRAFT = `${BASE}/DraftRaffle`;
const ATHLETE = 'athlete-uid';
const ENTRY = `${OPEN}/entries/${ATHLETE}`;

const testEnv = await initializeTestEnvironment({
  projectId: PROJECT_ID,
  firestore: { rules },
});

const admin = () => testEnv.authenticatedContext('admin-uid', { roles: ['admin'] }).firestore();
const athlete = () => testEnv.authenticatedContext(ATHLETE).firestore();
const other = () => testEnv.authenticatedContext('other-uid').firestore();

before(async () => {
  await testEnv.clearFirestore();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, OPEN), { id: 'OpenRaffle1', status: 'open', title: 'Kit', prizes: [] });
    await setDoc(doc(db, DRAFT), { id: 'DraftRaffle', status: 'draft', title: 'Rascunho', prizes: [] });
    await setDoc(doc(db, ENTRY), { uid: ATHLETE, luckyNumber: 1, refCode: 'ABC123', instagramHandle: '@ana' });
  });
});

after(async () => {
  await testEnv.cleanup();
});

test('anônimo lê o sorteio aberto — link sem login', async () => {
  const db = testEnv.unauthenticatedContext().firestore();
  await assertSucceeds(getDoc(doc(db, OPEN)));
});

test('rascunho: só a equipe lê', async () => {
  await assertFails(getDoc(doc(testEnv.unauthenticatedContext().firestore(), DRAFT)));
  await assertFails(getDoc(doc(athlete(), DRAFT)));
  await assertSucceeds(getDoc(doc(admin(), DRAFT)));
});

test('lista pública só com filtro de status visível', async () => {
  const db = athlete();
  await assertSucceeds(getDocs(query(collection(db, BASE), where('status', 'in', ['open', 'closed', 'drawn']))));
  await assertFails(getDocs(collection(db, BASE)));
  await assertSucceeds(getDocs(collection(admin(), BASE)));
});

test('ninguém escreve no sorteio pelo cliente, nem a equipe', async () => {
  await assertFails(updateDoc(doc(admin(), OPEN), { status: 'drawn' }));
  await assertFails(setDoc(doc(athlete(), `${BASE}/NovoSorteio`), { status: 'open' }));
});

test('entrada: o próprio atleta e a equipe leem; outro atleta não', async () => {
  await assertSucceeds(getDoc(doc(athlete(), ENTRY)));
  await assertSucceeds(getDoc(doc(admin(), ENTRY)));
  await assertFails(getDoc(doc(other(), ENTRY)));
  await assertFails(getDoc(doc(testEnv.unauthenticatedContext().firestore(), ENTRY)));
});

test('entrada: ninguém escreve pelo cliente', async () => {
  await assertFails(updateDoc(doc(athlete(), ENTRY), { tickets: 99 }));
});
