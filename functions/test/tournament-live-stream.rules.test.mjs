import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { after, before, test } from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import { deleteDoc, doc, getDoc, serverTimestamp, setDoc, updateDoc } from 'firebase/firestore';

/**
 * `tournaments/{id}/broadcast/stream` — a live do YouTube que o app e o portal embutem.
 * Mesmo público de escrita do `control` (gestão + Mídia), leitura pública, e o doc só aceita o
 * id do vídeo: nunca uma URL que viraria iframe arbitrário.
 */

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const rules = fs.readFileSync(path.join(__dirname, '../../firestore.rules'), 'utf8');

const PROJECT_ID = 'nexago-live-stream-test';
const DONO = 'dono-uid';
const GESTOR = 'gestor-uid';
const MIDIA = 'midia-uid';
const MESARIO = 'mesario-uid';
const ESTRANHO = 'estranho-uid';
const TORNEIO = 'copa-live';
const VIDEO = 'dQw4w9WgXcQ';

const testEnv = await initializeTestEnvironment({
  projectId: PROJECT_ID,
  firestore: { rules },
});

before(async () => {
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'tournaments', TORNEIO), { managerId: DONO, name: TORNEIO, listingStatus: 'open' });
    await setDoc(doc(db, 'tournaments', TORNEIO, 'staff', GESTOR), { role: 'manager', status: 'active' });
    await setDoc(doc(db, 'tournaments', TORNEIO, 'staff', MIDIA), { role: 'media', status: 'active' });
    await setDoc(doc(db, 'tournaments', TORNEIO, 'staff', MESARIO), { role: 'scorer', status: 'active' });
  });
});

after(() => testEnv.cleanup());

const as = (uid) => testEnv.authenticatedContext(uid, { roles: ['organizer'] }).firestore();
const anon = () => testEnv.unauthenticatedContext().firestore();
const stream = (db) => doc(db, 'tournaments', TORNEIO, 'broadcast', 'stream');

/** Mesmo formato que o painel grava (painel/data/live-stream-repository.ts). */
function noAr(uid, extra = {}) {
  return {
    provider: 'youtube',
    videoId: VIDEO,
    status: 'live',
    courtId: 'q1',
    startedAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    updatedBy: uid,
    ...extra,
  };
}

test('anônimo lê a live ausente — app e portal abrem antes de alguém ligar', async () => {
  await assertSucceeds(getDoc(stream(anon())));
});

for (const [papel, uid] of [['dono', DONO], ['gestor', GESTOR], ['mídia', MIDIA]]) {
  test(`${papel} põe a live no ar e encerra`, async () => {
    await assertSucceeds(setDoc(stream(as(uid)), noAr(uid)));
    await assertSucceeds(setDoc(stream(as(uid)), noAr(uid, { status: 'ended' })));
  });
}

test('anônimo lê a live existente', async () => {
  await assertSucceeds(getDoc(stream(anon())));
});

test('sem quadra e sem início também valem', async () => {
  await assertSucceeds(setDoc(stream(as(DONO)), noAr(DONO, { courtId: null, startedAt: null })));
  const { courtId, startedAt, ...minimo } = noAr(DONO);
  await assertSucceeds(setDoc(stream(as(DONO)), minimo));
});

test('mesário NÃO põe a live no ar', async () => {
  await assertFails(setDoc(stream(as(MESARIO)), noAr(MESARIO)));
});

test('organizador sem vínculo com o torneio NÃO grava', async () => {
  await assertFails(setDoc(stream(as(ESTRANHO)), noAr(ESTRANHO)));
});

test('anônimo NÃO grava', async () => {
  await assertFails(setDoc(stream(anon()), noAr(ESTRANHO)));
});

test('URL no lugar do id é recusada — nada de iframe arbitrário', async () => {
  await assertFails(setDoc(stream(as(DONO)), noAr(DONO, { videoId: `https://youtu.be/${VIDEO}` })));
  await assertFails(setDoc(stream(as(DONO)), noAr(DONO, { videoId: 'curto' })));
  await assertFails(setDoc(stream(as(DONO)), noAr(DONO, { videoId: 'aBcDeFgHiJ0"><x' })));
});

test('outro provedor é recusado', async () => {
  await assertFails(setDoc(stream(as(DONO)), noAr(DONO, { provider: 'twitch' })));
});

test('status desconhecido é recusado', async () => {
  await assertFails(setDoc(stream(as(DONO)), noAr(DONO, { status: 'paused' })));
});

test('campo fora do allowlist é recusado', async () => {
  await assertFails(setDoc(stream(as(DONO)), noAr(DONO, { url: `https://youtu.be/${VIDEO}` })));
});

test('campo obrigatório ausente é recusado', async () => {
  const { status, ...semStatus } = noAr(DONO);
  await assertFails(setDoc(stream(as(DONO)), semStatus));
  const { videoId, ...semVideo } = noAr(DONO);
  await assertFails(setDoc(stream(as(DONO)), semVideo));
});

test('quadra e início com tipo errado são recusados', async () => {
  await assertFails(setDoc(stream(as(DONO)), noAr(DONO, { courtId: 3 })));
  await assertFails(setDoc(stream(as(DONO)), noAr(DONO, { startedAt: 'agora' })));
});

test('updatedBy de outra pessoa é recusado', async () => {
  await assertFails(setDoc(stream(as(DONO)), noAr(GESTOR)));
});

test('update parcial que deixa o doc válido passa', async () => {
  await assertSucceeds(setDoc(stream(as(DONO)), noAr(DONO)));
  await assertSucceeds(updateDoc(stream(as(DONO)), { status: 'ended', updatedAt: serverTimestamp(), updatedBy: DONO }));
});

test('ninguém apaga a live', async () => {
  await assertFails(deleteDoc(stream(as(DONO))));
});

test('campo da live no controle continua recusado', async () => {
  await assertFails(
    setDoc(
      doc(as(DONO), 'tournaments', TORNEIO, 'broadcast', 'control'),
      { videoId: VIDEO, updatedAt: serverTimestamp(), updatedBy: DONO },
      { merge: true },
    ),
  );
});
