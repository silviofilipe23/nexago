/**
 * Remanejamento principal ↔ qualify na tela Equipes: "Distribuir por nível" (sempre segue a
 * pontuação) e "Trocar com…" (duas duplas de lados opostos trocam de lugar, funciona com os dois
 * lados cheios). Design: docs/superpowers/specs/2026-12-02-qualify-remanejo-por-nivel-design.md
 */
import {onCall, HttpsError} from "firebase-functions/v2/https";
import {
  getFirestore,
  type DocumentReference,
  type Firestore,
  type QueryDocumentSnapshot,
  type Transaction,
} from "firebase-admin/firestore";
import * as logger from "firebase-functions/logger";
import {assertCanManageTournament} from "./tournament-acl";
import {artifactsInscriptionsPath, artifactsTeamsPath, getFirebaseProjectId} from "./firebase-paths";
import {CLIENT_FACING_REGIONS} from "./function-regions";
import {asaasArenaSecrets} from "./asaas-client";
import {registrationAthleteUids} from "./tournament-registration-pix-helpers";
import {findCategory, resolveCategoryCapacity} from "./tournament-registration-guards";
import {categoryBracketPublished} from "./tournament-category-bracket-status";
import {qualifyLinkOfMain, qualifyLinkOfQualifier, type QualifyLink} from "./qualify-link";
import {isPromotedRegistration} from "./qualify-registration-rules";
import {qualifySideAthleteClashBlock, qualifySideTeamPatch, type QualifySide} from "./qualify-side-move";
import {
  planLevelDistribution,
  qualifySwapCheck,
  sameMoves,
  type RebalanceEntry,
  type RebalanceMove,
} from "./qualify-rebalance";
import {loadRegistrationStrengths} from "./qualify-team-strength";
import type {TeamStrength} from "./draw-pots";
import {
  cancelOpenPixForSideMove,
  categoryKeysOf,
  entrantUidsOf,
  fetchDocsByIds,
  inscriptionsInCategoriesQuery,
  notifySideMoved,
  sideBlockError,
  sideMovedFields,
} from "./qualify-side-move-io";

const PLAN_CHANGED = {
  reason: "plan_changed",
  message: "As inscrições mudaram desde a prévia. Abra a distribuição de novo.",
};

function str(value: unknown): string {
  return typeof value === "string" ? value.trim() : "";
}

function mainNameOf(tournament: Record<string, unknown>, link: QualifyLink): string {
  const main = findCategory(tournament, link.mainCategoryId);
  return str(main?.name) || str(main?.categoryName);
}

/** Vínculo da categoria (ela pode ser a principal ou o qualify) com as duas chaves ainda abertas. */
function openLinkOf(tournament: Record<string, unknown>, categoryId: string): QualifyLink {
  const link = qualifyLinkOfMain(tournament, categoryId) ?? qualifyLinkOfQualifier(tournament, categoryId);
  if (!link) throw sideBlockError({reason: "not_linked", message: "Esta categoria não tem qualify."});
  const published = [link.mainCategoryId, link.qualifyCategoryId].some((id) =>
    categoryBracketPublished(tournament, categoryKeysOf(tournament, id)));
  if (published) {
    throw sideBlockError({
      reason: "bracket_published",
      message: "A chave já foi publicada. Não é mais possível remanejar as duplas.",
    });
  }
  return link;
}

function millisOf(value: unknown): number | null {
  const v = value as {toMillis?: () => number} | null | undefined;
  return typeof v?.toMillis === "function" ? v.toMillis() : null;
}

interface DistributionState {
  link: QualifyLink;
  plan: RebalanceMove[];
  entries: RebalanceEntry[];
  mainCapacity: number | null;
  qualifyCapacity: number | null;
}

/** Plano de distribuição para o estado lido. `strengths` sem uma inscrição do pool = mudou. */
function distributionFor(
  tournament: Record<string, unknown>,
  categoryId: string,
  docs: readonly QueryDocumentSnapshot[],
  strengths: ReadonlyMap<string, TeamStrength>,
  teams: ReadonlyMap<string, Record<string, unknown>>,
): DistributionState {
  const link = openLinkOf(tournament, categoryId);
  const mainKeys = new Set(categoryKeysOf(tournament, link.mainCategoryId));
  let promotedInMain = 0;
  const entries: RebalanceEntry[] = [];
  for (const doc of docs) {
    const data = doc.data() ?? {};
    if (data.waitlist === true) continue;
    const inMain = mainKeys.has(str(data.categoryId));
    if (isPromotedRegistration(data)) {
      if (inMain) promotedInMain++;
      continue;
    }
    const strength = strengths.get(doc.id);
    if (!strength) throw sideBlockError(PLAN_CHANGED);
    entries.push({
      registrationId: doc.id,
      side: inMain ? "main" : "qualify",
      points: strength.points,
      rating: strength.rating,
      createdAtMs: millisOf(data.createdAt),
    });
  }
  const mainCap = resolveCategoryCapacity(findCategory(tournament, link.mainCategoryId));
  const mainCapacity = mainCap == null ? null : Math.max(0, mainCap - promotedInMain);
  const qualifyCapacity = resolveCategoryCapacity(findCategory(tournament, link.qualifyCategoryId));
  const result = planLevelDistribution({entries, mainCapacity, qualifyCapacity});
  if (!result.ok) throw sideBlockError(result);
  assertNoAthleteOnBothSides(docs, mainKeys, result.moves, teams);
  return {link, plan: result.moves, entries, mainCapacity, qualifyCapacity};
}

