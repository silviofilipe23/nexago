/** Escala da linha do tempo da grade de agendamento.
 *
 *  A altura do card é SEMPRE a duração real da partida, medida no eixo, e o card é sempre
 *  o card inteiro — horário, as duas equipes e a meta, sem versão compacta. Quem se ajusta
 *  pra isso caber é a escala do eixo, e ela é POR MINUTO: só os minutos em que uma partida
 *  curta está em quadra ampliam, o bastante pra ela ter a altura que o card DELA pede
 *  (medida na tela — nome que quebra em mais linhas pede mais). O resto
 *  da jornada fica na escala base, então o dia não estica por causa de um jogo de 9 minutos.
 *  O eixo é um só pra todas as quadras: cards lado a lado na mesma hora seguem comparáveis. */

/** Minutos de um slot clicável da grade. */
export const AGENDA_SLOT_MIN = 30;
/** Altura do slot de 30min sem ampliação — nenhum slot fica abaixo disso. */
export const BASE_SLOT_PX = 112;
/** Respiro entre um card e a linha/cartão de baixo. */
export const BLOCK_GAP_PX = 3;
/** Altura do card inteiro com cada equipe em uma linha — vale até a tela medir o card
 *  de verdade (`minPx`). */
export const FULL_CARD_PX = 88;

/** Escala base, em px por minuto. */
const BASE_PX_PER_MIN = BASE_SLOT_PX / AGENDA_SLOT_MIN;
/** Partida com menos de 1min (acabou de ir ao vivo) pede a escala de 1min: sem isso os
 *  primeiros segundos esticariam o eixo em milhares de px pra logo encolher de volta. */
const MIN_SCALED_DUR_MIN = 1;

export interface AgendaSpan {
  startMin: number;
  durMin: number;
  /** Altura que o conteúdo do card pede, medida na tela; sem medida vale `FULL_CARD_PX`. */
  minPx?: number;
}

/** Altura (px) de cada minuto do eixo, do primeiro (`axisStartMin`) em diante.
 *
 *  Cada partida pede a escala em que ELA alcança o card inteiro; o minuto fica com o maior
 *  pedido entre as partidas que passam por ele. Como todos os minutos da partida ficam pelo
 *  menos na escala que ela pediu, a soma nunca fica abaixo do que ela precisa. */
export function minuteHeights(blocks: readonly AgendaSpan[], axisStartMin: number, minuteCount: number): number[] {
  const heights = Array.from({ length: Math.max(0, minuteCount) }, () => BASE_PX_PER_MIN);
  for (const block of blocks) {
    if (!Number.isFinite(block.durMin) || block.durMin <= 0) continue;
    const rate = ((block.minPx ?? FULL_CARD_PX) + BLOCK_GAP_PX) / Math.max(block.durMin, MIN_SCALED_DUR_MIN);
    if (rate <= BASE_PX_PER_MIN) continue;
    const first = Math.max(0, Math.floor(block.startMin - axisStartMin));
    const last = Math.min(heights.length - 1, Math.ceil(block.startMin + block.durMin - axisStartMin) - 1);
    for (let i = first; i <= last; i++) heights[i] = Math.max(heights[i]!, rate);
  }
  return heights;
}

/** Topo de cada minuto: `tops[i]` é onde o minuto `i` começa; o último item é a altura total. */
export function minuteTops(heights: readonly number[]): number[] {
  const tops = [0];
  for (const height of heights) tops.push(tops[tops.length - 1]! + height);
  return tops;
}

/** Posição (px) de um minuto no eixo. Fora do trecho desenhado segue na escala base. */
export function minuteToY(min: number, axisStartMin: number, tops: readonly number[]): number {
  const count = tops.length - 1;
  const offset = min - axisStartMin;
  if (offset <= 0 || count <= 0) return offset * BASE_PX_PER_MIN;
  if (offset >= count) return tops[count]! + (offset - count) * BASE_PX_PER_MIN;
  const index = Math.floor(offset);
  return tops[index]! + (offset - index) * (tops[index + 1]! - tops[index]!);
}

/** Inverso de `minuteToY` — o minuto que está numa posição do eixo. */
export function yToMinute(y: number, axisStartMin: number, tops: readonly number[]): number {
  const count = tops.length - 1;
  if (y <= 0 || count <= 0) return axisStartMin + y / BASE_PX_PER_MIN;
  if (y >= tops[count]!) return axisStartMin + count + (y - tops[count]!) / BASE_PX_PER_MIN;
  let low = 0;
  let high = count - 1;
  while (low < high) {
    const mid = (low + high + 1) >> 1;
    if (tops[mid]! <= y) low = mid;
    else high = mid - 1;
  }
  return axisStartMin + low + (y - tops[low]!) / (tops[low + 1]! - tops[low]!);
}

/** Altura desenhada do card: do início ao fim reais no eixo, sem piso. */
export function blockHeightPx(block: AgendaSpan, axisStartMin: number, tops: readonly number[]): number {
  const span = minuteToY(block.startMin + block.durMin, axisStartMin, tops) - minuteToY(block.startMin, axisStartMin, tops);
  // Centésimo de px: a soma em ponto flutuante devolve 87,99999 onde o certo é 88.
  return Math.max(0, Math.round((span - BLOCK_GAP_PX) * 100) / 100);
}
