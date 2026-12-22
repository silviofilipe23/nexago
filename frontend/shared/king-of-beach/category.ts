/**
 * Rei/Rainha da Praia na categoria: o plano escolhido no cadastro (`kobConfig`) e o que o
 * servidor gravou em `categoryOps[cat]` ao gerar cada fase. Só leitura e tipos. Módulo puro.
 */

import { KOB_MAX_LATER_STAGES, kobPlanFromRaw, type KobConfig } from './plan';

export const KING_OF_BEACH_FORMAT = 'king_of_beach';

export const DEFAULT_KOB_CONFIG: Readonly<Required<Pick<KobConfig, 'groupCount' | 'groupSize' | 'qualifiers' | 'pointsPerWin'>>> = { groupCount: 2, groupSize: 4, qualifiers: 4, pointsPerWin: 3 };

export interface KobGroupRoster {
  id: string;
  teamIds: string[];
}

/** Retrato da final montada (`categoryOps[cat].kobFinal`). Ids solo dos atletas. */
export interface KobFinalSnapshot {
  finalists: [string, string];
  /** Na ordem dos finalistas: [do 1º, do 2º]. */
  partners: [string, string];
  third: string | null;
}

/** Retrato de uma fase já montada (`categoryOps[cat].kobStage2` a `kobStage5`). */
export interface KobBuiltStage {
  /** 2 em diante. */
  stage: number;
  /** Quem entrou na fase, na ordem do corte da anterior. */
  qualified: string[];
  groups: KobGroupRoster[];
}

export interface KobCategoryOps {
  /** Config efetiva da geração; pode diferir do plano do cadastro. */
  config: KobConfig | null;
  groups: KobGroupRoster[];
  /** As fases depois da classificatória que já foram montadas, em ordem. */
  builtStages: KobBuiltStage[];
  final: KobFinalSnapshot | null;
}

/** Aceita o formato como o cadastro grava e as variações de caixa/separador de leituras antigas. */
export function isKingOfBeachFormat(bracketFormat: string | null | undefined): boolean {
  const normalized = (bracketFormat ?? '').trim().toLowerCase().replace(/[\s-]+/g, '_');
  return normalized === KING_OF_BEACH_FORMAT;
}

function recordOf(raw: unknown): Record<string, unknown> | null {
  return raw && typeof raw === 'object' && !Array.isArray(raw) ? (raw as Record<string, unknown>) : null;
}

function idOf(raw: unknown): string {
  return typeof raw === 'string' ? raw.trim() : '';
}

function idsOf(raw: unknown): string[] {
  return Array.isArray(raw) ? raw.map(idOf).filter((id) => id.length > 0) : [];
}

function pairOf(raw: unknown): [string, string] | null {
  const ids = idsOf(raw);
  return ids.length === 2 ? [ids[0]!, ids[1]!] : null;
}

/** `null` sem config gravada; campo que falta cai no padrão do formato. */
export function kobConfigFromRaw(raw: unknown): KobConfig | null {
  const data = recordOf(raw);
  if (!data) return null;
  const read = (key: keyof typeof DEFAULT_KOB_CONFIG): number => {
    const value = data[key];
    return typeof value === 'number' && Number.isFinite(value) ? value : DEFAULT_KOB_CONFIG[key];
  };
  return {
    groupCount: read('groupCount'),
    groupSize: read('groupSize'),
    qualifiers: read('qualifiers'),
    pointsPerWin: read('pointsPerWin'),
    ...kobPlanFromRaw(data),
  };
}

function groupsFromRaw(raw: unknown): KobGroupRoster[] {
  if (!Array.isArray(raw)) return [];
  return raw
    .map((entry) => ({ id: idOf(recordOf(entry)?.['id']), teamIds: idsOf(recordOf(entry)?.['teamIds']) }))
    .filter((group) => group.id.length > 0 && group.teamIds.length > 0);
}

function finalFromRaw(raw: unknown): KobFinalSnapshot | null {
  const data = recordOf(raw);
  const finalists = pairOf(data?.['finalists']);
  const partners = pairOf(data?.['partners']);
  if (!finalists || !partners) return null;
  return { finalists, partners, third: idOf(data?.['third']) || null };
}

/** Retrato gravado antes de existir mais de um grupo por fase traz só a lista: um grupo único. */
function builtStageFromRaw(raw: unknown, stage: number): KobBuiltStage[] {
  const data = recordOf(raw);
  const qualified = idsOf(data?.['qualified']);
  if (qualified.length === 0) return [];
  const groups = groupsFromRaw(data?.['groups']);
  return [{ stage, qualified, groups: groups.length > 0 ? groups : [{ id: String(stage), teamIds: qualified }] }];
}

/** `null` quando a categoria ainda não tem nada em `categoryOps`. */
export function kobCategoryOpsFrom(categoryOps: unknown, categoryId: string): KobCategoryOps | null {
  const entry = recordOf(recordOf(categoryOps)?.[categoryId]);
  if (!entry) return null;
  const laterStages = Array.from({ length: KOB_MAX_LATER_STAGES }, (_, i) => i + 2);
  return {
    config: kobConfigFromRaw(entry['bracketConfig']),
    groups: groupsFromRaw(entry['groupsPreview']),
    builtStages: laterStages.flatMap((stage) => builtStageFromRaw(entry[`kobStage${stage}`], stage)),
    final: finalFromRaw(entry['kobFinal']),
  };
}