/**
 * Depois da distribuição, nenhum atleta de dupla movida pode ter outra inscrição do lado de
 * destino (outra dupla, reserva solo, fila de espera) — mesma regra da troca de uma dupla.
 */
function assertNoAthleteOnBothSides(
  docs: readonly QueryDocumentSnapshot[],
  mainKeys: ReadonlySet<string>,
  moves: readonly RebalanceMove[],
  teams: ReadonlyMap<string, Record<string, unknown>>,
): void {
  const moving = new Set(moves.map((m) => m.registrationId));
  const sideOfDoc = (d: QueryDocumentSnapshot): QualifySide =>
    mainKeys.has(str(d.data()?.categoryId)) ? "main" : "qualify";
  for (const m of moves) {
    const mover = docs.find((d) => d.id === m.registrationId);
    if (!mover) continue;
    const data = mover.data() ?? {};
    const staying = docs.filter((d) => !moving.has(d.id) && sideOfDoc(d) === m.toSide);
    const clash = qualifySideAthleteClashBlock({
      entrantUids: entrantUidsOf(data, teams.get(str(data.teamId)) ?? null),
      destinationInscriptions: staying.map((d) => d.data() ?? {}),
    });
    if (clash) throw sideBlockError(clash);
  }
}

function poolQuery(db: Firestore, projectId: string, tournamentId: string, tournament: Record<string, unknown>, link: QualifyLink) {
  return inscriptionsInCategoriesQuery(db, projectId, tournamentId, [
    ...categoryKeysOf(tournament, link.mainCategoryId),
    ...categoryKeysOf(tournament, link.qualifyCategoryId),
  ]);
}

function parseExpectedMoves(raw: unknown): RebalanceMove[] {
  if (!Array.isArray(raw)) throw new HttpsError("invalid-argument", "expectedMoves obrigatório");
  const ids = raw.map((m) => str((m as Record<string, unknown>)?.registrationId));
  if (new Set(ids).size !== ids.length) throw new HttpsError("invalid-argument", "expectedMoves repetido");
  return raw.map((m) => {
    const registrationId = str((m as Record<string, unknown>)?.registrationId);
    const toSide = (m as Record<string, unknown>)?.toSide;
    if (!registrationId || (toSide !== "main" && toSide !== "qualify")) {
      throw new HttpsError("invalid-argument", "expectedMoves inválido");
    }
    return {registrationId, toSide};
  });
}

/**
 * "Distribuir por nível": sem `apply` devolve a prévia (quem sobe, quem desce, com pontuação);
 * com `apply` aplica — desde que o plano ainda seja o `expectedMoves` que o organizador viu.
 */
