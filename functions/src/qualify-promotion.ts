/**
 * Sincronização da promoção do qualify: deixa a chave principal com exatamente os classificados
 * do qualify, abrindo e devolvendo vagas por diferença.
 *
 * A regra de quem entra e quem sai mora em `qualify-promotion-plan.ts`. Aqui fica só ler o
 * estado, aplicar o plano numa transação única e avisar os atletas promovidos. Rodar de novo
 * com o mesmo estado não grava nada: é o que deixa trigger, callable e regeração da chave
 * chamarem a mesma função sem combinar entre si.
 */
import {onCall, HttpsError} from "firebase-functions/v2/https";
import {onDocumentUpdated} from "firebase-functions/v2/firestore";
import {
  FieldValue,
  getFirestore,
  type Firestore,
  type Transaction,
} from "firebase-admin/firestore";
import * as logger from "firebase-functions/logger";
import {qualifyLinkOfQualifier, isQualifyCategory, type QualifyLink} from "./qualify-link";
import {
  planQualifyPromotion,
  promotedInscriptionId,
  promotedTeamId,
  shouldSyncQualifyPromotion,
  type QualifyPromotionPlan,
} from "./qualify-promotion-plan";
import {findCategoryIndex, planCategoryCapacityShift} from "./tournament-category-capacity";
import {categoryBracketPublished} from "./tournament-category-bracket-status";
import {resolveCategoryMatchKeys} from "./tournament-registration-guards";
import {notifyBracketPublishedAthletes} from "./organizer-category-ops-bracket-notify";
import {assertCanManageTournament} from "./tournament-acl";
import {
  artifactsInscriptionsPath,
  artifactsMatchesPath,
  artifactsTeamsPath,
  getFirebaseProjectId,
} from "./firebase-paths";
import {CLIENT_FACING_REGIONS} from "./function-regions";

const PROMOTED_CREATED_VIA = "qualify";
const PROMOTED_TITLE = "Você se classificou para a chave principal";

/** Campos da inscrição do qualify que a promovida herda, quando existem. */
const COPIED_INSCRIPTION_FIELDS = [
  "participantUids",
  "captainUid",
  "player1Id",
  "teamSize",
  "teamName",
  "uniformByUid",
] as const;

export interface QualifySyncResult {
  created: number;
  removed: number;
  drift: boolean;
  decided: boolean;
}

export interface PromotedNotice {
  tournamentId: string;
  /** Id canônico da principal. */
  categoryId: string;
  categoryLabel: string;
  /** Ids das equipes promovidas (`qualify_<inscriptionId do qualify>`). */
  teamIds: string[];
}

export interface QualifySyncDeps {
  /** Aviso aos atletas promovidos. Padrão: o mesmo helper do push de chave publicada. */
  notifyPromoted?: (notice: PromotedNotice) => Promise<void>;
}

export interface QualifySyncOptions extends QualifySyncDeps {
  promoteAll?: boolean;
}

const EMPTY_RESULT: QualifySyncResult = {created: 0, removed: 0, drift: false, decided: false};

type Data = Record<string, unknown>;

function trimmed(value: unknown): string {
  return typeof value === "string" ? value.trim() : "";
}

function toInt(value: unknown): number {
  const n = Number(value);
  return Number.isFinite(n) ? Math.trunc(n) : 0;
}

/** `categories[i].id` (ou o que o doc tiver no lugar), para gravar em inscrição e equipe. */
function canonicalCategoryId(categories: unknown[], index: number, fallback: string): string {
  const entry = (categories[index] ?? {}) as Data;
  return trimmed(entry.id) || trimmed(entry.categoryId) || fallback;
}

function categoryLabelOf(categories: unknown[], index: number, fallback: string): string {
  const entry = (categories[index] ?? {}) as Data;
  return trimmed(entry.name) || trimmed(entry.categoryName) || fallback;
}

