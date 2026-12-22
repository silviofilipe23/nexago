import {getAuth} from "firebase-admin/auth";
import {FieldValue, getFirestore, type Firestore} from "firebase-admin/firestore";
import {HttpsError, onCall} from "firebase-functions/v2/https";
import * as logger from "firebase-functions/logger";
import {getFirebaseProjectId} from "./firebase-paths";
import {CLIENT_FACING_REGIONS} from "./function-regions";
import {
  deliverNotificationToUser,
  type DeliverNotificationInput,
  WEB_PUSH_PRIVATE_KEY,
  WEB_PUSH_PUBLIC_KEY,
  WEB_PUSH_SUBJECT,
} from "./notification-delivery";
import {assertCanManageTournament} from "./tournament-acl";
import {loadTournamentVotingFlag} from "./tournament-voting-config";
import {votingPaths} from "./tournament-voting-data";
import {announceCategoryVoting} from "./tournament-voting-announce";
import {
  type CategoryVotingConfig,
  DEFAULT_AWARD_NAME,
  cancelledStandings,
  categoryAwardLabel,
  isBracketCompleted,
  isBracketPublished,
  isVotableCategory,
  openCategoryVoting,
  parseVotingConfig,
  readPhase,
  type VotingConfig,
  votingError,
  writeIfPhase,
  writeWaitingStandings,
} from "./tournament-voting-ops";
import {castVote} from "./tournament-voting-cast";

export {openCategoryVoting} from "./tournament-voting-ops";
export {announceCategoryVoting} from "./tournament-voting-announce";

/**
 * Callables da votação do destaque da categoria: configurar (gestão), votar
 * (conta logada) e anunciar (gestão). Os núcleos `*Core` recebem `deps` para
 * os testes de emulador rodarem sem o Auth e sem push real.
 */

export type VotingDeps = {
  assertCanManage: (db: Firestore, uid: string, tournamentId: string) => Promise<Record<string, unknown>>;
  accountCreatedMs: (uid: string) => Promise<number | null>;
  deliver: (input: DeliverNotificationInput) => Promise<unknown>;
};

/**
 * Criação da conta no Auth (`metadata.creationTime`). Só conta inexistente vira
 * `null` (tratada como conta nova); qualquer outra falha do Auth recusa o voto
 * com `unavailable`, para um soluço do Auth não rebaixar ninguém a pendente.
 */
export async function authAccountCreatedMs(
  uid: string,
  getUser: (uid: string) => Promise<{metadata: {creationTime: string}}> = (u) => getAuth().getUser(u),
): Promise<number | null> {
  let creationTime: string;
  try {
    creationTime = (await getUser(uid)).metadata.creationTime;
  } catch (err: unknown) {
    if ((err as {code?: string})?.code === "auth/user-not-found") return null;
    logger.error(`votação: falha ao ler a criação da conta ${uid}`, err);
    throw new HttpsError("unavailable", "Não foi possível registrar seu voto agora. Tente de novo.");
  }
  const ms = Date.parse(creationTime);
  return Number.isFinite(ms) ? ms : null;
}

export const defaultVotingDeps: VotingDeps = {
  assertCanManage: assertCanManageTournament,
  accountCreatedMs: (uid) => authAccountCreatedMs(uid),
  deliver: deliverNotificationToUser,
};

const MAX_AWARD_NAME = 80;
const MAX_PRIZE_TEXT = 120;
const MAX_CATEGORIES = 100;

function requireUid(uid: string | null | undefined): string {
  if (!uid) throw new HttpsError("unauthenticated", "Login necessário");
  return uid;
}

function requireId(raw: unknown, field: string): string {
  const value = typeof raw === "string" ? raw.trim() : "";
  if (!value || value.includes("/")) throw new HttpsError("invalid-argument", `${field} obrigatório`);
  return value;
}

function optionalText(raw: unknown, max: number, field: string): string {
  if (raw == null) return "";
  if (typeof raw !== "string") throw new HttpsError("invalid-argument", `${field} inválido`);
  const value = raw.trim();
  if (value.length > max) throw new HttpsError("invalid-argument", `${field}: no máximo ${max} caracteres`);
  return value;
}

