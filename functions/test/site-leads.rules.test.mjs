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
  addDoc,
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  limit,
  orderBy,
  query,
  serverTimestamp,
  setDoc,
  Timestamp,
  updateDoc,
  where,
} from 'firebase/firestore';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const rules = fs.readFileSync(
  path.join(__dirname, '../../firestore.rules'),
  'utf8',
);

const PROJECT_ID = 'nexago-site-leads-test';

const testEnv = await initializeTestEnvironment({
  projectId: PROJECT_ID,
  firestore: { rules },
});

const adminCtx = () => testEnv.authenticatedContext('admin-uid', { roles: ['admin'] });
const superAdminCtx = () => testEnv.authenticatedContext('super-uid', { superAdmin: true });
const athleteCtx = () => testEnv.authenticatedContext('athlete-uid', { roles: ['athlete'] });
const organizerCtx = () => testEnv.authenticatedContext('org-uid', { roles: ['organizer'] });

/** O mesmo formato que o site grava em `submitLead` / `submitContactLead`. */
function siteLead(overrides = {}) {
  return {
    name: 'Fulano de Teste',
    email: 'fulano@exemplo.com',
    phone: '(62) 99999-0000',
    org: 'Arena Teste',
    message: 'Quero saber mais.',
    persona: 'arena',
    source: 'site',
    createdAt: serverTimestamp(),
    ...overrides,
  };
}

before(async () => {
  await testEnv.clearFirestore();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), 'leads', 'lead-1'), {
      ...siteLead(),
      createdAt: Timestamp.fromMillis(Date.UTC(2026, 11, 1)),
    });
  });
});

after(async () => {
  await testEnv.cleanup();
});

test('visitante sem login continua criando o contato do site', async () => {
  const db = testEnv.unauthenticatedContext().firestore();
  await assertSucceeds(addDoc(collection(db, 'leads'), siteLead()));
  await assertSucceeds(
    addDoc(collection(db, 'leads'), siteLead({ persona: 'geral', org: '', phone: '' })),
  );
});

test('a criação continua validada: campo extra ou persona desconhecida falham', async () => {
  const db = testEnv.unauthenticatedContext().firestore();
  await assertFails(addDoc(collection(db, 'leads'), siteLead({ extra: true })));
  await assertFails(addDoc(collection(db, 'leads'), siteLead({ persona: 'atleta' })));
});

test('visitante, atleta e organizador não leem os contatos', async () => {
  for (const ctx of [testEnv.unauthenticatedContext(), athleteCtx(), organizerCtx()]) {
    const db = ctx.firestore();
    await assertFails(getDoc(doc(db, 'leads', 'lead-1')));
    await assertFails(getDocs(query(collection(db, 'leads'), limit(10))));
  }
});

test('admin do backoffice lista os contatos, com e sem filtro de persona', async () => {
  const db = adminCtx().firestore();
  await assertSucceeds(getDoc(doc(db, 'leads', 'lead-1')));
  await assertSucceeds(
    getDocs(query(collection(db, 'leads'), orderBy('createdAt', 'desc'), limit(26))),
  );
  await assertSucceeds(
    getDocs(
      query(
        collection(db, 'leads'),
        where('persona', '==', 'arena'),
        orderBy('createdAt', 'desc'),
        limit(26),
      ),
    ),
  );
});

test('superAdmin também lê', async () => {
  const db = superAdminCtx().firestore();
  await assertSucceeds(getDocs(query(collection(db, 'leads'), limit(10))));
});

test('nem o admin edita ou apaga um contato pelo cliente', async () => {
  const db = adminCtx().firestore();
  await assertFails(updateDoc(doc(db, 'leads', 'lead-1'), { message: 'editado' }));
  await assertFails(deleteDoc(doc(db, 'leads', 'lead-1')));
});