/**
 * Chave de `categoryOps` do qualify: a que já tem entrada (a geração grava pela chave que o
 * portal mandou), senão o id canônico.
 */
function qualifyOpsKey(tournament: Data, link: QualifyLink, canonicalId: string): string {
  const ops = (tournament.categoryOps ?? {}) as Data;
  for (const key of resolveCategoryMatchKeys(tournament, link.qualifyCategoryId)) {
    const entry = ops[key];
    if (entry && typeof entry === "object") return key;
  }
  return canonicalId;
}

interface SyncState {
  link: QualifyLink;
  /** `promoteAll` como está gravado, antes do pedido desta chamada. */
  storedPromoteAll: boolean;
  categories: unknown[];
  mainId: string;
  qualifyId: string;
  mainLabel: string;
  opsKey: string;
  opsEntry: Data;
  qualifyInscriptions: Map<string, Data>;
  promoted: Map<string, Data>;
  /** Inscrições fora da fila na principal, promovidas incluídas. */
  mainOccupied: number;
  plan: QualifyPromotionPlan;
}

/** Promovida por ESTE qualify: outro qualify (vínculo antigo) da mesma principal não é dela. */
function isPromotedBy(inscription: Data, categories: unknown[], qualifyIndex: number): boolean {
  if (inscription.createdVia !== PROMOTED_CREATED_VIA) return false;
  const from = (inscription.qualifiedFrom ?? {}) as Data;
  return findCategoryIndex(categories, trimmed(from.categoryId)) === qualifyIndex;
}

/** Lê tudo e planeja. Só leituras: nada grava antes daqui terminar. */
async function readSyncState(
  tx: Transaction,
  db: Firestore,
  projectId: string,
  tournamentId: string,
  qualifyCategoryId: string,
  promoteAll: boolean,
): Promise<SyncState | null> {
  const tournamentSnap = await tx.get(db.doc(`tournaments/${tournamentId}`));
  const tournament = (tournamentSnap.data() ?? {}) as Data;
  const stored = qualifyLinkOfQualifier(tournament, qualifyCategoryId);
  if (!stored) return null;
  const link = promoteAll ? {...stored, promoteAll: true} : stored;

  const categories = Array.isArray(tournament.categories) ? tournament.categories : [];
  const qualifyIndex = findCategoryIndex(categories, link.qualifyCategoryId);
  const mainIndex = findCategoryIndex(categories, link.mainCategoryId);
  const qualifyId = canonicalCategoryId(categories, qualifyIndex, link.qualifyCategoryId);
  const mainId = canonicalCategoryId(categories, mainIndex, link.mainCategoryId);

  const [matchesSnap, inscriptionsSnap] = await Promise.all([
    tx.get(db.collection(artifactsMatchesPath(projectId))
      .where("tournamentId", "==", tournamentId)
      .where("qualify", "==", true)),
    tx.get(db.collection(artifactsInscriptionsPath(projectId))
      .where("tournamentId", "==", tournamentId)),
  ]);

  const matches = matchesSnap.docs
    .map((doc) => doc.data() as Data)
    .filter((m) => findCategoryIndex(categories, trimmed(m.categoryId)) === qualifyIndex)
    .map((m) => ({round: toInt(m.round), status: m.status, winnerId: trimmed(m.winnerId)}));

  const qualifyInscriptions = new Map<string, Data>();
  const promoted = new Map<string, Data>();
  let mainOccupied = 0;
  for (const doc of inscriptionsSnap.docs) {
    const data = doc.data() as Data;
    const index = findCategoryIndex(categories, trimmed(data.categoryId));
    if (index === qualifyIndex) qualifyInscriptions.set(doc.id, data);
    if (index !== mainIndex) continue;
    if (data.waitlist !== true) mainOccupied++;
    if (isPromotedBy(data, categories, qualifyIndex)) promoted.set(doc.id, data);
  }

  const opsKey = qualifyOpsKey(tournament, link, qualifyId);
  const opsEntry = (((tournament.categoryOps ?? {}) as Data)[opsKey] ?? {}) as Data;
  const bracketConfig = (opsEntry.bracketConfig ?? {}) as Data;
  const directQualifiers = Array.isArray(bracketConfig.directQualifiers) ?
    bracketConfig.directQualifiers.map((id) => String(id)) : [];

  const plan = planQualifyPromotion({
    link,
    lastRound: Math.max(0, toInt(bracketConfig.rounds)),
    directQualifiers,
    matches,
    qualifyInscriptions: [...qualifyInscriptions].map(([id, data]) => ({
      id,
      teamId: trimmed(data.teamId),
      isPaid: data.isPaid === true,
      waitlist: data.waitlist === true,
      partnerPending: data.partnerPending === true,
    })),
    promotedInscriptionIds: [...promoted.keys()],
    mainBracketPublished: categoryBracketPublished(
      tournament, resolveCategoryMatchKeys(tournament, link.mainCategoryId)),
  });

  return {
    link,
    storedPromoteAll: stored.promoteAll,
    categories,
    mainId,
    qualifyId,
    mainLabel: categoryLabelOf(categories, mainIndex, mainId),
    opsKey,
    opsEntry,
    qualifyInscriptions,
    promoted,
    mainOccupied,
    plan,
  };
}

