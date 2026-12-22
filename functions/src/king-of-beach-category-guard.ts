import {FieldValue, getFirestore} from "firebase-admin/firestore";
import * as logger from "firebase-functions/logger";
import {onDocumentUpdated} from "firebase-functions/v2/firestore";
import {KOB_BRACKET_FORMAT} from "./king-of-beach-builder";
import {
  KOB_MAX_GROUP,
  KOB_MIN_GROUP,
  kobScoringIssue,
  kobStagesIssue,
  resolveKobConfig,
} from "./king-of-beach-config";

/**
 * Proteção da categoria Rei/Rainha da Praia contra cliente antigo.
 *
 * O app da loja regrava `categories[]` inteiro ao salvar o torneio e troca
 * formato que não conhece por grupos + mata-mata, perdendo o `kobConfig`; a tela
 * de formato dele grava `categoryOps[catId].bracketFormatOverride` direto. O
 * formato é fixado na criação da categoria, então toda troca é estrago.
 */

const KOB_TEAM_SIZE = 1;
const KOB_DISPUTE_TYPE = "individual";
/** A conclusão da final troca o status: a chave segue publicada. */
const PUBLISHED_STATUSES: readonly unknown[] = ["published", "completed"];

type Data = Record<string, unknown>;

export interface KobCategoryRepair {
  /** Lista completa já reparada; `null` = `categories` está certo. */
  categories: unknown[] | null;
  /** Caminhos pontilhados de `categoryOps`; valor `null` = apagar o campo. */
  opsPatch: Record<string, unknown>;
}

function asData(raw: unknown): Data {
  return raw !== null && typeof raw === "object" && !Array.isArray(raw) ? (raw as Data) : {};
}

function categoryListOf(tournament: Data): unknown[] {
  return Array.isArray(tournament.categories) ? tournament.categories : [];
}

function categoryIdOf(category: unknown): string {
  return String(asData(category).id ?? "").trim();
}

function isIntegerBetween(value: unknown, min: number, max: number): boolean {
  return Number.isInteger(value) && Number(value) >= min && Number(value) <= max;
}

export function isValidKobConfig(raw: unknown): boolean {
  const {groupCount, groupSize, qualifiers, pointsPerWin} = asData(raw);
  const config = resolveKobConfig(undefined, {kobConfig: raw});
  return (
    isIntegerBetween(groupCount, 1, Number.MAX_SAFE_INTEGER) &&
    isIntegerBetween(groupSize, KOB_MIN_GROUP, KOB_MAX_GROUP) &&
    Number.isInteger(qualifiers) &&
    kobStagesIssue(config) === null &&
    kobScoringIssue(config) === null &&
    // Ausente vale o padrão na geração.
    (pointsPerWin === undefined || isIntegerBetween(pointsPerWin, 1, Number.MAX_SAFE_INTEGER))
  );
}

/** Categoria reparada, ou a mesma referência quando não há o que reparar. */
function repairCategory(before: Data, after: Data): Data {
  // Só restaura um `kobConfig` válido: devolver um inválido faria o gatilho
  // trocar um pelo outro sem parar.
  const restoreConfig = !isValidKobConfig(after.kobConfig) && isValidKobConfig(before.kobConfig);
  const isIntact =
    after.bracketFormat === KOB_BRACKET_FORMAT &&
    after.teamSize === KOB_TEAM_SIZE &&
    after.disputeType === KOB_DISPUTE_TYPE &&
    !restoreConfig;
  if (isIntact) return after;
  return {
    ...after,
    bracketFormat: KOB_BRACKET_FORMAT,
    teamSize: KOB_TEAM_SIZE,
    disputeType: KOB_DISPUTE_TYPE,
    ...(restoreConfig ? {kobConfig: before.kobConfig} : {}),
  };
}

function planOpsPatch(after: Data, categoryIds: readonly string[]): Record<string, unknown> {
  const allOps = asData(after.categoryOps);
  const entries = categoryIds.flatMap((id): Array<[string, unknown]> => {
    const ops = asData(allOps[id]);
    const override = ops.bracketFormatOverride;
    if (override === undefined || override === null || override === KOB_BRACKET_FORMAT) return [];
    const isPublished = PUBLISHED_STATUSES.includes(ops.bracketStatus);
    return [[`categoryOps.${id}.bracketFormatOverride`, isPublished ? KOB_BRACKET_FORMAT : null]];
  });
  return Object.fromEntries(entries);
}

/**
 * O que reescrever para que toda categoria que era Rei/Rainha e continua no
 * torneio siga Rei/Rainha, preservando as demais edições. `null` = nada.
 */
export function planKobCategoryRepair(before: Data, after: Data): KobCategoryRepair | null {
  const kobBefore = new Map(
    categoryListOf(before)
      .filter((category) => asData(category).bracketFormat === KOB_BRACKET_FORMAT)
      .map((category): [string, Data] => [categoryIdOf(category), asData(category)])
      .filter(([id]) => id.length > 0),
  );
  if (kobBefore.size === 0) return null;

  const current = categoryListOf(after);
  const repaired = current.map((category) => {
    const previous = kobBefore.get(categoryIdOf(category));
    return previous ? repairCategory(previous, asData(category)) : category;
  });
  const hasCategoryRepair = repaired.some((category, index) => category !== current[index]);
  const remainingIds = current.map(categoryIdOf).filter((id) => kobBefore.has(id));
  const opsPatch = planOpsPatch(after, remainingIds);

  if (!hasCategoryRepair && Object.keys(opsPatch).length === 0) return null;
  return {categories: hasCategoryRepair ? repaired : null, opsPatch};
}

function toUpdate(plan: KobCategoryRepair): Record<string, unknown> {
  const ops = Object.entries(plan.opsPatch).map(([path, value]) => [path, value ?? FieldValue.delete()]);
  return {
    ...(plan.categories ? {categories: plan.categories} : {}),
    ...Object.fromEntries(ops),
  };
}

function repairedIds(plan: KobCategoryRepair, current: Data): string[] {
  const before = categoryListOf(current);
  const fromCategories = (plan.categories ?? [])
    .filter((category, index) => category !== before[index])
    .map(categoryIdOf);
  const fromOps = Object.keys(plan.opsPatch).map((path) => path.split(".").slice(1, -1).join("."));
  return [...new Set([...fromCategories, ...fromOps])];
}

export const onTournamentUpdatedProtectKobCategory = onDocumentUpdated(
  "tournaments/{tournamentId}",
  async (event) => {
    const before = event.data?.before.data();
    const after = event.data?.after.data();
    if (!before || !after || !planKobCategoryRepair(before, after)) return;

    const {tournamentId} = event.params;
    const db = getFirestore();
    const ref = db.doc(`tournaments/${tournamentId}`);
    // Replaneja sobre o estado atual: `categories` é gravado inteiro, e o do
    // evento apagaria uma edição feita depois dele.
    const categoryIds = await db.runTransaction(async (tx) => {
      const current = (await tx.get(ref)).data();
      const plan = current ? planKobCategoryRepair(before, current) : null;
      if (!current || !plan) return [];
      tx.update(ref, toUpdate(plan));
      return repairedIds(plan, current);
    });
    if (categoryIds.length === 0) return;
    logger.warn("king-of-beach: categoria regravada por cliente antigo foi reparada", {
      tournamentId,
      categoryIds,
    });
  },
);
