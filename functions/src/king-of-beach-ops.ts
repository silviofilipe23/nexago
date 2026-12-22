/**
 * Rei/Rainha da Praia: callables que montam cada fase seguinte e a final sobre as
 * vagas da chave publicada. Quem decide é `king-of-beach-stages.ts` (puro); aqui
 * ficam a leitura, a autorização e a gravação, numa transação só.
 * Spec: docs/superpowers/specs/2026-12-21-rei-rainha-da-praia-design.md (4.2).
 */

import {FieldValue, getFirestore} from "firebase-admin/firestore";
import type {Firestore, Transaction} from "firebase-admin/firestore";
import * as logger from "firebase-functions/logger";
import {HttpsError, onCall} from "firebase-functions/v2/https";
import {
  artifactsInscriptionsPath,
  artifactsMatchesPath,
  getFirebaseProjectId,
} from "./firebase-paths";
import {CLIENT_FACING_REGIONS} from "./function-regions";
import {KOB_BRACKET_FORMAT, kobFinalSlotFields, kobStageSlotFields} from "./king-of-beach-builder";
import type {KobGroup} from "./king-of-beach-builder";
import {
  KOB_MAX_LATER_STAGES,
  kobStageField,
  kobStageFieldsFrom,
  resolveKobConfig,
} from "./king-of-beach-config";
import type {KobConfig} from "./king-of-beach-config";
import {kobStageLayouts} from "./king-of-beach-layout";
import {loadKobAthleteNames} from "./king-of-beach-names";
import {
  KobStageError,
  assertLaterStagesOpen,
  kobSlotResidueReset,
  kobStageMatches,
  planFinal,
  planNextStage,
} from "./king-of-beach-stages";
import type {KobBuiltStages, KobGroupRoster, KobMatchDoc, KobMatchFill} from "./king-of-beach-stages";
import {KobMatchType, normalizeMatchType} from "./match-status";
import {confirmedTeamIds} from "./organizer-category-ops";
import {assertCanManageTournament} from "./tournament-acl";
import {syncTournamentLiveMatchesNow} from "./tournament-live-matches";
import {findCategory} from "./tournament-registration-guards";

type Data = Record<string, unknown>;

/** Valem para quem estava escalado: presença na mesa e lembrete já enviado. */
const LINEUP_BOUND_FIELDS: readonly string[] = ["checkIn", "sentReminder"];

/** O que identifica a categoria em toda leitura e gravação deste módulo. */
interface CategoryScope {
  db: Firestore;
  projectId: string;
  tournamentId: string;
  categoryId: string;
}

interface KobCategoryState {
  config: KobConfig;
  groups: KobGroup[];
  matches: KobMatchDoc[];
  builtStages: KobBuiltStages;
  hasFinalSnapshot: boolean;
}

function asData(raw: unknown): Data {
  return raw !== null && typeof raw === "object" && !Array.isArray(raw) ? (raw as Data) : {};
}

/** Lista de ids do pedido, sem espaços; qualquer item vazio ou não texto recusa a lista. */
function parseIds(raw: unknown, field: string): string[] {
  const ids = Array.isArray(raw)
    ? raw.map((id) => (typeof id === "string" ? id.trim() : ""))
    : [];
  if (ids.length === 0 || ids.some((id) => !id)) {
    throw new HttpsError("invalid-argument", `${field} precisa ser uma lista de atletas.`);
  }
  return ids;
}

function parsePair(raw: unknown, field: string): [string, string] {
  const [first, second, ...rest] = parseIds(raw, field);
  if (!first || !second || rest.length > 0) {
    throw new HttpsError("invalid-argument", `${field} precisa ter exatamente dois atletas.`);
  }
  return [first, second];
}

/** Campo opcional: o SDK web envia `undefined` como `null`. */
function optional<T>(raw: unknown, parse: (value: unknown) => T): T | undefined {
  return raw === undefined || raw === null ? undefined : parse(raw);
}

/** A fase a montar: 2 em diante. O painel anterior às fases variáveis não manda o campo. */
function parseStage(raw: unknown): number {
  const stage = Number(raw);
  if (!Number.isInteger(stage) || stage < 2 || stage > KOB_MAX_LATER_STAGES + 1) {
    throw new HttpsError("invalid-argument", "stage precisa ser o número de uma fase seguinte.");
  }
  return stage;
}

/**
 * Os grupos das fases já montadas. O retrato anterior às fases variáveis só tem
 * `qualified`: era sempre um grupo só, de id "2".
 */
function builtStagesOf(ops: Data): KobBuiltStages {
  const entries = kobStageFieldsFrom(2).flatMap((field, i): Array<[number, KobGroupRoster[]]> => {
    const {qualified, groups} = asData(ops[field]);
    if (!Array.isArray(qualified)) return [];
    const stage = i + 2;
    return [[stage, Array.isArray(groups)
      ? (groups as KobGroupRoster[])
      : [{id: String(stage), teamIds: qualified as string[]}]]];
  });
  return new Map(entries);
}