function promotedInscriptionDoc(
  state: SyncState,
  tournamentId: string,
  qualifyInscriptionId: string,
  qualifyInscription: Data,
): Data {
  const qualifyTeamId = trimmed(qualifyInscription.teamId);
  const copied: Data = {};
  for (const field of COPIED_INSCRIPTION_FIELDS) {
    if (qualifyInscription[field] !== undefined) copied[field] = qualifyInscription[field];
  }
  return {
    ...copied,
    tournamentId,
    categoryId: state.mainId,
    teamId: promotedTeamId(qualifyInscriptionId),
    isPaid: true,
    paidAmount: 0,
    waitlist: false,
    createdVia: PROMOTED_CREATED_VIA,
    qualifiedFrom: {
      categoryId: state.qualifyId,
      inscriptionId: qualifyInscriptionId,
      teamId: qualifyTeamId,
    },
    createdAt: FieldValue.serverTimestamp(),
    updatedAt: FieldValue.serverTimestamp(),
  };
}

/**
 * Cópia da equipe do qualify para a principal. `createdAt` novo de propósito: é o que faz
 * `pickPairTeamId` (o mais antigo vence) continuar escolhendo o doc histórico da dupla em
 * torneios futuros — o mesmo que `resolvePairTeamTx` faz com a 2ª categoria de um torneio,
 * que nasce com `pairKey` e `createdAt` próprios.
 */
function promotedTeamDoc(state: SyncState, qualifyTeam: Data): Data {
  return {
    ...qualifyTeam,
    categoryId: state.mainId,
    registrationPaid: true,
    createdAt: FieldValue.serverTimestamp(),
    updatedAt: FieldValue.serverTimestamp(),
  };
}

/** Mudanças no doc do torneio; `null` quando não há nada a gravar. */
function tournamentPatch(state: SyncState, promoteAllRequested: boolean): Data | null {
  const {plan, link} = state;
  const patch: Data = {};

  const qualifyPatch: Data = {};
  if (promoteAllRequested && !state.storedPromoteAll) qualifyPatch.promoteAll = true;
  const promotedCount = state.promoted.size - plan.toRemove.length + plan.toCreate.length;
  if (promotedCount !== link.promotedCount) qualifyPatch.promotedCount = promotedCount;
  if (Object.keys(qualifyPatch).length > 0) {
    patch.qualify = {[link.qualifyCategoryId]: qualifyPatch};
  }

  if (plan.capacityDelta !== 0) {
    const shift = planCategoryCapacityShift({
      categories: state.categories,
      categoryKey: link.mainCategoryId,
      delta: plan.capacityDelta,
      occupied: state.mainOccupied - plan.toRemove.length + plan.toCreate.length,
    });
    if (shift) patch.categories = shift.categories;
  }

  const opsPatch: Data = {};
  if (plan.qualifyBracketStatus && state.opsEntry.bracketStatus !== plan.qualifyBracketStatus) {
    opsPatch.bracketStatus = plan.qualifyBracketStatus;
  }
  if (plan.drift && state.opsEntry.qualifyDrift !== true) opsPatch.qualifyDrift = true;
  if (!plan.drift && state.opsEntry.qualifyDrift !== undefined) {
    opsPatch.qualifyDrift = FieldValue.delete();
  }
  if (Object.keys(opsPatch).length > 0) {
    patch.categoryOps = {[state.opsKey]: {...opsPatch, updatedAt: FieldValue.serverTimestamp()}};
  }

  if (Object.keys(patch).length === 0) return null;
  return {...patch, updatedAt: FieldValue.serverTimestamp()};
}

