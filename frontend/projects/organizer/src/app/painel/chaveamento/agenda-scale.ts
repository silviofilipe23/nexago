/** Escala da linha do tempo da grade de agendamento.
 *
 *  A altura do card é SEMPRE a duração real da partida. Quem se ajusta pra o card curto
 *  continuar legível é a escala do eixo (px por minuto), nunca o card: uma altura mínima
 *  por card distorce a proporção e empurra o card pra cima do jogo seguinte da quadra. */

/** Minutos de um slot clicável da grade. */
export const AGENDA_SLOT_MIN = 30;
/** Altura do slot de 30min sem zoom — a escala nunca fica abaixo disso. */
export const BASE_SLOT_PX = 112;
/** Teto do zoom: acima disso a jornada vira rolagem sem fim. Partida mais curta que o
 *  teto alcança cai nas densidades `row`/`line`, ainda na altura real. */
export const MAX_SLOT_PX = 300;
/** Respiro entre um card e a linha/cartão de baixo. */
export const BLOCK_GAP_PX = 3;

/** O que o card consegue mostrar na altura que tem. */
export type AgendaDensity = 'full' | 'compact' | 'row' | 'line';

/** Altura mínima (px) de cada densidade:
 *  full — horário, as duas equipes (nome em até 2 linhas) e a meta;
 *  compact — horário e as duas equipes, uma linha cada;
 *  row — horário e as duas equipes lado a lado;
 *  line — tudo numa linha só. */
const FULL_MIN_PX = 92;
const COMPACT_MIN_PX = 72;
const ROW_MIN_PX = 44;

/** Altura do slot de 30min pra que a partida MAIS CURTA desenhada caiba em `compact`. */
export function slotHeightPx(durationsMin: readonly number[]): number {
  const shortest = Math.min(...durationsMin.filter((d) => Number.isFinite(d) && d > 0));
  if (!Number.isFinite(shortest)) return BASE_SLOT_PX;
  const needed = Math.ceil(((COMPACT_MIN_PX + BLOCK_GAP_PX) / shortest) * AGENDA_SLOT_MIN);
  return Math.min(MAX_SLOT_PX, Math.max(BASE_SLOT_PX, needed));
}

/** Altura desenhada do card — proporcional à duração, sem piso. */
export function blockHeightPx(durMin: number, slotPx: number): number {
  return Math.max(0, (durMin / AGENDA_SLOT_MIN) * slotPx - BLOCK_GAP_PX);
}

export function blockDensity(heightPx: number): AgendaDensity {
  if (heightPx >= FULL_MIN_PX) return 'full';
  if (heightPx >= COMPACT_MIN_PX) return 'compact';
  if (heightPx >= ROW_MIN_PX) return 'row';
  return 'line';
}
