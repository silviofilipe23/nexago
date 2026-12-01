import { DEFAULT_MAX_TILT_DEG, tiltFor } from './open-tilt';

describe('tiltFor', () => {
  it('não inclina com o ponteiro no centro', () => {
    expect(tiltFor(0.5, 0.5, DEFAULT_MAX_TILT_DEG)).toEqual({ x: 0, y: 0 });
  });

  it('chega à inclinação máxima nos cantos, na direção do ponteiro', () => {
    expect(tiltFor(0, 0, 7)).toEqual({ x: 7, y: -7 });
    expect(tiltFor(1, 1, 7)).toEqual({ x: -7, y: 7 });
  });

  it('respeita o máximo pedido por quem usa', () => {
    expect(tiltFor(1, 0, 3)).toEqual({ x: 3, y: 3 });
  });
});