interface SyncOutcome {
  result: QualifySyncResult;
  notice: PromotedNotice | null;
}

async function runSyncTransaction(
  tx: Transaction,
  db: Firestore,
  projectId: string,
  tournamentId: string,
  qualifyCategoryId: string,
  promoteAll: boolean,
): Promise<SyncOutcome> {
  const read = await readSyncState(tx, db, projectId, tournamentId, qualifyCategoryId, promoteAll);
  if (!read) return {result: EMPTY_RESULT, notice: null};

  const teamsPath = artifactsTeamsPath(projectId);
  const inscriptionsPath = artifactsInscriptionsPath(projectId);

  // Última leitura: as equipes do qualify a copiar.
  const candidates = read.plan.toCreate
    .map((id) => ({id, inscription: read.qualifyInscriptions.get(id) ?? {}}))
    .filter(({inscription}) => trimmed(inscription.teamId) !== "");
  const teamSnaps = await Promise.all(candidates.map(({inscription}) =>
    tx.get(db.doc(`${teamsPath}/${trimmed(inscription.teamId)}`))));

  // Sem a equipe do qualify a promovida nasceria vazia: fica de fora até o dado ser corrigido.
  const toCreate = candidates
    .map((candidate, i) => ({...candidate, team: teamSnaps[i].data() as Data | undefined}))
    .filter(({id, inscription, team}) => {
      if (team) return true;
      logger.warn("syncQualifyPromotion: equipe do qualify não encontrada, promoção adiada", {
        tournamentId, qualifyCategoryId, inscriptionId: id, teamId: trimmed(inscription.teamId),
      });
      return false;
    });
  const createIds = toCreate.map(({id}) => id);
  const state: SyncState = {
    ...read,
    plan: {
      ...read.plan,
      toCreate: createIds,
      capacityDelta: createIds.length - read.plan.toRemove.length,
    },
  };
  const {plan} = state;

  const createdTeamIds: string[] = [];
  toCreate.forEach(({id, inscription, team}) => {
    const teamId = promotedTeamId(id);
    tx.set(db.doc(`${teamsPath}/${teamId}`), promotedTeamDoc(state, team ?? {}));
    tx.set(db.doc(`${inscriptionsPath}/${promotedInscriptionId(id)}`),
      promotedInscriptionDoc(state, tournamentId, id, inscription));
    createdTeamIds.push(teamId);
  });

  for (const promotedId of plan.toRemove) {
    const teamId = trimmed(state.promoted.get(promotedId)?.teamId);
    tx.delete(db.doc(`${inscriptionsPath}/${promotedId}`));
    if (teamId) tx.delete(db.doc(`${teamsPath}/${teamId}`));
  }

  const patch = tournamentPatch(state, promoteAll);
  if (patch) tx.set(db.doc(`tournaments/${tournamentId}`), patch, {merge: true});

  return {
    result: {
      created: createdTeamIds.length,
      removed: plan.toRemove.length,
      drift: plan.drift,
      decided: plan.decided,
    },
    notice: createdTeamIds.length > 0 ?
      {tournamentId, categoryId: state.mainId, categoryLabel: state.mainLabel, teamIds: createdTeamIds} :
      null,
  };
}

