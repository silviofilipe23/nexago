import { collection, doc, getCountFromServer, onSnapshot } from 'firebase/firestore';
import type { Firestore } from 'firebase/firestore';
import { getDownloadURL, ref, uploadBytes } from 'firebase/storage';
import { environment } from '../../../environments/environment';
import { organizerFirestore } from './firestore';
import { resizeImageToJpeg } from './image-resize';
import { parsePrizeDraw, parsePrizeDrawEntry, type PrizeDraw, type PrizeDrawEntry } from './prize-draw.model';
import { organizerStorage } from './storage';

/**
 * Leitura do Sorteio de brindes — `artifacts/{projectId}/public/data/prizeDraws/{tournamentId}`.
 *
 * Só leitura, por listener: o doc do sorteio é público (o telão abre sem login) e as
 * `entries` só quem gerencia o torneio lê. Toda escrita passa pelas callables.
 */

function prizeDrawsRef(db: Firestore) {
  const projectId = environment.firebase.projectId ?? '';
  return collection(db, 'artifacts', projectId, 'public', 'data', 'prizeDraws');
}

/** Ouve o sorteio do torneio. `onMissing` = nenhum brinde cadastrado ainda (doc não existe). */
export function watchPrizeDraw(
  tournamentId: string,
  onDraw: (draw: PrizeDraw) => void,
  onMissing: () => void,
  onError: () => void,
): () => void {
  return onSnapshot(
    doc(prizeDrawsRef(organizerFirestore()), tournamentId),
    (snap) => {
      if (!snap.exists()) return onMissing();
      onDraw(parsePrizeDraw(snap.id, snap.data() as Record<string, unknown>));
    },
    () => onError(),
  );
}

/** Entrada de um atleta (Instagram, declarações, código de retirada) — o console ouve a do ganhador. */
export function watchPrizeDrawEntry(
  tournamentId: string,
  uid: string,
  onEntry: (entry: PrizeDrawEntry | null) => void,
  onError: () => void,
): () => void {
  const entryRef = doc(prizeDrawsRef(organizerFirestore()), tournamentId, 'entries', uid);
  return onSnapshot(
    entryRef,
    (snap) => onEntry(snap.exists() ? parsePrizeDrawEntry(snap.id, snap.data() as Record<string, unknown>) : null),
    () => onError(),
  );
}

/** Quantos atletas entraram em ao menos um brinde. Agregação: não baixa as entradas. */
export async function countPrizeDrawEntries(tournamentId: string): Promise<number> {
  const entriesRef = collection(doc(prizeDrawsRef(organizerFirestore()), tournamentId), 'entries');
  const snap = await getCountFromServer(entriesRef);
  return snap.data().count;
}

/** Largura máxima da foto do brinde — cabe no telão 1080p sem pesar no celular. */
const PRIZE_IMAGE_MAX_WIDTH = 1080;
export const MAX_PRIZE_IMAGE_BYTES = 8 * 1024 * 1024;

export function validatePrizeImageFile(file: File): string | null {
  if (!file.type.startsWith('image/')) return 'Escolha um arquivo de imagem.';
  if (file.size > MAX_PRIZE_IMAGE_BYTES) return 'Imagem muito grande (máximo 8 MB).';
  return null;
}

/**
 * Storage `tournaments/{id}/prizes/{único}.jpg` — mesma regra genérica da capa
 * (`tournaments/{tournamentId}/**`). Nome único por envio: trocar a foto nunca reaproveita
 * a URL antiga em cache (telão e app mostrariam a imagem velha).
 */
export async function uploadPrizeImage(tournamentId: string, file: Blob, now: number = Date.now()): Promise<string> {
  const jpeg = await resizeImageToJpeg(file, PRIZE_IMAGE_MAX_WIDTH);
  const name = `${now.toString(36)}-${Math.random().toString(36).slice(2, 8)}.jpg`;
  const imageRef = ref(organizerStorage(), `tournaments/${tournamentId}/prizes/${name}`);
  await uploadBytes(imageRef, jpeg, { contentType: 'image/jpeg' });
  return getDownloadURL(imageRef);
}
