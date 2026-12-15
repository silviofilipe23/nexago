import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { after, before, test } from 'node:test';
import { assertFails, initializeTestEnvironment } from '@firebase/rules-unit-testing';
import { doc, getDoc, setDoc } from 'firebase/firestore';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const testEnv = await initializeTestEnvironment({
  projectId: 'nexago-instagram-dm-test',
  firestore: { rules: fs.readFileSync(path.join(__dirname, '../../firestore.rules'), 'utf8') },
});
const admin = () => testEnv.authenticatedContext('admin1', { admin: true, roles: ['admin'] }).firestore();
const anon = () => testEnv.unauthenticatedContext().firestore();

before(async () => {
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'instagramKeywordTriggers', 'g1'), { active: true, keywords: ['INSCREVER'], message: 'oi' });
    await setDoc(doc(db, 'instagramKeywordTriggers', 'g1', 'recipients', 'u1'), { commentId: 'c1' });
    await setDoc(doc(db, 'instagramCommentReplies', 'c1'), { status: 'sent', fromUsername: 'atleta' });
  });
});
after(() => testEnv.cleanup());

test('Comentário → DM: gatilhos, destinatários e fila são só do servidor', async () => {
  for (const db of [anon(), admin()]) {
    await assertFails(getDoc(doc(db, 'instagramKeywordTriggers', 'g1')));
    await assertFails(getDoc(doc(db, 'instagramKeywordTriggers', 'g1', 'recipients', 'u1')));
    await assertFails(getDoc(doc(db, 'instagramCommentReplies', 'c1')));
    await assertFails(setDoc(doc(db, 'instagramKeywordTriggers', 'g2'), { active: true }));
    await assertFails(setDoc(doc(db, 'instagramCommentReplies', 'c2'), { status: 'pending' }));
  }
});