/** Login, entrada e gestão do torneio, nesta ordem. */
async function authorize(uid: string | undefined, data: Data): Promise<CategoryScope> {
  if (!uid) throw new HttpsError("unauthenticated", "Login necessário");
  const tournamentId = typeof data.tournamentId === "string" ? data.tournamentId.trim() : "";
  const categoryId = typeof data.categoryId === "string" ? data.categoryId.trim() : "";
  if (!tournamentId || !categoryId) {
    throw new HttpsError("invalid-argument", "tournamentId e categoryId obrigatórios");
  }
  const db = getFirestore();
  await assertCanManageTournament(db, uid, tournamentId);
  return {db, projectId: getFirebaseProjectId(), tournamentId, categoryId};
}

/** A chave publicada da categoria: o plano efetivo, os grupos, os jogos e os retratos. */
async function readCategory(tx: Transaction, scope: CategoryScope): Promise<KobCategoryState> {
  const {db, projectId, tournamentId, categoryId} = scope;
  const [tournamentSnap, matchesSnap] = await Promise.all([
    tx.get(db.doc(`tournaments/${tournamentId}`)),
    tx.get(
      db.collection(artifactsMatchesPath(projectId))
        .where("tournamentId", "==", tournamentId)
        .where("categoryId", "==", categoryId),
    ),
  ]);
  const tournament = tournamentSnap.data() ?? {};
  if (findCategory(tournament, categoryId)?.bracketFormat !== KOB_BRACKET_FORMAT) {
    throw new KobStageError("Esta categoria não é Rei/Rainha da Praia.", "kob_format_mismatch");
  }
  const ops = asData(asData(tournament.categoryOps)[categoryId]);
  const groups = Array.isArray(ops.groupsPreview) ? (ops.groupsPreview as KobGroup[]) : [];
  if (groups.length === 0 || matchesSnap.empty || !ops.bracketConfig) {
    throw new KobStageError(
      "A chave desta categoria ainda não foi gerada. Gere a chave primeiro.",
      "kob_invalid_layout",
    );
  }
  return {
    // Já gravado pela geração: sem a categoria, para não misturar com o planejado.
    config: resolveKobConfig(asData(ops.bracketConfig), undefined),
    groups,
    matches: matchesSnap.docs.map((doc) => ({id: doc.id, data: doc.data()})),
    builtStages: builtStagesOf(ops),
    hasFinalSnapshot: Boolean(ops.kobFinal),
  };
}

/**
 * Grava por cima da partida com `update`: agenda e quadra da vaga ficam; placar
 * lançado nela por engano sai (`true` = havia e foi limpo).
 */
function writeFill(tx: Transaction, scope: CategoryScope, state: KobCategoryState, fill: KobMatchFill): boolean {
  const current = state.matches.find((match) => match.id === fill.matchId)?.data ?? {};
  const isSameLineup =
    current.teamAId === fill.fields.teamAId && current.teamBId === fill.fields.teamBId;
  const reset = kobSlotResidueReset(current);
  const removed = [
    ...fill.deleteFields,
    ...(isSameLineup ? [] : LINEUP_BOUND_FIELDS),
    ...(reset?.deleteFields ?? []),
  ];
  tx.update(scope.db.doc(`${artifactsMatchesPath(scope.projectId)}/${fill.matchId}`), {
    ...fill.fields,
    ...(reset ? {status: reset.status} : {}),
    ...Object.fromEntries(removed.map((field) => [field, FieldValue.delete()])),
    updatedAt: FieldValue.serverTimestamp(),
  });
  return reset !== null;
}

/**
 * O que a vaga limpa deixa fora do doc: a sequência de pontos, que a mesa
 * reproduziria no jogo de verdade, e o contador de partidas ao vivo. A fase já
 * está gravada: falha aqui é registrada e não vira erro da callable.
 */
async function settleResetSlots(scope: CategoryScope, matchIds: readonly string[]): Promise<void> {
  if (matchIds.length === 0) return;
  const {db, projectId, tournamentId} = scope;
  try {
    const events = await Promise.all(matchIds.map((id) =>
      db.collection(`${artifactsMatchesPath(projectId)}/${id}/pointEvents`).get()));
    await Promise.all(events.flatMap((snap) => snap.docs).map((doc) => doc.ref.delete()));
    await syncTournamentLiveMatchesNow(db, projectId, tournamentId);
  } catch (e) {
    logger.error("king-of-beach: falha ao limpar o ao vivo das vagas", {tournamentId, matchIds, e});
  }
}

function writeCategoryOps(tx: Transaction, scope: CategoryScope, fields: Data): void {
  const now = FieldValue.serverTimestamp();
  tx.set(
    scope.db.doc(`tournaments/${scope.tournamentId}`),
    {categoryOps: {[scope.categoryId]: {...fields, updatedAt: now}}, updatedAt: now},
    {merge: true},
  );
}

const hasLineup = ({data}: KobMatchDoc): boolean =>
  Array.isArray(data.kobTeamIds) && data.kobTeamIds.length > 0;

/**
 * Montar `stage` de novo invalida o que veio depois dela: as fases seguintes e a
 * final já montadas voltam a ser vagas. Alguma já iniciada recusa a operação.
 */
