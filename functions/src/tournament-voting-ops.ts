import type {DocumentReference, Firestore, Timestamp} from "firebase-admin/firestore";
import {FieldValue} from "firebase-admin/firestore";
import {HttpsError} from "firebase-functions/v2/https";
import {categoryRequiredGenderBucket} from "./category-gender-eligibility";
import {isQualifyCategory} from "./qualify-link";
import {findCategory} from "./tournament-registration-guards";
import {awardLabel, type VotingPhase} from "./tournament-voting-logic";
import {loadCategoryCandidates, votingPaths} from "./tournament-voting-data";

/**
 * Operações da votação do destaque compartilhadas pelos callables e pelo ciclo
 * de vida (abrir pela chave publicada). Tudo em `tournamentVoting/**`: nada
 * escreve em `tournaments/{id}`.
 */

export const DEFAULT_AWARD_NAME = "Melhor jogador da competição";

export type VotingErrorReason =
  | "voting_closed" | "not_candidate" | "self_vote" | "teammate_vote"
  | "phone_taken" | "voting_disabled" | "flag_off" | "not_closed";

/** Erro de regra de negócio: o cliente decide a tela por `details.reason`. */
export function votingError(reason: VotingErrorReason, message: string): HttpsError {
  return new HttpsError("failed-precondition", message, {reason});
}

export type CategoryVotingConfig = {
  enabled: boolean;
  prizeText: string;
  customAwardName: string | null;
};

export type VotingConfig = {
  enabled: boolean;
  awardName: string;
  categories: Record<string, CategoryVotingConfig>;
  firstOpenedAt: Timestamp | null;
};

const ACTIVE_PHASES: readonly VotingPhase[] = ["open", "final_stretch"];

export function isActivePhase(phase: unknown): boolean {
  return ACTIVE_PHASES.includes(phase as VotingPhase);
}

function str(v: unknown): string {
  return typeof v === "string" ? v.trim() : "";
}

function parseCategoryConfig(raw: unknown): CategoryVotingConfig {
  const c = (raw ?? {}) as Record<string, unknown>;
  return {
    enabled: c.enabled === true,
    prizeText: str(c.prizeText),
    customAwardName: str(c.customAwardName) || null,
  };
}

export function parseVotingConfig(raw: Record<string, unknown> | undefined): VotingConfig {
  const data = raw ?? {};
  const rawCategories = data.categories && typeof data.categories === "object" ?
    data.categories as Record<string, unknown> : {};
  const firstOpenedAt = data.firstOpenedAt as Timestamp | null | undefined;
  return {
    enabled: data.enabled === true,
    awardName: str(data.awardName) || DEFAULT_AWARD_NAME,
    categories: Object.fromEntries(
      Object.entries(rawCategories).map(([id, value]) => [id, parseCategoryConfig(value)]),
    ),
    firstOpenedAt: firstOpenedAt && typeof firstOpenedAt.toMillis === "function" ? firstOpenedAt : null,
  };
}

/** Categoria que pode ter votação: existe no torneio e não é qualify. */
export function isVotableCategory(tournament: Record<string, unknown>, categoryId: string): boolean {
  return findCategory(tournament, categoryId) !== null && !isQualifyCategory(tournament, categoryId);
}

/** "Chave publicada" = `published`; `completed` nunca abre (ruling T4-a). */
export function isBracketPublished(tournament: Record<string, unknown>, categoryId: string): boolean {
  const ops = tournament.categoryOps as Record<string, Record<string, unknown> | undefined> | undefined;
  return ops?.[categoryId]?.bracketStatus === "published";
}

export function isBracketCompleted(tournament: Record<string, unknown>, categoryId: string): boolean {
  const ops = tournament.categoryOps as Record<string, Record<string, unknown> | undefined> | undefined;
  return ops?.[categoryId]?.bracketStatus === "completed";
}

export function categoryAwardLabel(
  tournament: Record<string, unknown>,
  config: VotingConfig,
  categoryId: string,
): string {
  const bucket = categoryRequiredGenderBucket(findCategory(tournament, categoryId));
  return awardLabel(config.awardName, bucket, config.categories[categoryId]?.customAwardName ?? null);
}

