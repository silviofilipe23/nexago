import { JOURNEY, journeyState, progressOfStop } from './open-journey';

describe('open-journey', () => {
  const stops = JOURNEY.length;

  it('começa parado no hero e termina parado na última parada', () => {
    expect(journeyState(0, stops)).toEqual(jasmine.objectContaining({ from: 0, blend: 0, active: 0, focus: 1 }));
    const end = journeyState(1, stops);
    expect(end.to).toBe(stops - 1);
    expect(end.blend).toBe(1);
    expect(end.active).toBe(stops - 1);
    expect(end.focus).toBe(1);
  });

  it('fica parado em cada parada: no centro dela a viagem não começou e a legenda está inteira', () => {
    for (let index = 1; index < stops - 1; index++) {
      const state = journeyState(progressOfStop(index, stops), stops);
      expect(state.active).toBe(index);
      expect(state.blend).toBe(0);
      expect(state.focus).toBe(1);
    }
  });

  it('esconde a legenda no meio da viagem entre duas paradas', () => {
    const middle = (progressOfStop(3, stops) + progressOfStop(4, stops)) / 2;
    const state = journeyState(middle - 0.0001, stops);
    expect(state.from).toBe(3);
    expect(state.to).toBe(4);
    expect(state.blend).toBeCloseTo(0.5, 1);
    expect(state.focus).toBe(0);
  });

  it('não sai do intervalo com rolagem fora de 0 a 1', () => {
    expect(journeyState(-2, stops).from).toBe(0);
    expect(journeyState(5, stops).to).toBe(stops - 1);
  });

  it('tem texto em toda parada depois do hero e identificadores únicos', () => {
    const ids = new Set(JOURNEY.map((stop) => stop.id));
    expect(ids.size).toBe(stops);
    for (const stop of JOURNEY.slice(1)) {
      expect(stop.tag.length).toBeGreaterThan(0);
      expect(stop.title.length).toBeGreaterThan(0);
      expect(stop.text.length).toBeGreaterThan(0);
    }
  });

  it('passa pelos lugares do roteiro na ordem pedida', () => {
    expect(JOURNEY.map((stop) => stop.id)).toEqual(['saque', 'quadra', 'anatomia', 'atletas', 'arbitro', 'tempo', 'frutas', 'acai', 'premios', 'show', 'brindes']);
  });
});