type ConfigInput = {
  tournamentId: string;
  enabled: boolean;
  awardName: string;
  categories: Record<string, CategoryVotingConfig>;
};

function parseCategoryInput(id: string, raw: unknown): CategoryVotingConfig {
  if (!raw || typeof raw !== "object" || Array.isArray(raw)) {
    throw new HttpsError("invalid-argument", `Categoria ${id} inválida`);
  }
  const c = raw as Record<string, unknown>;
  if (typeof c.enabled !== "boolean") throw new HttpsError("invalid-argument", `Categoria ${id}: enabled obrigatório`);
  return {
    enabled: c.enabled,
    prizeText: optionalText(c.prizeText, MAX_PRIZE_TEXT, "prizeText"),
    customAwardName: optionalText(c.customAwardName, MAX_AWARD_NAME, "customAwardName") || null,
  };
}

function parseConfigInput(raw: unknown): ConfigInput {
  const d = (raw ?? {}) as Record<string, unknown>;
  const tournamentId = requireId(d.tournamentId, "tournamentId");
  if (typeof d.enabled !== "boolean") throw new HttpsError("invalid-argument", "enabled obrigatório");
  const rawCategories = d.categories;
  if (!rawCategories || typeof rawCategories !== "object" || Array.isArray(rawCategories)) {
    throw new HttpsError("invalid-argument", "categories obrigatório");
  }
  const entries = Object.entries(rawCategories as Record<string, unknown>);
  if (entries.length > MAX_CATEGORIES) throw new HttpsError("invalid-argument", "Categorias demais");
  return {
    tournamentId,
    enabled: d.enabled,
    awardName: optionalText(d.awardName, MAX_AWARD_NAME, "awardName") || DEFAULT_AWARD_NAME,
    categories: Object.fromEntries(entries.map(([id, value]) => [id.trim(), parseCategoryInput(id, value)])),
  };
}

const ACTIVE = ["open", "final_stretch"] as const;

type SaveResult = {opened: string[]; cancelled: string[]};

/** O que muda numa categoria depois de gravar a configuração. */
async function applyCategoryConfig(
  db: Firestore,
  projectId: string,
  tournament: Record<string, unknown>,
  config: VotingConfig,
  tournamentId: string,
  categoryId: string,
): Promise<"opened" | "cancelled" | null> {
  const ref = db.doc(votingPaths(tournamentId).standings(categoryId));
  const categoryConfig = config.categories[categoryId];
  const label = {
    awardLabel: categoryAwardLabel(tournament, config, categoryId),
    prizeText: categoryConfig.prizeText,
  };
  const phase = await readPhase(db, tournamentId, categoryId);

  if (!config.enabled || !categoryConfig.enabled) {
    // `waiting` nunca abriu: some sem virar `cancelled`, e pode ser religada.
    if (phase === "waiting") {
      await writeIfPhase(db, ref, ["waiting"], {mode: "delete"});
      return null;
    }
    const cancelled = await writeIfPhase(db, ref, ACTIVE,
      {mode: "set", data: cancelledStandings(tournamentId, categoryId, label)});
    return cancelled ? "cancelled" : null;
  }
  if (phase === null || phase === "waiting") {
    if (isBracketPublished(tournament, categoryId)) {
      return (await openCategoryVoting(db, projectId, tournamentId, categoryId)) ? "opened" : null;
    }
    // Chave já concluída: a final passou e a votação nunca abre (ruling T4-a).
    // Sem doc `waiting`, a categoria não fica "Aguardando a chave" para sempre.
    if (isBracketCompleted(tournament, categoryId)) {
      if (phase === "waiting") await writeIfPhase(db, ref, ["waiting"], {mode: "delete"});
      return null;
    }
    await writeWaitingStandings(db, projectId, tournamentId, categoryId, label);
    return null;
  }
  // Nome e texto do prêmio editáveis até o fechamento.
  await writeIfPhase(db, ref, ACTIVE, {mode: "update", data: {...label, updatedAt: FieldValue.serverTimestamp()}});
  return null;
}

