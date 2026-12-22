import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { after, before, test } from 'node:test';
import { assertFails, assertSucceeds, initializeTestEnvironment } from '@firebase/rules-unit-testing';
import { deleteDoc, doc, getDoc, setDoc, updateDoc } from 'firebase/firestore';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const testEnv = await initializeTestEnvironment({
  projectId: 'nexago-ladder-rules-test',
  firestore: { rules: fs.readFileSync(path.join(__dirname, '../../firestore.rules'), 'utf8') },
});
const manager = () => testEnv.authenticatedContext('org1', { roles: ['organizer'] }).firestore();
const member = () => testEnv.authenticatedContext('a1', { roles: ['athlete'] }).firestore();
const admin = () => testEnv.authenticatedContext('admin1', { admin: true, roles: ['admin'] }).firestore();
const anon = () => testEnv.unauthenticatedContext().firestore();

before(async () => {
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'ladders', 'l1'), { managerId: 'org1', status: 'running', currentRound: 1 });
    await setDoc(doc(db, 'ladders', 'l1', 'ladderEntries', 'a1'), { position: 1, status: 'active' });
    await setDoc(doc(db, 'ladders', 'l1', 'ladderRounds', '1'), { status: 'open' });
    await setDoc(doc(db, 'ladders', 'l1', 'ladderGroups', '1_m_1'), { athleteIds: ['a1'], resultStatus: 'none' });
    const league = { managerId: 'org1', name: 'Liga', sport: 'padel', listingStatus: 'open', status: 'open' };
    await setDoc(doc(db, 'leagues', 'l1'), { ...league, format: 'ladder', ladderId: 'l1' });
    await setDoc(doc(db, 'leagues', 'comum'), league);
    await setDoc(doc(db, 'ladderInvites', 'tok'), { ladderId: 'l1', entryId: 'inv_x' });
  });
});
after(() => testEnv.cleanup());

test('Ranking Escada: lista, rodadas e grupos têm leitura pública', async () => {
  for (const db of [anon(), member()]) {
    await assertSucceeds(getDoc(doc(db, 'ladders', 'l1')));
    await assertSucceeds(getDoc(doc(db, 'ladders', 'l1', 'ladderEntries', 'a1')));
    await assertSucceeds(getDoc(doc(db, 'ladders', 'l1', 'ladderRounds', '1')));
    await assertSucceeds(getDoc(doc(db, 'ladders', 'l1', 'ladderGroups', '1_m_1')));
  }
});

test('Ranking Escada: ninguém escreve pelo cliente, nem o gestor, o atleta do grupo ou o admin', async () => {
  for (const db of [manager(), member(), admin()]) {
    await assertFails(updateDoc(doc(db, 'ladders', 'l1'), { status: 'closed' }));
    await assertFails(setDoc(doc(db, 'ladders', 'l2'), { managerId: 'org1' }));
    await assertFails(updateDoc(doc(db, 'ladders', 'l1', 'ladderEntries', 'a1'), { position: 99 }));
    await assertFails(updateDoc(doc(db, 'ladders', 'l1', 'ladderGroups', '1_m_1'), { resultStatus: 'confirmed' }));
    await assertFails(setDoc(doc(db, 'ladders', 'l1', 'ladderRounds', '2'), { status: 'open' }));
  }
});

test('Ranking Escada: token de convite é só do servidor', async () => {
  for (const db of [anon(), member(), manager(), admin()]) {
    await assertFails(getDoc(doc(db, 'ladderInvites', 'tok')));
    await assertFails(setDoc(doc(db, 'ladderInvites', 'tok2'), { ladderId: 'l1' }));
  }
});

test('Liga em escada: leitura pública, e o gestor não edita, encerra, apaga nem forja o espelho', async () => {
  await assertSucceeds(getDoc(doc(anon(), 'leagues', 'l1')));
  const db = manager();
  await assertFails(updateDoc(doc(db, 'leagues', 'l1'), { listingStatus: 'closed', status: 'closed' }));
  await assertFails(updateDoc(doc(db, 'leagues', 'l1'), { name: 'Outro nome' }));
  await assertFails(deleteDoc(doc(db, 'leagues', 'l1')));
  await assertFails(updateDoc(doc(db, 'leagues', 'comum'), { format: 'ladder', ladderId: 'l1' }));
  await assertFails(setDoc(doc(db, 'leagues', 'forjada'), {
    managerId: 'org1', name: 'Forjada', sport: 'padel', listingStatus: 'open', status: 'open', format: 'ladder',
  }));
});

test('Liga comum continua editável e removível pelo gestor', async () => {
  const db = manager();
  await assertSucceeds(updateDoc(doc(db, 'leagues', 'comum'), { name: 'Novo nome' }));
  await assertSucceeds(deleteDoc(doc(db, 'leagues', 'comum')));
});
