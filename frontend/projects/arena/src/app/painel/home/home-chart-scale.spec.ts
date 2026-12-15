import { chartAxis, chartPoints } from './home-chart-scale';

describe('chartAxis (eixo Y do Início)', () => {
  it('arredonda o topo pra um passo "redondo" e divide em 3 faixas a partir do zero', () => {
    // Pico de R$ 410 → passo 150 → topo 450: as marcas do protótipo (450/300/150/0).
    expect(chartAxis([280, 410, 120], 50)).toEqual({ max: 450, ticks: [450, 300, 150, 0] });
  });

  it('nunca usa passo fracionado em contagem de reservas', () => {
    expect(chartAxis([1, 2, 0], 1)).toEqual({ max: 3, ticks: [3, 2, 1, 0] });
    expect(chartAxis([7, 11], 1)).toEqual({ max: 15, ticks: [15, 10, 5, 0] });
  });

  it('semana zerada ainda desenha um eixo com o passo mínimo', () => {
    expect(chartAxis([0, 0, 0], 50)).toEqual({ max: 150, ticks: [150, 100, 50, 0] });
    expect(chartAxis([], 1)).toEqual({ max: 3, ticks: [3, 2, 1, 0] });
  });

  it('o pico nunca passa do topo do eixo', () => {
    for (const peak of [1, 9, 49, 151, 999, 1234, 87654]) {
      expect(chartAxis([peak], 1).max).toBeGreaterThanOrEqual(peak);
    }
  });
});

describe('chartPoints', () => {
  it('centraliza cada ponto na sua coluna do eixo X e mede y em % a partir do topo', () => {
    const pts = chartPoints([0, 50, 100], 100);
    expect(pts.map((p) => +p.x.toFixed(2))).toEqual([16.67, 50, 83.33]);
    expect(pts.map((p) => p.y)).toEqual([100, 50, 0]);
  });

  it('eixo de topo zero não gera NaN', () => {
    expect(chartPoints([0], 0)).toEqual([{ x: 50, y: 100 }]);
  });
});
