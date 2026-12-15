/** Escala do gráfico "Desempenho da operação": eixo Y sempre começa no zero e tem 3 faixas
 *  iguais com passo "redondo" (1, 2, 5 × 10ⁿ), como no layout de referência (R$ 450/300/150/0). */

export interface ChartAxis {
  max: number;
  /** Do topo pra base, já incluindo o zero. */
  ticks: number[];
}

export interface ChartPoint {
  /** % da largura: centro da coluna do dia, alinhado com o rótulo do eixo X. */
  x: number;
  /** % da altura a partir do topo. */
  y: number;
}

const AXIS_BANDS = 3;
const NICE_FACTORS = [1, 1.5, 2, 2.5, 5, 10] as const;

function niceStep(raw: number): number {
  const magnitude = 10 ** Math.floor(Math.log10(raw));
  const factor = NICE_FACTORS.find((f) => f * magnitude >= raw) ?? 10;
  // Corta o ruído de ponto flutuante (0.1 × 3 ≠ 0.3) antes de qualquer arredondamento.
  return Math.round(factor * magnitude * 1e6) / 1e6;
}

/** `minStep` ≥ 1 também diz que o eixo é inteiro (contagem): passo 1,5 vira 2. */
export function chartAxis(values: readonly number[], minStep: number): ChartAxis {
  const peak = Math.max(0, ...values);
  const nice = peak > 0 ? niceStep(peak / AXIS_BANDS) : minStep;
  const step = Math.max(minStep, minStep >= 1 ? Math.ceil(nice) : nice);
  const max = step * AXIS_BANDS;
  const ticks = Array.from({ length: AXIS_BANDS + 1 }, (_, i) => max - i * step);
  return { max, ticks };
}

export function chartPoints(values: readonly number[], max: number): ChartPoint[] {
  const n = values.length;
  return values.map((v, i) => ({
    x: ((i + 0.5) / n) * 100,
    y: max > 0 ? 100 - (v / max) * 100 : 100,
  }));
}
