import type { OrganizerTournament } from './tournament.model';

/** Formato de chave das partidas do qualify (mesmo valor do servidor). */
export const QUALIFY_BRACKET_FORMAT = 'qualify_knockout';

/** Vínculo qualify → principal, lido de `tournaments/{id}.qualify[<qualifyCategoryId>]`.
 *  `promotedCount` só o servidor grava; o portal nunca o envia. */
export interface QualifyLink {
  qualifyCategoryId: string;
  mainCategoryId: string;
  spots: number;
  directSpots: number;
  promotedCount: number;
}

function toInt(value: unknown): number {
  const n = Number(value);
  return Number.isFinite(n) ? Math.trunc(n) : 0;
}

/**
 * Vínculos válidos do mapa `qualify`, mesmas regras de `functions/src/qualify-link.ts`: órfão
 * (categoria fora de `categories[]`), `spots < 1`, qualify = principal e principal que é ela
 * mesma um qualify ficam de fora; dois na mesma principal, fica o de menor chave. Casamento só
 * por id canônico (`categoryIds`).
 */
export function qualifyLinksFromRaw(raw: unknown, categoryIds: readonly string[]): QualifyLink[] {
  if (!raw || typeof raw !== 'object' || Array.isArray(raw)) return [];
  const known = new Set(categoryIds);

  const candidates: QualifyLink[] = [];
  for (const [rawKey, rawValue] of Object.entries(raw as Record<string, unknown>)) {
    if (!rawValue || typeof rawValue !== 'object') continue;
    const v = rawValue as Record<string, unknown>;
    const qualifyCategoryId = rawKey.trim();
    const mainCategoryId = String(v['mainCategoryId'] ?? '').trim();
    const spots = toInt(v['spots']);
    if (spots < 1) continue;
    if (!known.has(qualifyCategoryId) || !known.has(mainCategoryId)) continue;
    if (qualifyCategoryId === mainCategoryId) continue;
    candidates.push({
      qualifyCategoryId,
      mainCategoryId,
      spots,
      directSpots: Math.max(0, toInt(v['directSpots'])),
      promotedCount: Math.max(0, toInt(v['promotedCount'])),
    });
  }

  // Uma principal não pode ser, ela mesma, um qualify (sem cadeia).
  const qualifierIds = new Set(candidates.map((c) => c.qualifyCategoryId));
  const unchained = candidates.filter((c) => !qualifierIds.has(c.mainCategoryId));

  // Uma principal tem no máximo um qualify: vence a menor chave, não a ordem do mapa
  // (mesma regra do servidor).
  const byMain = new Map<string, QualifyLink>();
  for (const c of unchained) {
    const current = byMain.get(c.mainCategoryId);
    if (!current || c.qualifyCategoryId < current.qualifyCategoryId) byMain.set(c.mainCategoryId, c);
  }
  return unchained.filter((c) => byMain.get(c.mainCategoryId) === c);
}

export function qualifyLinkOfQualifier(
  t: Pick<OrganizerTournament, 'qualifyLinks'>,
  categoryId: string,
): QualifyLink | null {
  return t.qualifyLinks.find((l) => l.qualifyCategoryId === categoryId) ?? null;
}

export function qualifyLinkOfMain(
  t: Pick<OrganizerTournament, 'qualifyLinks'>,
  categoryId: string,
): QualifyLink | null {
  return t.qualifyLinks.find((l) => l.mainCategoryId === categoryId) ?? null;
}