export const organizerDistributeQualifyByLevel = onCall({
  region: CLIENT_FACING_REGIONS,
  secrets: asaasArenaSecrets,
}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Login necessário");
  const tournamentId = str(request.data?.tournamentId);
  const categoryId = str(request.data?.categoryId);
  if (!tournamentId || !categoryId) {
    throw new HttpsError("invalid-argument", "tournamentId e categoryId obrigatórios");
  }
  const apply = request.data?.apply === true;
  const expected = apply ? parseExpectedMoves(request.data?.expectedMoves) : [];

  const db = getFirestore();
  const projectId = getFirebaseProjectId();
  const tournament = await assertCanManageTournament(db, uid, tournamentId);
  const tournamentRef = db.doc(`tournaments/${tournamentId}`);

  const link = openLinkOf(tournament, categoryId);
  const query = poolQuery(db, projectId, tournamentId, tournament, link);
  const docs = query ? (await query.get()).docs : [];
  const teams = await fetchDocsByIds(db, artifactsTeamsPath(projectId), docs.map((d) => str(d.data()?.teamId)));
  const strengths = await loadRegistrationStrengths(db, projectId, tournament, new Map(docs.map((d) => [
    d.id,
    registrationAthleteUids(d.data() ?? {}, teams.get(str(d.data()?.teamId)) ?? null),
  ])));
  const state = distributionFor(tournament, categoryId, docs, strengths, teams);

  const describe = (moves: readonly RebalanceMove[]) => moves.map((m) => {
    const e = state.entries.find((x) => x.registrationId === m.registrationId);
    return {...m, points: e?.points ?? null, rating: e?.rating ?? null};
  });

  if (!apply) {
    return {
      applied: false,
      moves: describe(state.plan),
      mainCapacity: state.mainCapacity,
      qualifyCapacity: state.qualifyCapacity,
    };
  }
  if (!sameMoves(state.plan, expected)) throw sideBlockError(PLAN_CHANGED);
  if (state.plan.length === 0) return {applied: true, moves: []};

  const regRef = (id: string): DocumentReference =>
    db.doc(`${artifactsInscriptionsPath(projectId)}/${id}`);
  for (const m of state.plan) await cancelOpenPixForSideMove(db, regRef(m.registrationId));

  const moved = await db.runTransaction(async (tx: Transaction) => {
    const t = (await tx.get(tournamentRef)).data() ?? {};
    const txLink = openLinkOf(t, categoryId);
    const txQuery = poolQuery(db, projectId, tournamentId, t, txLink);
    const txDocs = txQuery ? (await tx.get(txQuery)).docs : [];
    const txState = distributionFor(t, categoryId, txDocs, strengths, teams);
    if (!sameMoves(txState.plan, expected)) throw sideBlockError(PLAN_CHANGED);

    const byId = new Map(txDocs.map((d) => [d.id, d]));
    const teamRefs = txState.plan.map((m) => {
      const teamId = str(byId.get(m.registrationId)?.data()?.teamId);
      return teamId ? db.doc(`${artifactsTeamsPath(projectId)}/${teamId}`) : null;
    });
    const teamSnaps = await Promise.all(teamRefs.map((ref) => ref ? tx.get(ref) : Promise.resolve(null)));

    const out: Array<{toSide: QualifySide; athleteUids: string[]}> = [];
    txState.plan.forEach((m, i) => {
      const doc = byId.get(m.registrationId)!;
      const reg = doc.data() ?? {};
      const team = teamSnaps[i]?.exists ? teamSnaps[i]!.data() ?? null : null;
      const toCategoryId = m.toSide === "main" ? txLink.mainCategoryId : txLink.qualifyCategoryId;
      const fromCategoryId = m.toSide === "main" ? txLink.qualifyCategoryId : txLink.mainCategoryId;
      tx.update(doc.ref, sideMovedFields(toCategoryId, uid));
      const patch = qualifySideTeamPatch({
        team, tournamentId, fromKeys: new Set(categoryKeysOf(t, fromCategoryId)), toCategoryId,
      });
      if (teamRefs[i] && patch) tx.update(teamRefs[i]!, patch);
      out.push({toSide: m.toSide, athleteUids: registrationAthleteUids(reg, team)});
    });
    return out;
  });

  const mainName = mainNameOf(tournament, link);
  await Promise.all(moved.map((m) => notifySideMoved({...m, mainName, tournamentId})));
  logger.info("Organizer distributed qualify by level", {tournamentId, categoryId, uid, moves: state.plan});
  return {applied: true, moves: describe(state.plan)};
});

interface SwapSide {
  ref: DocumentReference;
  data: Record<string, unknown>;
  teamRef: DocumentReference | null;
  team: Record<string, unknown> | null;
}

/** Travas da troca para o estado lido (lado, chave, fila, promovida, atleta do outro lado). */
async function assertSwappable(
  read: (q: ReturnType<typeof inscriptionsInCategoriesQuery>) => Promise<QueryDocumentSnapshot[]>,
  db: Firestore,
  projectId: string,
  tournamentId: string,
  tournament: Record<string, unknown>,
  a: SwapSide,
  b: SwapSide,
) {
  const check = qualifySwapCheck({tournament, a: a.data, b: b.data});
  if (!check.ok) throw sideBlockError(check);
  const pairs: Array<[SwapSide, SwapSide, string]> = [[a, b, check.a.toCategoryId], [b, a, check.b.toCategoryId]];
  for (const [mover, other, toCategoryId] of pairs) {
    const docs = await read(inscriptionsInCategoriesQuery(db, projectId, tournamentId, categoryKeysOf(tournament, toCategoryId)));
    const clash = qualifySideAthleteClashBlock({
      entrantUids: entrantUidsOf(mover.data, mover.team),
      destinationInscriptions: docs.filter((d) => d.id !== other.ref.id).map((d) => d.data() ?? {}),
    });
    if (clash) throw sideBlockError(clash);
  }
  return check;
}

