/** Rei/Rainha da Praia: a partida é um duelo comum, mas os lados mudam a cada rodada.
 *  `teamAId`/`teamBId` guardam uma chave de lado sintética (sem doc em `teams`), e o elenco
 *  real vive nos campos `kob*` do documento. Aqui mora a leitura desses campos.
 *
 *  "kob" é só nome de código: nunca aparece em tela. */

import { normalizeMatchType } from './koc';

export interface KobMatchState {
  /** 1 = classificatória, 2 = segunda fase, `null` = final. */
  stage: 1 | 2 | null;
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

/** Campos do `bracketConfig` que a geração do formato manda ao servidor. */
export interface KobBracketConfig {
  groupCount: number;
  groupSize: number;
  qualifiers: number;
  pointsPerWin: number;
}

const PLAYERS_PER_SIDE = 2;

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

function stageOf(raw: unknown): 1 | 2 | null {
  return raw === 1 || raw === 2 ? raw : null;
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

/** Nome da fase, sem grupo nem rodada (cabeçalho de coluna). */
export function kobPhaseLabel(state: KobMatchState): string {
  if (state.isFinal) return 'Final';
  return state.stage === 2 ? 'Segunda fase' : 'Classificatória';
}

export function kobRoundLabel(state: KobMatchState, round: number): string {
  const phase = kobPhaseLabel(state);
  if (state.isFinal) return phase;
  const group = state.stage !== 2 && state.groupId ? ` · Grupo ${state.groupId}` : '';
  return `${phase}${group} · Rodada ${round}`;
}

/** Ordem da fase na chave: classificatória, segunda fase, final. */
export function kobPhaseOrder(state: KobMatchState): number {
  if (state.isFinal) return 3;
  return state.stage === 2 ? 2 : 1;
}

/** "1º classificado / 4º classificado" — rótulo do lado enquanto a partida é vaga. */
export function kobSlotLabel(state: KobMatchState | null, side: 'A' | 'B'): string | null {
  return state?.slots ? state.slots[side].join(' / ') : null;
}

export interface KobErrorDetails {
  reason: string | null;
  /** `kob_cut_tie`: grupos de atletas empatados na linha de corte. */
  ties: string[][];
  /** `kob_cut_tie`: ordem que o servidor sugere confirmar. */
  proposed: string[];
}

/** Lê `error.details` das callables do formato, para a tela nunca depender do texto do erro. */
export function kobErrorDetails(error: unknown): KobErrorDetails {
  const details = recordOf(recordOf(error)['details']);
  const ties = details['ties'];
  return {
    reason: strOf(details['reason']) || null,
    ties: Array.isArray(ties) ? ties.map(idsOf).filter((tie) => tie.length > 0) : [],
    proposed: idsOf(details['proposed']),
  };
}
