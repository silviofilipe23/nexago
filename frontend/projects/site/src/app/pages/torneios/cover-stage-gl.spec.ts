import { easeInOutCubic, parseCssColor } from './cover-stage-gl';

describe('palco WebGL do torneio — funções puras', () => {
  const fallback: [number, number, number] = [0, 0, 0];

  it('lê o laranja da marca em hex longo, curto e rgb', () => {
    expect(parseCssColor('#ff6a1a', fallback)).toEqual([1, 106 / 255, 26 / 255]);
    expect(parseCssColor(' #f60 ', fallback)).toEqual([1, 102 / 255, 0]);
    expect(parseCssColor('rgb(255 106 26)', fallback)).toEqual([1, 106 / 255, 26 / 255]);
    expect(parseCssColor('rgba(5, 5, 5, 0.5)', fallback)).toEqual([5 / 255, 5 / 255, 5 / 255]);
  });

  it('token vazio ou ilegível cai na cor reserva', () => {
    expect(parseCssColor('', [1, 0.5, 0])).toEqual([1, 0.5, 0]);
    expect(parseCssColor('var(--x)', [1, 0.5, 0])).toEqual([1, 0.5, 0]);
  });

  it('a transição começa em 0, termina em 1 e não passa disso', () => {
    expect(easeInOutCubic(-1)).toBe(0);
    expect(easeInOutCubic(0)).toBe(0);
    expect(easeInOutCubic(0.5)).toBe(0.5);
    expect(easeInOutCubic(1)).toBe(1);
    expect(easeInOutCubic(3)).toBe(1);
    expect(easeInOutCubic(-Infinity)).toBe(0);
  });
});