function defaultNotifyPromoted(db: Firestore, projectId: string) {
  return async (notice: PromotedNotice): Promise<void> => {
    await notifyBracketPublishedAthletes({
      db,
      projectId,
      tournamentId: notice.tournamentId,
      categoryId: notice.categoryId,
      categoryLabel: notice.categoryLabel,
      format: "",
      teamIds: notice.teamIds,
      teamsPath: (teamId) => `${artifactsTeamsPath(projectId)}/${teamId}`,
      message: {
        title: PROMOTED_TITLE,
        body: `Sua equipe avançou do qualify e está na chave de ${notice.categoryLabel}.`,
        // Mesmo tipo do push de chave publicada: o app já sabe abrir a chave por ele.
        type: "tournament_bracket_published",
      },
    });
  };
}

export async function syncQualifyPromotion(
  db: Firestore,
  projectId: string,
  tournamentId: string,
  qualifyCategoryId: string,
  options?: QualifySyncOptions,
): Promise<QualifySyncResult> {
  const promoteAll = options?.promoteAll === true;
  const outcome = await db.runTransaction((tx) =>
    runSyncTransaction(tx, db, projectId, tournamentId, qualifyCategoryId, promoteAll));

  if (outcome.notice) {
    const notify = options?.notifyPromoted ?? defaultNotifyPromoted(db, projectId);
    try {
      await notify(outcome.notice);
    } catch (e) {
      logger.warn("syncQualifyPromotion: falha ao notificar promovidos", {
        tournamentId, qualifyCategoryId, e,
      });
    }
  }
  return outcome.result;
}

/** Resultado do qualify mudou: re-sincroniza a promoção. Nunca relança. */
export const onQualifyMatchUpdatedSyncPromotion = onDocumentUpdated(
  "artifacts/{appId}/public/data/matches/{matchId}",
  async (event) => {
    const before = event.data?.before.data() as Data | undefined;
    const after = event.data?.after.data() as Data | undefined;
    if (!shouldSyncQualifyPromotion(before, after) || !after) return;

    const tournamentId = trimmed(after.tournamentId);
    const categoryId = trimmed(after.categoryId);
    if (!tournamentId || !categoryId) return;

    try {
      const result = await syncQualifyPromotion(
        getFirestore(), event.params.appId, tournamentId, categoryId);
      logger.info("onQualifyMatchUpdatedSyncPromotion: sincronizado", {
        matchId: event.params.matchId, tournamentId, categoryId, ...result,
      });
    } catch (e) {
      logger.error("onQualifyMatchUpdatedSyncPromotion: falha ao sincronizar", {
        matchId: event.params.matchId, tournamentId, categoryId, e,
      });
    }
  },
);

/** Organizador: re-sincroniza a promoção, ou classifica todos (`promoteAll`). */
export const organizerPromoteQualifiers = onCall({
  region: CLIENT_FACING_REGIONS,
}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Login necessário");

  const tournamentId = trimmed(request.data?.tournamentId);
  const categoryId = trimmed(request.data?.categoryId);
  if (!tournamentId || !categoryId) {
    throw new HttpsError("invalid-argument", "tournamentId e categoryId obrigatórios");
  }

  const db = getFirestore();
  await assertCanManageTournament(db, uid, tournamentId);

  const tournamentSnap = await db.doc(`tournaments/${tournamentId}`).get();
  if (!isQualifyCategory((tournamentSnap.data() ?? {}) as Data, categoryId)) {
    throw new HttpsError("invalid-argument", "Esta categoria não é um qualify.");
  }

  return syncQualifyPromotion(
    db,
    getFirebaseProjectId(),
    tournamentId,
    categoryId,
    request.data?.promoteAll === true ? {promoteAll: true} : undefined,
  );
});