/** "Trocar com…": duas duplas de lados opostos trocam de lugar ao mesmo tempo. A pontuação de
 *  nível não trava (decisão de 02/12/2026): quem avisa a inversão é a confirmação do portal. */
export const organizerSwapQualifySides = onCall({
  region: CLIENT_FACING_REGIONS,
  secrets: asaasArenaSecrets,
}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Login necessário");
  const idA = str(request.data?.registrationId);
  const idB = str(request.data?.otherRegistrationId);
  if (!idA || !idB || idA === idB) {
    throw new HttpsError("invalid-argument", "Informe duas inscrições diferentes");
  }

  const db = getFirestore();
  const projectId = getFirebaseProjectId();
  const inscriptions = artifactsInscriptionsPath(projectId);
  const [snapA, snapB] = await Promise.all([db.doc(`${inscriptions}/${idA}`).get(), db.doc(`${inscriptions}/${idB}`).get()]);
  if (!snapA.exists || !snapB.exists) throw new HttpsError("not-found", "Inscrição não encontrada");
  const tournamentId = str(snapA.data()?.tournamentId);
  if (!tournamentId || tournamentId !== str(snapB.data()?.tournamentId)) {
    throw new HttpsError("failed-precondition", "As duas inscrições precisam ser do mesmo torneio");
  }
  await assertCanManageTournament(db, uid, tournamentId);
  const tournamentRef = db.doc(`tournaments/${tournamentId}`);

  const sideOf = async (
    snap: {ref: DocumentReference; data: () => Record<string, unknown> | undefined},
    getTeam: (ref: DocumentReference) => Promise<{exists: boolean; data: () => Record<string, unknown> | undefined}>,
  ): Promise<SwapSide> => {
    const data = snap.data() ?? {};
    const teamId = str(data.teamId);
    const teamRef = teamId ? db.doc(`${artifactsTeamsPath(projectId)}/${teamId}`) : null;
    const teamSnap = teamRef ? await getTeam(teamRef) : null;
    return {ref: snap.ref, data, teamRef, team: teamSnap?.exists ? teamSnap.data() ?? null : null};
  };

  // Checagem completa antes de tocar em cobrança; a transação checa de novo.
  {
    const tournament = (await tournamentRef.get()).data() ?? {};
    const [a, b] = await Promise.all([sideOf(snapA, (r) => r.get()), sideOf(snapB, (r) => r.get())]);
    await assertSwappable(async (q) => q ? (await q.get()).docs : [], db, projectId, tournamentId, tournament, a, b);
  }
  await cancelOpenPixForSideMove(db, snapA.ref);
  await cancelOpenPixForSideMove(db, snapB.ref);

  const result = await db.runTransaction(async (tx) => {
    const [tSnap, rA, rB] = await Promise.all([tx.get(tournamentRef), tx.get(snapA.ref), tx.get(snapB.ref)]);
    if (!rA.exists || !rB.exists) throw new HttpsError("not-found", "Inscrição não encontrada");
    const tournament = tSnap.data() ?? {};
    const [a, b] = await Promise.all([sideOf(rA, (r) => tx.get(r)), sideOf(rB, (r) => tx.get(r))]);
    const check = await assertSwappable(async (q) => q ? (await tx.get(q)).docs : [], db, projectId, tournamentId, tournament, a, b);

    for (const [side, target] of [[a, check.a], [b, check.b]] as const) {
      tx.update(side.ref, sideMovedFields(target.toCategoryId, uid));
      const patch = qualifySideTeamPatch({
        team: side.team,
        tournamentId,
        fromKeys: new Set(categoryKeysOf(tournament, target.fromCategoryId)),
        toCategoryId: target.toCategoryId,
      });
      if (side.teamRef && patch) tx.update(side.teamRef, patch);
    }
    const link = qualifyLinkOfMain(tournament, check.a.toSide === "main" ? check.a.toCategoryId : check.a.fromCategoryId);
    return {
      mainName: link ? mainNameOf(tournament, link) : "",
      moved: [
        {toSide: check.a.toSide, athleteUids: registrationAthleteUids(a.data, a.team)},
        {toSide: check.b.toSide, athleteUids: registrationAthleteUids(b.data, b.team)},
      ],
    };
  });

  await Promise.all(result.moved.map((m) => notifySideMoved({...m, mainName: result.mainName, tournamentId})));
  logger.info("Organizer swapped qualify sides", {tournamentId, uid, idA, idB});
  return {ok: true};
});
