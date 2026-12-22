import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { after, before, test } from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import { collection, doc, getDoc, getDocs, query, setDoc, deleteDoc, where } from 'firebase/firestore';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const rules = fs.readFileSync(path.join(__dirname, '../../firestore.rules'), 'utf8');

const PROJECT_ID = 'nexago-tournament-voting-test';
const OWNER = 'owner-uid';
const MANAGER = 'manager-uid';
const MEDIA = 'media-uid';
const U1 = 'u1';
const U2 = 'u2';

const testEnv = await initializeTestEnvironment({ projectId: PROJECT_ID, firestore: { rules } });
const as = (uid) => testEnv.authenticatedContext(uid).firestore();
const anon = () => testEnv.unauthenticatedContext().firestore();

before(async () => {
  await testEnv.clearFirestore();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'tournaments', 't1'), { managerId: OWNER, name: 'T1' });
    await setDoc(doc(db, 'tournaments', 't1', 'staff', MANAGER), { role: 'manager', status: 'active' });
    await setDoc(doc(db, 'tournaments', 't1', 'staff', MEDIA), { role: 'media', status: 'active' });
    await setDoc(doc(db, 'tournamentVoting', 't1'), { phase: 'open' });
    await setDoc(doc(db, 'tournamentVoting', 't1', 'votingStandings', 'c1'), { phase: 'open' });
    await setDoc(doc(db, 'tournamentVoting', 't1', 'votingTallies', 'c1'), { total: 3 });
    await setDoc(doc(db, 'tournamentVoting', 't1', 'votingBallots', 'c1_u1'), { voterUid: U1, candidate: 'a' });
    await setDoc(doc(db, 'tournamentVoting', 't1', 'votingPhoneLocks', 'x'), { uid: U1 });
    await setDoc(doc(db, 'votingAwards', 'x'), { uid: U1 });
  });
});

after(async () => {
  await testEnv.cleanup();
});

test('anônimo lê o doc público, o standings e os prêmios', async () => {
  const db = anon();
  await assertSucceeds(getDoc(doc(db, 'tournamentVoting', 't1')));
  await assertSucceeds(getDoc(doc(db, 'tournamentVoting', 't1', 'votingStandings', 'c1')));
  await assertSucceeds(getDoc(doc(db, 'votingAwards', 'x')));
});

test('ninguém escreve em nenhum deles', async () => {
  for (const db of [anon(), as(OWNER), as(MANAGER), as(U1)]) {
    await assertFails(setDoc(doc(db, 'tournamentVoting', 't1'), { phase: 'x' }));
    await assertFails(setDoc(doc(db, 'tournamentVoting', 't1', 'votingStandings', 'c1'), { phase: 'x' }));
    await assertFails(setDoc(doc(db, 'tournamentVoting', 't1', 'votingTallies', 'c1'), { total: 9 }));
    await assertFails(setDoc(doc(db, 'tournamentVoting', 't1', 'votingBallots', 'c1_u1'), { voterUid: U1 }));
    await assertFails(setDoc(doc(db, 'tournamentVoting', 't1', 'votingPhoneLocks', 'y'), { uid: U1 }));
    await assertFails(setDoc(doc(db, 'votingAwards', 'y'), { uid: U1 }));
    await assertFails(deleteDoc(doc(db, 'votingAwards', 'x')));
  }
});

test('apuração: dono e staff manager ativo leem; media e outro usuário não', async () => {
  const ref = (db) => doc(db, 'tournamentVoting', 't1', 'votingTallies', 'c1');
  await assertSucceeds(getDoc(ref(as(OWNER))));
  await assertSucceeds(getDoc(ref(as(MANAGER))));
  await assertFails(getDoc(ref(as(MEDIA))));
  await assertFails(getDoc(ref(as(U2))));
  await assertFails(getDoc(ref(anon())));
});

test('voto: só o próprio votante lê', async () => {
  const ref = (db) => doc(db, 'tournamentVoting', 't1', 'votingBallots', 'c1_u1');
  await assertSucceeds(getDoc(ref(as(U1))));
  await assertFails(getDoc(ref(as(U2))));
  await assertFails(getDoc(ref(anon())));
});

test('voto: o votante lê o próprio doc ainda inexistente; o de outro, nunca', async () => {
  const ballot = (db, id) => doc(db, 'tournamentVoting', 't1', 'votingBallots', id);
  // Próprio, ainda não existe: o listener não pode morrer com permission-denied.
  await assertSucceeds(getDoc(ballot(as(U2), 'c1_u2')));
  // De outra pessoa, inexistente: não revela se ela votou.
  await assertFails(getDoc(ballot(as(U1), 'c1_u2')));
  await assertFails(getDoc(ballot(anon(), 'c1_u2')));
  // De outra pessoa, existente.
  await assertFails(getDoc(ballot(as(U2), 'c1_u1')));
  // Sufixo parecido não basta (`c1_xu1` não é de `u1`).
  await assertFails(getDoc(ballot(as(U1), 'c1_xu1')));
});

test('voto: listagem negada, mesmo filtrando pelo próprio uid', async () => {
  const col = (db) => collection(db, 'tournamentVoting', 't1', 'votingBallots');
  await assertFails(getDocs(query(col(as(U1)), where('voterUid', '==', U1))));
  await assertFails(getDocs(col(as(OWNER))));
});

test('votingPhoneLocks: negado para todos', async () => {
  const ref = (db) => doc(db, 'tournamentVoting', 't1', 'votingPhoneLocks', 'x');
  for (const db of [anon(), as(OWNER), as(MANAGER), as(U1)]) {
    await assertFails(getDoc(ref(db)));
  }
});
