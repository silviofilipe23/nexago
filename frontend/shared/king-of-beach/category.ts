/**
 * Rei/Rainha da Praia na categoria: o plano escolhido no cadastro (`kobConfig`) e o que o
 * servidor gravou em `categoryOps[cat]` ao gerar cada fase. Só leitura e tipos, para o portal
 * do atleta. O painel do organizador tem a própria cópia em `painel/data/kob-category.ts`:
 * mudou lá, muda aqui. Módulo puro.
 */

export const KING_OF_BEACH_FORMAT = 'king_of_beach';

export interface KobConfig {
  groupCount: number;
  groupSize: number;
  /** Quantos passam à segunda fase; 0 = sem segunda fase (os 2 primeiros vão à final). */
  qualifiers: number;
  pointsPerWin: number;
}

export const DEFAULT_KOB_CONFIG: Readonly<KobConfig> = { groupCount: 2, groupSize: 4, qualifiers: 4, pointsPerWin: 3 };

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

export interface KobCategoryOps {
  /** Config efetiva da geração; pode diferir do plano do cadastro. */
  config: KobConfig | null;
  groups: KobGroupRoster[];
  /** Classificados para a segunda fase, em ordem; `null` enquanto ela não foi gerada. */
  stage2Qualified: string[] | null;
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
  const read = (key: keyof KobConfig): number => {
    const value = data[key];
    return typeof value === 'number' && Number.isFinite(value) ? value : DEFAULT_KOB_CONFIG[key];
  };
  return {
    groupCount: read('groupCount'),
    groupSize: read('groupSize'),
    qualifiers: read('qualifiers'),
    pointsPerWin: read('pointsPerWin'),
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

/** `null` quando a categoria ainda não tem nada em `categoryOps`. */
export function kobCategoryOpsFrom(categoryOps: unknown, categoryId: string): KobCategoryOps | null {
  const entry = recordOf(recordOf(categoryOps)?.[categoryId]);
  if (!entry) return null;
  const qualified = idsOf(recordOf(entry['kobStage2'])?.['qualified']);
  return {
    config: kobConfigFromRaw(entry['bracketConfig']),
    groups: groupsFromRaw(entry['groupsPreview']),
    stage2Qualified: qualified.length > 0 ? qualified : null,
    final: finalFromRaw(entry['kobFinal']),
  };
}
