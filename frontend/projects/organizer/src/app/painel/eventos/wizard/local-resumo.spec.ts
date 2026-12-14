import { emptyTournamentDraft, type TournamentCreateDraft } from '../../data/tournament-create.model';
import { locationSummary, periodLabel } from './local-resumo';

function draft(patch: Partial<TournamentCreateDraft> = {}): TournamentCreateDraft {
  return { ...emptyTournamentDraft(), ...patch };
}

describe('periodLabel', () => {
  it('sem início, o período fica a definir', () => {
    expect(periodLabel(null, new Date(2027, 0, 24))).toBe('A definir');
  });

  it('mesmo dia (ou sem fim) mostra uma data só, com ano', () => {
    expect(periodLabel(new Date(2027, 0, 23), new Date(2027, 0, 23, 22))).toBe('23/01/2027');
    expect(periodLabel(new Date(2027, 0, 23), null)).toBe('23/01/2027');
  });

  it('mesmo ano: o ano aparece só no fim', () => {
    expect(periodLabel(new Date(2027, 0, 23), new Date(2027, 0, 24))).toBe('23/01 → 24/01/2027');
  });

  it('virada de ano: as duas pontas levam o ano', () => {
    expect(periodLabel(new Date(2026, 11, 30), new Date(2027, 0, 2))).toBe('30/12/2026 → 02/01/2027');
  });
});

describe('locationSummary', () => {
  it('resume arena, cidade, quadras, período e abertura dos jogos', () => {
    const s = locationSummary(
      draft({
        locationName: '  Vegeton Beach Club ',
        city: 'Aparecida de Goiânia',
        state: 'GO',
        courtsCount: 4,
        startAt: new Date(2027, 0, 23),
        endAt: new Date(2027, 0, 24),
        firstMatchAt: new Date(2027, 0, 23, 8, 30),
      }),
    );

    expect(s).toEqual({
      arena: 'Vegeton Beach Club',
      place: 'Aparecida de Goiânia, GO',
      courts: '4 quadras disponíveis',
      period: '23/01 → 24/01/2027',
      firstMatch: '23/01/2027, 08:30',
      hasFirstMatch: true,
      capacity: 'Com 4 quadras, você pode rodar até 4 partidas simultâneas por rodada.',
    });
  });

  it('rascunho vazio mostra os textos de "a definir" no lugar', () => {
    const s = locationSummary(draft({ locationName: '', city: '', state: '', startAt: null, endAt: null, firstMatchAt: null }));

    expect(s.arena).toBe('Arena / clube');
    expect(s.place).toBe('Cidade a definir');
    expect(s.period).toBe('A definir');
    expect(s.firstMatch).toBe('Sem horário definido');
    expect(s.hasFirstMatch).toBeFalse();
  });

  it('sem UF, a cidade aparece sozinha; sem cidade, só a UF', () => {
    expect(locationSummary(draft({ city: 'Goiânia', state: '' })).place).toBe('Goiânia');
    expect(locationSummary(draft({ city: '', state: 'GO' })).place).toBe('GO');
  });

  it('uma quadra fica no singular', () => {
    const s = locationSummary(draft({ courtsCount: 1 }));

    expect(s.courts).toBe('1 quadra disponível');
    expect(s.capacity).toBe('Com 1 quadra, você pode rodar 1 partida por vez.');
  });
});
