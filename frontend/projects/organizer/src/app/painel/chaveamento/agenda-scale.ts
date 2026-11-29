/** Escala da linha do tempo da grade de agendamento.
 *
 *  A altura do card é SEMPRE a duração real da partida, medida no eixo, e o card é sempre
 *  o card inteiro — horário, as duas equipes e a meta, sem versão compacta. Quem se ajusta
 *  pra isso caber é a escala do eixo, e ela muda no TRECHO EXATO da partida: do início ao
 *  fim reais dela o eixo amplia o bastante pra ela ter a altura que o card DELA pede
 *  (medida na tela — nome que quebra em mais linhas pede mais). Não há duração pequena
 *  demais: jogo de 20 segundos também ganha o card inteiro, e custa só a altura dele. O resto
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

export interface AgendaSpan {
  startMin: number;
  durMin: number;
  /** Altura que o conteúdo do card pede, medida na tela; sem medida vale `FULL_CARD_PX`. */
  minPx?: number;
}

/** O eixo em trechos de escala constante: `ys[i]` é a posição (px) do minuto `mins[i]`.
 *  O primeiro ponto é o início do eixo (y = 0) e o último é o fim (altura total). */
export interface AgendaScale {
  readonly mins: readonly number[];
  readonly ys: readonly number[];
}

/** Monta a escala do eixo, que começa em `axisStartMin` e cobre `minuteCount` minutos.
 *
 *  Cada partida pede a escala em que ELA alcança o card inteiro, e o eixo é cortado no
 *  início e no fim de cada uma. Cada trecho fica com o maior pedido entre as partidas que
 *  passam por ele. Como todo trecho da partida fica pelo menos na escala que ela pediu, a
 *  soma — a altura do card — nunca fica abaixo do que o conteúdo dela precisa. */
export function agendaScale(blocks: readonly AgendaSpan[], axisStartMin: number, minuteCount: number): AgendaScale {
  const axisEndMin = axisStartMin + Math.max(0, minuteCount);
  const asks: { from: number; to: number; rate: number }[] = [];
  for (const block of blocks) {
    if (!Number.isFinite(block.startMin) || !Number.isFinite(block.durMin) || block.durMin <= 0) continue;
    const rate = ((block.minPx ?? FULL_CARD_PX) + BLOCK_GAP_PX) / block.durMin;
    if (rate <= BASE_PX_PER_MIN) continue;
    const from = Math.max(axisStartMin, block.startMin);
    const to = Math.min(axisEndMin, block.startMin + block.durMin);
    if (to > from) asks.push({ from, to, rate });
  }
  const mins = [...new Set([axisStartMin, axisEndMin, ...asks.flatMap((ask) => [ask.from, ask.to])])].sort((a, b) => a - b);
  const ys = [0];
  for (let i = 1; i < mins.length; i++) {
    const from = mins[i - 1]!;
    const to = mins[i]!;
    let rate = BASE_PX_PER_MIN;
    for (const ask of asks) if (ask.from <= from && ask.to >= to && ask.rate > rate) rate = ask.rate;
    ys.push(ys[i - 1]! + (to - from) * rate);
  }
  return { mins, ys };
}

/** Último índice de `values` (crescente) que não passa de `target`, limitado ao penúltimo. */
function segmentIndex(values: readonly number[], target: number): number {
  let low = 0;
  let high = values.length - 2;
  while (low < high) {
    const mid = (low + high + 1) >> 1;
    if (values[mid]! <= target) low = mid;
    else high = mid - 1;
  }
  return low;
}

/** Posição (px) de um minuto no eixo. Fora do trecho desenhado segue na escala base. */
export function minuteToY(min: number, scale: AgendaScale): number {
  const { mins, ys } = scale;
  const last = mins.length - 1;
  if (min <= mins[0]! || last <= 0) return (min - mins[0]!) * BASE_PX_PER_MIN;
  if (min >= mins[last]!) return ys[last]! + (min - mins[last]!) * BASE_PX_PER_MIN;
  const i = segmentIndex(mins, min);
  return ys[i]! + ((min - mins[i]!) * (ys[i + 1]! - ys[i]!)) / (mins[i + 1]! - mins[i]!);
}

/** Inverso de `minuteToY` — o minuto que está numa posição do eixo. */
export function yToMinute(y: number, scale: AgendaScale): number {
  const { mins, ys } = scale;
  const last = mins.length - 1;
  if (y <= 0 || last <= 0) return mins[0]! + y / BASE_PX_PER_MIN;
  if (y >= ys[last]!) return mins[last]! + (y - ys[last]!) / BASE_PX_PER_MIN;
  const i = segmentIndex(ys, y);
  return mins[i]! + ((y - ys[i]!) * (mins[i + 1]! - mins[i]!)) / (ys[i + 1]! - ys[i]!);
}

/** Altura desenhada do card: do início ao fim reais no eixo, sem piso. */
export function blockHeightPx(block: AgendaSpan, scale: AgendaScale): number {
  const span = minuteToY(block.startMin + block.durMin, scale) - minuteToY(block.startMin, scale);
  // Centésimo de px: a soma em ponto flutuante devolve 87,99999 onde o certo é 88.
  return Math.max(0, Math.round((span - BLOCK_GAP_PX) * 100) / 100);
}