export async function saveTournamentVotingConfigCore(
  db: Firestore,
  projectId: string,
  callerUid: string | null,
  data: unknown,
  deps: VotingDeps = defaultVotingDeps,
): Promise<SaveResult> {
  const uid = requireUid(callerUid);
  const input = parseConfigInput(data);
  const {tournamentId} = input;
  const tournament = await deps.assertCanManage(db, uid, tournamentId);
  if (input.enabled && !(await loadTournamentVotingFlag(db))) {
    throw votingError("flag_off", "A votação do destaque ainda não está disponível.");
  }

  const configRef = db.doc(votingPaths(tournamentId).config);
  const existing = await configRef.get();
  const stored = parseVotingConfig(existing.data());
  const categories = Object.fromEntries(
    Object.entries({...stored.categories, ...input.categories})
      .filter(([id]) => isVotableCategory(tournament, id)),
  );
  const write = {
    enabled: input.enabled,
    awardName: input.awardName,
    categories,
    updatedAt: FieldValue.serverTimestamp(),
    updatedBy: uid,
  };
  if (existing.exists) await configRef.update(write);
  else await configRef.set({...write, firstOpenedAt: null});

  const config: VotingConfig = {...stored, enabled: input.enabled, awardName: input.awardName, categories};
  const result: SaveResult = {opened: [], cancelled: []};
  for (const categoryId of Object.keys(categories)) {
    const outcome = await applyCategoryConfig(db, projectId, tournament, config, tournamentId, categoryId);
    if (outcome === "opened") result.opened.push(categoryId);
    if (outcome === "cancelled") result.cancelled.push(categoryId);
  }
  return result;
}

export async function castTournamentVoteCore(
  db: Firestore,
  projectId: string,
  callerUid: string | null,
  data: unknown,
  deps: VotingDeps = defaultVotingDeps,
): Promise<{status: "counted" | "pending_phone"; weight: 1 | 3}> {
  const uid = requireUid(callerUid);
  const d = (data ?? {}) as Record<string, unknown>;
  return castVote(db, projectId, {
    voterUid: uid,
    tournamentId: requireId(d.tournamentId, "tournamentId"),
    categoryId: requireId(d.categoryId, "categoryId"),
    candidateUid: requireId(d.candidateUid, "candidateUid"),
  }, deps.accountCreatedMs);
}

export async function announceTournamentVotingCore(
  db: Firestore,
  projectId: string,
  callerUid: string | null,
  data: unknown,
  deps: VotingDeps = defaultVotingDeps,
): Promise<{announced: true}> {
  const uid = requireUid(callerUid);
  const d = (data ?? {}) as Record<string, unknown>;
  const tournamentId = requireId(d.tournamentId, "tournamentId");
  const categoryId = requireId(d.categoryId, "categoryId");
  await deps.assertCanManage(db, uid, tournamentId);
  await announceCategoryVoting(db, projectId, tournamentId, categoryId, "organizer", {deliver: deps.deliver});
  return {announced: true};
}

export const saveTournamentVotingConfig = onCall({region: CLIENT_FACING_REGIONS}, (request) =>
  saveTournamentVotingConfigCore(getFirestore(), getFirebaseProjectId(), request.auth?.uid ?? null, request.data));

export const castTournamentVote = onCall({region: CLIENT_FACING_REGIONS}, (request) =>
  castTournamentVoteCore(getFirestore(), getFirebaseProjectId(), request.auth?.uid ?? null, request.data));

export const announceTournamentVoting = onCall({
  region: CLIENT_FACING_REGIONS,
  secrets: [WEB_PUSH_PUBLIC_KEY, WEB_PUSH_PRIVATE_KEY, WEB_PUSH_SUBJECT],
}, (request) =>
  announceTournamentVotingCore(getFirestore(), getFirebaseProjectId(), request.auth?.uid ?? null, request.data));
