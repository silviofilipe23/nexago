// `createdVia` e `qualifiedFrom` da inscrição são escritos só pelas Cloud Functions. Com
// `createdVia: "qualify"` a inscrição escapa da trava de inscrição cruzada do qualify, e a
// sincronização da promoção apaga como se fosse dela uma inscrição direta: nenhum cliente grava,
// troca ou apaga esses campos.
// Rodar: firebase emulators:exec --only firestore --project nexago-rules-test \
//   "node --test functions/test/inscription-qualify-fields.rules.test.mjs"
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { test, before, after } from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import { deleteField, doc, setDoc, updateDoc } from 'firebase/firestore';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const rules = fs.readFileSync(path.join(__dirname, '../../firestore.rules'), 'utf8');

const PROJECT_ID = 'nexago-rules-test-qualify-fields';
const APP_ID = PROJECT_ID;
const UID = 'player1-uid';
const PARTNER = 'player2-uid';
const ORGANIZER = 'organizer-uid';
const BASE = `artifacts/${APP_ID}/public/data`;
const DIRECT = `${BASE}/inscriptions/reg-1`;
const PROMOTED = `${BASE}/inscriptions/qualify_reg-q`;
const QUALIFIED_FROM = { categoryId: 'q', inscriptionId: 'reg-q', teamId: 'team-1' };

let testEnv;
before(async () => {
  testEnv = await initializeTestEnvironment({ projectId: PROJECT_ID, firestore: { rules } });
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'tournaments/t1'), { managerId: ORGANIZER, name: 'Open' });
    await setDoc(doc(db, `${BASE}/teams/team-1`), { player1Id: UID, player2Id: PARTNER });
    await setDoc(doc(db, `${BASE}/teams/qualify_reg-q`), { player1Id: UID, player2Id: PARTNER });
    await setDoc(doc(db, DIRECT), {
      tournamentId: 't1',
      categoryId: 'main',
      teamId: 'team-1',
      participantUids: [UID, PARTNER],
      isPaid: true,
    });
    await setDoc(doc(db, PROMOTED), {
      tournamentId: 't1',
      categoryId: 'main',
      teamId: 'qualify_reg-q',
      participantUids: [UID, PARTNER],
      isPaid: true,
      paidAmount: 0,
      createdVia: 'qualify',
      qualifiedFrom: QUALIFIED_FROM,
    });
  });
});
after(async () => testEnv.cleanup());

function athleteDb(uid = UID) {
  return testEnv.authenticatedContext(uid).firestore();
}

function organizerDb() {
  return testEnv.authenticatedContext(ORGANIZER, { role: 'organizer', roles: ['organizer'] }).firestore();
}

// Controle positivo: uma regra quebrada reprovaria tudo e as negações passariam por engano.
test('jogador ainda atualiza o próprio uniforme, na direta e na promovida', async () => {
  await assertSucceeds(updateDoc(doc(athleteDb(), DIRECT), { sizeTopPlayer1: 'M' }));
  await assertSucceeds(updateDoc(doc(athleteDb(PARTNER), PROMOTED), { sizeTopPlayer2: 'G' }));
});

test('jogador não marca a inscrição direta como vinda do qualify', async () => {
  await assertFails(updateDoc(doc(athleteDb(), DIRECT), { createdVia: 'qualify' }));
  await assertFails(updateDoc(doc(athleteDb(), DIRECT), { qualifiedFrom: QUALIFIED_FROM }));
});

test('jogador não troca nem apaga createdVia da promovida', async () => {
  await assertFails(updateDoc(doc(athleteDb(), PROMOTED), { createdVia: 'organizer' }));
  await assertFails(updateDoc(doc(athleteDb(), PROMOTED), { createdVia: deleteField() }));
});

test('jogador não troca nem apaga qualifiedFrom da promovida', async () => {
  await assertFails(
    updateDoc(doc(athleteDb(), PROMOTED), { qualifiedFrom: { ...QUALIFIED_FROM, categoryId: 'q2' } }),
  );
  await assertFails(updateDoc(doc(athleteDb(), PROMOTED), { qualifiedFrom: deleteField() }));
});

test('organizador não grava createdVia nem qualifiedFrom pelo cliente', async () => {
  await assertFails(updateDoc(doc(organizerDb(), DIRECT), { createdVia: 'qualify' }));
  await assertFails(updateDoc(doc(organizerDb(), DIRECT), { qualifiedFrom: QUALIFIED_FROM }));
  await assertFails(updateDoc(doc(organizerDb(), PROMOTED), { createdVia: deleteField() }));
});
