/**
 * Rei/Rainha da Praia: a partida é um duelo comum, mas os lados mudam a cada rodada.
 * `teamAId`/`teamBId` guardam uma chave de lado sintética (sem doc em `teams`), e o elenco
 * real vive nos campos `kob*` do documento. Aqui mora a leitura desses campos. Módulo puro.
 *
 * "kob" é só nome de código: nunca aparece em tela.
 */

import { KOB_MAX_LATER_STAGES, kobStageTitle } from './plan';

export interface KobMatchState {
  /** 1 = classificatória, 2 = segunda fase e assim por diante; `null` = final. */
  stage: number | null;
  /** Letra do grupo; fase com um grupo só depois da classificatória leva o número dela ("2"). */
  groupId: string;
  /** Ids solo dos dois atletas de cada lado; vazio enquanto a partida é vaga. */
  sideA: string[];
  sideB: string[];
  /** Quem folga nesta rodada. */
  sitsOut: string[];
  /** Rótulos de quem vai ocupar cada lado — só enquanto a partida é vaga. */
  slots: { A: [string, string]; B: [string, string] } | null;
  finalists: { A: string; B: string } | null;
  isFinal: boolean;
  /** Fase ainda não gerada: agendável, mas sem elenco e sem placar. */
  isPlaceholder: boolean;
}

const PLAYERS_PER_SIDE = 2;

/** Caixa baixa com `_` virando espaço — mesma normalização do backend. */
function normalizeMatchType(matchType: string): string {
  return (matchType ?? '').trim().toLowerCase().replace(/_/g, ' ');
}

export function isKingOfBeachMatchType(matchType: string): boolean {
  return normalizeMatchType(matchType).startsWith('kob ');
}

function strOf(raw: unknown): string {
  return typeof raw === 'string' ? raw.trim() : '';
}

function idsOf(raw: unknown): string[] {
  return Array.isArray(raw) ? raw.map(strOf).filter((id) => id.length > 0) : [];
}

function recordOf(raw: unknown): Record<string, unknown> {
  return raw && typeof raw === 'object' ? (raw as Record<string, unknown>) : {};
}

function pairOf(raw: unknown): [string, string] | null {
  const [first, second, ...rest] = idsOf(raw);
  return first && second && rest.length === 0 ? [first, second] : null;
}

function slotsOf(raw: unknown): KobMatchState['slots'] {
  const data = recordOf(raw);
  const A = pairOf(data['A']);
  const B = pairOf(data['B']);
  return A && B ? { A, B } : null;
}

function finalistsOf(raw: unknown): KobMatchState['finalists'] {
  const data = recordOf(raw);
  const A = strOf(data['A']);
  const B = strOf(data['B']);
  return A && B ? { A, B } : null;
}

function stageOf(raw: unknown): number | null {
  return typeof raw === 'number' && Number.isInteger(raw) && raw >= 1 ? raw : null;
}

/** `null` em toda partida que não é do Rei/Rainha da Praia. */
export function kobStateFrom(matchType: string, data: Record<string, unknown>): KobMatchState | null {
  if (!isKingOfBeachMatchType(matchType)) return null;
  const sideA = idsOf(data['kobSideA']);
  const sideB = idsOf(data['kobSideB']);
  return {
    stage: stageOf(data['kobStage']),
    groupId: strOf(data['kobGroupId']),
    sideA,
    sideB,
    sitsOut: idsOf(data['kobSitsOut']),
    slots: slotsOf(data['kobSlots']),
    finalists: finalistsOf(data['kobFinalists']),
    isFinal: normalizeMatchType(matchType) === 'kob final',
    isPlaceholder: sideA.length < PLAYERS_PER_SIDE || sideB.length < PLAYERS_PER_SIDE,
  };
}

/** Nome da fase, sem grupo nem rodada. */
export function kobPhaseLabel(state: Pick<KobMatchState, 'isFinal' | 'stage'>): string {
  if (state.isFinal) return 'Final';
  return kobStageTitle(state.stage ?? 1);
}

/** "Grupo A"; `null` no grupo único de uma fase, que não tem letra. */
export function kobGroupLabel(groupId: string): string | null {
  return groupId && !/^\d+$/.test(groupId) ? `Grupo ${groupId}` : null;
}

/** "Classificatória · Grupo A · Rodada 2", "Segunda fase · Rodada 3", "Final". */
export function kobRoundLabel(state: Pick<KobMatchState, 'isFinal' | 'stage' | 'groupId'>, round: number): string {
  const phase = kobPhaseLabel(state);
  if (state.isFinal) return phase;
  return [phase, kobGroupLabel(state.groupId), `Rodada ${round}`].filter(Boolean).join(' · ');
}

/** "Classificatória · Rodada 2": o selo do pôster não comporta fase, grupo e rodada juntos. Mesmo
 *  texto do pôster do app. */
export function kobPosterLabel(state: Pick<KobMatchState, 'isFinal' | 'stage'>, round: number): string {
  const phase = kobPhaseLabel(state);
  return state.isFinal ? phase : `${phase} · Rodada ${round}`;
}

/** Ordem da fase na chave: as de grupos pelo número, a final depois de todas. */
export function kobPhaseOrder(state: Pick<KobMatchState, 'isFinal' | 'stage'>): number {
  return state.isFinal ? KOB_MAX_LATER_STAGES + 2 : (state.stage ?? 1);
}

/** "1º classificado / 4º classificado": o rótulo do lado enquanto a partida é vaga. */
export function kobSlotLabel(state: Pick<KobMatchState, 'slots'> | null, side: 'A' | 'B'): string | null {
  return state?.slots ? state.slots[side].join(' / ') : null;
}

/** Os atletas de um lado; vazio enquanto a partida é vaga. */
export function kobSideIds(state: Pick<KobMatchState, 'sideA' | 'sideB'>, side: 'A' | 'B'): string[] {
  return side === 'A' ? state.sideA : state.sideB;
}

/** Em que lado o atleta joga esta partida. Vaga nunca é de ninguém. */
export function kobSideOfAthlete(
  state: Pick<KobMatchState, 'sideA' | 'sideB'>,
  athleteIds: ReadonlySet<string>,
): 'A' | 'B' | null {
  if (state.sideA.some((id) => athleteIds.has(id))) return 'A';
  if (state.sideB.some((id) => athleteIds.has(id))) return 'B';
  return null;
}