function planReopening(state: KobCategoryState, stage: number): KobMatchFill[] {
  const {config, groups, matches, builtStages, hasFinalSnapshot} = state;
  assertLaterStagesOpen(config, stage, matches);

  const stages = kobStageLayouts(config, groups.map((group) => group.id))
    .filter((layout) => layout.stage > stage)
    .flatMap((layout) => {
      const slots = kobStageMatches(matches, layout.stage);
      if (!slots.some(hasLineup) && !builtStages.has(layout.stage)) return [];
      const planned = kobStageSlotFields(layout);
      return slots.map((slot, i) => ({matchId: slot.id, fields: planned[i]!, deleteFields: []}));
    });
  const final = matches.find(
    ({data}) => normalizeMatchType(data.matchType) === normalizeMatchType(KobMatchType.final));
  if (!final || (!hasLineup(final) && !hasFinalSnapshot)) return stages;
  return [
    ...stages,
    {matchId: final.id, fields: kobFinalSlotFields(config), deleteFields: ["kobFinalists"]},
  ];
}

/** Recusa do planejador vira erro de tela; o inesperado é registrado e segue adiante. */
async function translateErrors<T>(operation: string, scope: CategoryScope, run: () => Promise<T>): Promise<T> {
  try {
    return await run();
  } catch (e) {
    if (e instanceof KobStageError) {
      throw new HttpsError("failed-precondition", e.message, {reason: e.reason, ...e.details});
    }
    if (!(e instanceof HttpsError)) {
      const {tournamentId, categoryId} = scope;
      logger.error(`${operation}: falha inesperada`, {tournamentId, categoryId, e});
    }
    throw e;
  }
}

/**
 * Preenche uma fase com os classificados da anterior: a segunda, ou a de `stage`.
 * Chamar de novo, antes do primeiro jogo, é regerar.
 */
export const kobBuildSecondStage = onCall({
  region: CLIENT_FACING_REGIONS,
}, async (request) => {
  const data = asData(request.data);
  const scope = await authorize(request.auth?.uid, data);
  const confirmedOrder = optional(data.confirmedOrder, (raw) => parseIds(raw, "confirmedOrder"));
  const stage = optional(data.stage, parseStage) ?? 2;

  return translateErrors("kobBuildSecondStage", scope, async () => {
    const {resetIds, ...result} = await scope.db.runTransaction(async (tx) => {
      const state = await readCategory(tx, scope);
      const {config, groups, builtStages, matches} = state;
      const names = await loadKobAthleteNames(
        scope.db, scope.projectId, groups.flatMap((group) => group.teamIds));
      const {qualified, groups: stageGroups, fills} = planNextStage({
        config, stage, groups, builtStages, matches, names, confirmedOrder,
      });

      const reset = [...fills, ...planReopening(state, stage)]
        .filter((fill) => writeFill(tx, scope, state, fill));
      writeCategoryOps(tx, scope, {
        ...Object.fromEntries(kobStageFieldsFrom(stage + 1).map((field) => [field, FieldValue.delete()])),
        [kobStageField(stage)]: {qualified, groups: stageGroups, builtAt: FieldValue.serverTimestamp()},
        kobFinal: FieldValue.delete(),
      });
      return {qualified, resetIds: reset.map((fill) => fill.matchId)};
    });
    await settleResetSlots(scope, resetIds);
    return result;
  });
});

/** Monta a final com os dois finalistas e o parceiro que cada um escolheu. */
export const kobBuildFinal = onCall({
  region: CLIENT_FACING_REGIONS,
}, async (request) => {
  const data = asData(request.data);
  const scope = await authorize(request.auth?.uid, data);
  const partners = parsePair(data.partners, "partners");
  const confirmedOrder = optional(data.confirmedOrder, (raw) => parsePair(raw, "confirmedOrder"));

  return translateErrors("kobBuildFinal", scope, async () => {
    const {resetIds, ...result} = await scope.db.runTransaction(async (tx) => {
      const [state, inscriptions] = await Promise.all([
        readCategory(tx, scope),
        tx.get(
          scope.db.collection(artifactsInscriptionsPath(scope.projectId))
            .where("tournamentId", "==", scope.tournamentId)
            .where("categoryId", "==", scope.categoryId),
        ),
      ]);
      const {config, groups, matches, builtStages} = state;
      const categoryTeamIds = [...confirmedTeamIds(inscriptions.docs)];
      const athleteIds = new Set([...groups.flatMap((group) => group.teamIds), ...categoryTeamIds]);
      const names = await loadKobAthleteNames(scope.db, scope.projectId, [...athleteIds]);
      const {finalists, third, fill, ...plan} = planFinal({
        config, groups, builtStages, matches, names, categoryTeamIds, partners, confirmedOrder,
      });

      const wasReset = writeFill(tx, scope, state, fill);
      writeCategoryOps(tx, scope, {
        kobFinal: {finalists, partners: plan.partners, third, builtAt: FieldValue.serverTimestamp()},
      });
      return {finalists, resetIds: wasReset ? [fill.matchId] : []};
    });
    await settleResetSlots(scope, resetIds);
    return result;
  });
});
