/** Escala da linha do tempo da grade de agendamento.
 *
 *  A altura do card é SEMPRE a duração real da partida, medida no eixo. Quem se ajusta pra
 *  o card curto continuar legível é a escala do eixo — e ela é POR TRECHO: cada slot de
 *  30min tem a própria altura. Só o slot onde há partida curta amplia; o resto da jornada
 *  fica na altura base, então o dia não estica inteiro por causa de um jogo de 9 minutos.
 *  O eixo é um só pra todas as quadras: cards lado a lado na mesma hora seguem comparáveis. */

/** Minutos de um slot clicável da grade. */
export const AGENDA_SLOT_MIN = 30;
/** Altura do slot de 30min sem ampliação — nenhum slot fica abaixo disso. */
export const BASE_SLOT_PX = 112;
/** Teto da ampliação de um slot. Partida mais curta que o teto alcança cai nas densidades
 *  `row`/`line`, ainda na altura real. */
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

export interface AgendaSpan {
  startMin: number;
  durMin: number;
}

/** Altura de cada slot de 30min do eixo, do primeiro (`axisStartMin`) em diante.
 *
 *  Cada partida pede a altura de slot em que ELA cabe em `compact`; o slot fica com o maior
 *  pedido entre as partidas que passam por ele. Partida que atravessa dois slots pede o
 *  mesmo aos dois, então a soma dos pedaços nunca fica abaixo do que ela precisa. */
export function slotHeights(blocks: readonly AgendaSpan[], axisStartMin: number, slotCount: number): number[] {
  const heights = Array.from({ length: Math.max(0, slotCount) }, () => BASE_SLOT_PX);
  for (const block of blocks) {
    if (!Number.isFinite(block.durMin) || block.durMin <= 0) continue;
    const needed = Math.ceil(((COMPACT_MIN_PX + BLOCK_GAP_PX) * AGENDA_SLOT_MIN) / block.durMin);
    const height = Math.min(MAX_SLOT_PX, needed);
    if (height <= BASE_SLOT_PX) continue;
    const first = Math.max(0, Math.floor((block.startMin - axisStartMin) / AGENDA_SLOT_MIN));
    const last = Math.min(heights.length - 1, Math.ceil((block.startMin + block.durMin - axisStartMin) / AGENDA_SLOT_MIN) - 1);
    for (let i = first; i <= last; i++) heights[i] = Math.max(heights[i]!, height);
  }
  return heights;
}

/** Topo de cada slot: `tops[i]` é onde o slot `i` começa; o último item é a altura total. */
export function slotTops(heights: readonly number[]): number[] {
  const tops = [0];
  for (const height of heights) tops.push(tops[tops.length - 1]! + height);
  return tops;
}

/** Posição (px) de um minuto no eixo. Fora dos slots desenhados segue na escala base. */
export function minuteToY(min: number, axisStartMin: number, tops: readonly number[]): number {
  const slots = tops.length - 1;
  const offset = (min - axisStartMin) / AGENDA_SLOT_MIN;
  if (offset <= 0 || slots <= 0) return offset * BASE_SLOT_PX;
  if (offset >= slots) return tops[slots]! + (offset - slots) * BASE_SLOT_PX;
  const index = Math.floor(offset);
  return tops[index]! + (offset - index) * (tops[index + 1]! - tops[index]!);
}

/** Inverso de `minuteToY` — o minuto que está numa posição do eixo. */
export function yToMinute(y: number, axisStartMin: number, tops: readonly number[]): number {
  const slots = tops.length - 1;
  if (y <= 0 || slots <= 0) return axisStartMin + (y / BASE_SLOT_PX) * AGENDA_SLOT_MIN;
  if (y >= tops[slots]!) return axisStartMin + (slots + (y - tops[slots]!) / BASE_SLOT_PX) * AGENDA_SLOT_MIN;
  let index = 0;
  while (tops[index + 1]! <= y) index++;
  return axisStartMin + (index + (y - tops[index]!) / (tops[index + 1]! - tops[index]!)) * AGENDA_SLOT_MIN;
}

/** Altura desenhada do card: do início ao fim reais no eixo, sem piso. */
export function blockHeightPx(block: AgendaSpan, axisStartMin: number, tops: readonly number[]): number {
  const span = minuteToY(block.startMin + block.durMin, axisStartMin, tops) - minuteToY(block.startMin, axisStartMin, tops);
  // Centésimo de px: a conta em ponto flutuante devolve 71,99999 onde o certo é 72, e o
  // card cairia uma densidade abaixo da que a escala reservou pra ele.
  return Math.max(0, Math.round((span - BLOCK_GAP_PX) * 100) / 100);
}

export function blockDensity(heightPx: number): AgendaDensity {
  if (heightPx >= FULL_MIN_PX) return 'full';
  if (heightPx >= COMPACT_MIN_PX) return 'compact';
  if (heightPx >= ROW_MIN_PX) return 'row';
  return 'line';
}