export async function readPhase(db: Firestore, tournamentId: string, categoryId: string): Promise<VotingPhase | null> {
  const snap = await db.doc(votingPaths(tournamentId).standings(categoryId)).get();
  return snap.exists ? (snap.get("phase") as VotingPhase) : null;
}

export type PhaseWrite =
  | {mode: "set" | "update"; data: Record<string, unknown>}
  | {mode: "delete"};

/** Aplica a escrita só se, dentro da transação, a fase ainda for uma de `phases`. */
export async function writeIfPhase(
  db: Firestore,
  ref: DocumentReference,
  phases: readonly VotingPhase[],
  write: PhaseWrite,
): Promise<boolean> {
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists || !phases.includes(snap.get("phase"))) return false;
    if (write.mode === "delete") tx.delete(ref);
    else if (write.mode === "set") tx.set(ref, write.data);
    else tx.update(ref, write.data);
    return true;
  });
}

/** Standings "Em breve" (ruling R1): candidatos já no doc público, sem números. */
export async function writeWaitingStandings(
  db: Firestore,
  projectId: string,
  tournamentId: string,
  categoryId: string,
  label: {awardLabel: string; prizeText: string},
): Promise<void> {
  const candidates = await loadCategoryCandidates(db, projectId, tournamentId, categoryId);
  const ref = db.doc(votingPaths(tournamentId).standings(categoryId));
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (snap.exists && snap.get("phase") !== "waiting") return;
    tx.set(ref, {
      tournamentId,
      categoryId,
      phase: "waiting",
      awardLabel: label.awardLabel,
      prizeText: label.prizeText,
      candidateCount: candidates.length,
      candidates,
      openedAt: null,
      closedAt: null,
      announcedAt: null,
      updatedAt: FieldValue.serverTimestamp(),
    });
  });
}

/** Doc mínimo de `cancelled` (ruling T4-b): some das telas, sem candidatos nem números. */
export function cancelledStandings(
  tournamentId: string,
  categoryId: string,
  label: {awardLabel: string; prizeText: string},
): Record<string, unknown> {
  return {
    tournamentId,
    categoryId,
    phase: "cancelled",
    awardLabel: label.awardLabel,
    prizeText: label.prizeText,
    updatedAt: FieldValue.serverTimestamp(),
  };
}

/**
 * `waiting` (ou sem doc) → `open`, gravando `firstOpenedAt` do torneio se ainda
 * for nulo. Idempotente: devolve `true` só na chamada que abriu.
 */
export async function openCategoryVoting(
  db: Firestore,
  projectId: string,
  tournamentId: string,
  categoryId: string,
): Promise<boolean> {
  const paths = votingPaths(tournamentId);
  const configRef = db.doc(paths.config);
  const [tournamentSnap, configSnap] = await Promise.all([
    db.doc(`tournaments/${tournamentId}`).get(),
    configRef.get(),
  ]);
  if (!tournamentSnap.exists || !configSnap.exists) return false;
  const tournament = tournamentSnap.data() as Record<string, unknown>;
  const config = parseVotingConfig(configSnap.data());
  const categoryConfig = config.categories[categoryId];
  if (!config.enabled || !categoryConfig?.enabled) return false;
  if (!isVotableCategory(tournament, categoryId) || !isBracketPublished(tournament, categoryId)) return false;

  const candidates = await loadCategoryCandidates(db, projectId, tournamentId, categoryId);
  const standingsRef = db.doc(paths.standings(categoryId));
  return db.runTransaction(async (tx) => {
    const [standingsSnap, freshConfig] = await Promise.all([tx.get(standingsRef), tx.get(configRef)]);
    if (standingsSnap.exists && standingsSnap.get("phase") !== "waiting") return false;
    tx.set(standingsRef, {
      tournamentId,
      categoryId,
      phase: "open",
      awardLabel: categoryAwardLabel(tournament, config, categoryId),
      prizeText: categoryConfig.prizeText,
      candidateCount: candidates.length,
      voterCount: 0,
      candidates,
      leaders: [],
      othersCount: 0,
      othersPct: 0,
      openedAt: FieldValue.serverTimestamp(),
      closedAt: null,
      announcedAt: null,
      updatedAt: FieldValue.serverTimestamp(),
    });
    if (!freshConfig.get("firstOpenedAt")) {
      tx.update(configRef, {firstOpenedAt: FieldValue.serverTimestamp()});
    }
    return true;
  });
}
