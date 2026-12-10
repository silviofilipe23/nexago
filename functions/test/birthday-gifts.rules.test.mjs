import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { after, before, test } from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  collection,
  doc,
  getDoc,
  getDocs,
  query,
  serverTimestamp,
  setDoc,
  updateDoc,
  where,
} from 'firebase/firestore';

/**
 * Brindes de aniversário: o presente só o dono (e a equipe) lê; o dono só marca
 * uma vez que abriu; o resto é do servidor.
 */

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const rules = fs.readFileSync(path.join(__dirname, '../../firestore.rules'), 'utf8');

const PROJECT_ID = 'nexago-birthday-gifts-rules-test';
const OWNER = 'athlete-uid';
const GRANT = `birthdayGiftGrants/2026_${OWNER}`;

const testEnv = await initializeTestEnvironment({
  projectId: PROJECT_ID,
  firestore: { rules },
});

const owner = () => testEnv.authenticatedContext(OWNER).firestore();
const other = () => testEnv.authenticatedContext('other-uid').firestore();
const admin = () => testEnv.authenticatedContext('admin-uid', { roles: ['admin'] }).firestore();

async function seedGrant(extra = {}) {
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), GRANT), {
      uid: OWNER,
      year: 2026,
      status: 'sent',
      gift: { code: 'NIVERABC234', couponId: 'c1', percent: 15, expiresOn: '2027-01-08' },
      openedAt: null,
      ...extra,
    });
    await setDoc(doc(ctx.firestore(), 'birthdayGiftBirthdays', OWNER), { birthDay: '1995-12-10' });
  });
}

before(async () => {
  await testEnv.clearFirestore();
  await seedGrant();
});

after(async () => {
  await testEnv.cleanup();
});

test('o dono lê o presente e consulta os seus; outro atleta não', async () => {
  await assertSucceeds(getDoc(doc(owner(), GRANT)));
  await assertSucceeds(getDocs(query(collection(owner(), 'birthdayGiftGrants'), where('uid', '==', OWNER))));
  await assertFails(getDoc(doc(other(), GRANT)));
  await assertFails(getDocs(collection(other(), 'birthdayGiftGrants')));
  await assertSucceeds(getDoc(doc(admin(), GRANT)));
});

test('o dono escuta o ano antes do presente existir; o de outro, não', async () => {
  await assertSucceeds(getDoc(doc(owner(), 'birthdayGiftGrants/2027_athlete-uid')));
  await assertFails(getDoc(doc(other(), 'birthdayGiftGrants/2027_athlete-uid')));
  await assertFails(getDoc(doc(owner(), 'birthdayGiftGrants/2027_athlete-uid-2')));
});

test('cliente não cria presente nem mexe no brinde', async () => {
  await assertFails(setDoc(doc(owner(), 'birthdayGiftGrants/2027_athlete-uid'), { uid: OWNER, status: 'sent' }));
  await assertFails(updateDoc(doc(owner(), GRANT), { status: 'sent', 'gift.percent': 50 }));
  await assertFails(updateDoc(doc(other(), GRANT), { openedAt: serverTimestamp() }));
});

test('o dono marca que abriu uma vez só', async () => {
  await seedGrant();
  await assertSucceeds(updateDoc(doc(owner(), GRANT), { openedAt: serverTimestamp() }));
  await assertFails(updateDoc(doc(owner(), GRANT), { openedAt: serverTimestamp() }));
});

test('o índice das datas é só do servidor', async () => {
  await assertFails(getDoc(doc(owner(), 'birthdayGiftBirthdays', OWNER)));
  await assertFails(setDoc(doc(owner(), 'birthdayGiftBirthdays', OWNER), { birthDay: '2000-01-01' }));
});
