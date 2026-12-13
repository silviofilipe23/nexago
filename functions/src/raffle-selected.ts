import {HttpsError} from "firebase-functions/v2/https";
import {Timestamp, type DocumentReference, type Firestore, type WriteBatch} from "firebase-admin/firestore";
import {userDocs} from "./backoffice-athlete-base";
import {resolveProfilePhotoUrl} from "./profile-completion-shared";
import {publicNameOf, type RaffleDoc, type RaffleEntry} from "./raffle-model";
import {athleteDisplayName} from "./tournament-spot-pass-grant";

/**
 * Sorteio `selected`: a equipe escolhe os atletas no backoffice e cada escolhido vira uma
 * entrada (`entries/{uid}`), como se tivesse se inscrito — com número da sorte e 1 chance.
 * Assim o console, o sorteio (`signupCandidates`), a elegibilidade e as telas do atleta
 * reaproveitam o caminho da inscrição sem mudar nada.
 *
 * A escolha chega inteira a cada `upsertRaffle`; aqui sai a diferença para o que já está
 * gravado. Puro em cima; I/O (`planSelection`/`applySelection`) embaixo.
 */

/** Gravações por lote (o Firestore aceita 500; folga para o doc do sorteio). */
const WRITES_PER_BATCH = 400;

export interface SelectionDiff {
  add: string[];
  remove: string[];
}

/** O que entra e o que sai para a lista gravada virar `wanted`. Mantém a ordem de cada lista. */
export function selectionDiff(current: readonly string[], wanted: readonly string[]): SelectionDiff {
  const have = new Set(current);
  const want = new Set(wanted);
  return {
    add: [...want].filter((uid) => !have.has(uid)),
    remove: [...have].filter((uid) => !want.has(uid)),
  };
}

/** Primeiro número livre: depois do contador do doc e de qualquer número já usado. */
export function firstFreeLuckyNumber(nextLuckyNumber: number, usedNumbers: readonly number[]): number {
  const highest = usedNumbers.reduce((max, n) => Math.max(max, n), 0);
  return Math.max(nextLuckyNumber, highest + 1, 1);
}

/** Novos escolhidos em ordem alfabética do nome: os números da sorte saem nessa ordem. */
export function orderByName(uids: readonly string[], users: ReadonlyMap<string, Record<string, unknown>>): string[] {
  const nameOf = (uid: string) => athleteDisplayName(users.get(uid) ?? null);
  return [...uids].sort((a, b) => nameOf(a).localeCompare(nameOf(b), "pt-BR") || (a < b ? -1 : a > b ? 1 : 0));
}

/** Entrada de um atleta escolhido pela equipe: 1 chance, sem indicação nem declarações. */
export function selectedEntry(params: {
  uid: string;
  user: Record<string, unknown> | null;
  luckyNumber: number;
  refCode: string;
  addedBy: string;
  now: Timestamp;
}): RaffleEntry {
  const user = params.user ?? {};
  const displayName = athleteDisplayName(user);
  const instagram = user["instagramHandle"];
  return {
    uid: params.uid,
    displayName,
    publicName: publicNameOf(displayName),
    photoUrl: resolveProfilePhotoUrl(user) || null,
    luckyNumber: params.luckyNumber,
    tickets: 1,
    refCode: params.refCode,
    referredBy: null,
    referralCount: 0,
    instagramHandle: typeof instagram === "string" && instagram.trim() ? instagram.trim() : null,
    declarations: {},
    addedBy: params.addedBy,
    createdAt: params.now,
    updatedAt: params.now,
  };
}

// ─────────────────────────────────────────────────────────────────────────────
// I/O
// ─────────────────────────────────────────────────────────────────────────────

export interface SelectionPlan {
  diff: SelectionDiff;
  /** Quantas entradas existem hoje. */
  currentCount: number;
  usedNumbers: number[];
  /** Perfis (`users/{uid}`) só dos que entram. */
  users: Map<string, Record<string, unknown>>;
}

/**
 * Lê as entradas gravadas e os perfis dos que entram. Não grava nada: recusa a lista se algum
 * escolhido não tem cadastro, antes de mexer no sorteio.
 */
export async function planSelection(raffleRef: DocumentReference, wanted: readonly string[]): Promise<SelectionPlan> {
  const snap = await raffleRef.collection("entries").select("luckyNumber").get();
  const current = snap.docs.map((d) => d.id);
  const diff = selectionDiff(current, wanted);
  const users = await userDocs(diff.add) as Map<string, Record<string, unknown>>;
  const missing = diff.add.filter((uid) => !users.has(uid));
  if (missing.length > 0) {
    throw new HttpsError(
      "invalid-argument",
      missing.length === 1 ?
        "Um dos atletas escolhidos não tem cadastro. Recarregue a lista e tente de novo." :
        `${missing.length} atletas escolhidos não têm cadastro. Recarregue a lista e tente de novo.`,
    );
  }
  const usedNumbers = snap.docs
    .map((d) => d.get("luckyNumber"))
    .filter((n): n is number => typeof n === "number" && Number.isFinite(n));
  return {diff, currentCount: current.length, usedNumbers, users};
}

/**
 * Grava a escolha: apaga quem saiu, cria quem entrou (números a partir do primeiro livre) e
 * acerta os contadores do sorteio. Em lotes: a escolha pode passar do limite de uma transação.
 */
export async function applySelection(params: {
  db: Firestore;
  raffleRef: DocumentReference;
  plan: SelectionPlan;
  addedBy: string;
  newRefCode: () => string;
}): Promise<void> {
  const {db, raffleRef, plan} = params;
  if (plan.diff.add.length === 0 && plan.diff.remove.length === 0) return;
  const snap = await raffleRef.get();
  const doc = snap.data() as RaffleDoc | undefined;
  if (!doc || (doc.status !== "draft" && doc.status !== "open")) {
    throw new HttpsError("failed-precondition", "A lista de atletas só muda enquanto o sorteio é rascunho ou está aberto.");
  }

  const now = Timestamp.now();
  const start = firstFreeLuckyNumber(doc.nextLuckyNumber ?? 1, plan.usedNumbers);
  const ordered = orderByName(plan.diff.add, plan.users);
  const writes: Array<(batch: WriteBatch) => void> = [
    ...plan.diff.remove.map((uid) => (batch: WriteBatch) => {
      batch.delete(raffleRef.collection("entries").doc(uid));
    }),
    ...ordered.map((uid, i) => (batch: WriteBatch) => {
      batch.set(raffleRef.collection("entries").doc(uid), selectedEntry({
        uid,
        user: plan.users.get(uid) ?? null,
        luckyNumber: start + i,
        refCode: params.newRefCode(),
        addedBy: params.addedBy,
        now,
      }));
    }),
  ];
  for (let i = 0; i < writes.length; i += WRITES_PER_BATCH) {
    const batch = db.batch();
    writes.slice(i, i + WRITES_PER_BATCH).forEach((write) => write(batch));
    await batch.commit();
  }

  const count = plan.currentCount - plan.diff.remove.length + plan.diff.add.length;
  await raffleRef.update({
    entrantCount: count,
    ticketCount: count,
    nextLuckyNumber: start + ordered.length,
    updatedAt: now,
  });
}
