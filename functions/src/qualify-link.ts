import {findCategoryIndex} from "./tournament-category-capacity";

/** Formato de chave das partidas do qualify. */
export const QUALIFY_BRACKET_FORMAT = "qualify_knockout";

export interface QualifyLink {
  qualifyCategoryId: string;
  mainCategoryId: string;
  spots: number;
  directSpots: number;
  /** Só o servidor grava. */
  promotedCount: number;
  /** Ids de inscrição do qualify que desistiram. Só o servidor grava. */
  withdrawn: string[];
  /** Só o servidor grava. */
  promoteAll: boolean;
}

interface ResolvedLink {
  link: QualifyLink;
  qualifyIndex: number;
  mainIndex: number;
}

function toInt(value: unknown): number {
  const n = Number(value);
  return Number.isFinite(n) ? Math.trunc(n) : 0;
}

/**
 * Vínculos válidos de `tournaments/{id}.qualify`, com o índice de cada categoria em `categories[]`.
 * A fonte da verdade é o mapa `qualify`, que vive fora de `categories[]` (o app regrava esse array
 * inteiro e apagaria qualquer campo extra). Casamento sempre por `findCategoryIndex`, porque
 * inscrição legada grava o nome no lugar do id.
 */
function resolveLinks(tournament: Record<string, unknown>): ResolvedLink[] {
  const raw = tournament.qualify;
  if (!raw || typeof raw !== "object" || Array.isArray(raw)) return [];
  const categories = Array.isArray(tournament.categories) ? tournament.categories : [];

  const candidates: ResolvedLink[] = [];
  for (const [rawKey, rawValue] of Object.entries(raw as Record<string, unknown>)) {
    if (!rawValue || typeof rawValue !== "object") continue;
    const v = rawValue as Record<string, unknown>;
    const qualifyCategoryId = rawKey.trim();
    const mainCategoryId = String(v.mainCategoryId ?? "").trim();
    const spots = toInt(v.spots);
    if (spots < 1) continue;

    const qualifyIndex = findCategoryIndex(categories, qualifyCategoryId);
    const mainIndex = findCategoryIndex(categories, mainCategoryId);
    if (qualifyIndex < 0 || mainIndex < 0 || qualifyIndex === mainIndex) continue;

    candidates.push({
      qualifyIndex,
      mainIndex,
      link: {
        qualifyCategoryId,
        mainCategoryId,
        spots,
        directSpots: Math.max(0, toInt(v.directSpots)),
        promotedCount: Math.max(0, toInt(v.promotedCount)),
        withdrawn: Array.isArray(v.withdrawn) ?
          v.withdrawn.map((id) => String(id)).filter((id) => id !== "") : [],
        promoteAll: v.promoteAll === true,
      },
    });
  }

  // Uma principal não pode ser, ela mesma, um qualify (sem cadeia).
  const qualifierIndexes = new Set(candidates.map((c) => c.qualifyIndex));
  const unchained = candidates.filter((c) => !qualifierIndexes.has(c.mainIndex));

  // Uma principal tem no máximo um qualify: vence a menor chave, não a ordem do mapa
  // (o portal aplica a mesma regra em `qualifyLinksFromRaw`).
  const byMain = new Map<number, ResolvedLink>();
  for (const c of unchained) {
    const current = byMain.get(c.mainIndex);
    if (!current || c.link.qualifyCategoryId < current.link.qualifyCategoryId) {
      byMain.set(c.mainIndex, c);
    }
  }
  return unchained.filter((c) => byMain.get(c.mainIndex) === c);
}

export function qualifyLinksOf(tournament: Record<string, unknown>): QualifyLink[] {
  return resolveLinks(tournament).map((r) => r.link);
}

function categoryIndexOf(tournament: Record<string, unknown>, categoryKey: string): number {
  return findCategoryIndex(
    Array.isArray(tournament.categories) ? tournament.categories : [],
    categoryKey,
  );
}

export function qualifyLinkOfQualifier(
  tournament: Record<string, unknown>,
  categoryKey: string,
): QualifyLink | null {
  const index = categoryIndexOf(tournament, categoryKey);
  if (index < 0) return null;
  return resolveLinks(tournament).find((r) => r.qualifyIndex === index)?.link ?? null;
}

export function qualifyLinkOfMain(
  tournament: Record<string, unknown>,
  categoryKey: string,
): QualifyLink | null {
  const index = categoryIndexOf(tournament, categoryKey);
  if (index < 0) return null;
  return resolveLinks(tournament).find((r) => r.mainIndex === index)?.link ?? null;
}

export function isQualifyCategory(
  tournament: Record<string, unknown>,
  categoryKey: string,
): boolean {
  return qualifyLinkOfQualifier(tournament, categoryKey) !== null;
}

/**
 * Patch do mapa `qualify` quando a chave do qualify é (re)gerada: o "classificar todos" e as
 * desistências da chave anterior deixam de valer.
 */
export function qualifyLinkRegenerationPatch(
  qualifyCategoryId: string,
): Record<string, {promoteAll: false; withdrawn: string[]}> {
  return {[qualifyCategoryId]: {promoteAll: false, withdrawn: []}};
}
