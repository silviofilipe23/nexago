import type { TournamentMatch } from '../data/matches-repository';
import {
  EMPTY_AGENDA_FILTERS,
  categoryTone,
  isReadyToSchedule,
  matchPassesFilters,
  normalizeSearch,
  relatedMatches,
  roundOptions,
  type FacesByTeam,
} from './agenda-filters';
import type { BracketFace } from './bracket-faces';

function match(overrides: Partial<TournamentMatch> = {}): TournamentMatch {
  return {
    id: 'm1',
    tournamentId: 't1',
    categoryId: 'femB',
    round: 'Grupo A',
    team1Label: 'Ana / Bia',
    team2Label: 'Cah / Dud',
    scheduledAt: null,
    status: 'scheduled',
    teamAId: 'a',
    teamBId: 'b',
    matchNumber: 1,
    ...overrides,
  } as TournamentMatch;
}

function face(uid: string, name: string): BracketFace {
  return { uid, name, initials: name.slice(0, 2).toUpperCase(), photoUrl: null };
}

const FACES: FacesByTeam = new Map([
  ['a', [face('u-ana', 'Ana Souza'), face('u-bia', 'Bia Lima')]],
  ['b', [face('u-cah', 'Cah Reis'), face('u-dud', 'Dud Paz')]],
  // Mesma Ana, outra categoria: equipe diferente, pessoa igual.
  ['x', [face('u-ana', 'Ana Souza'), face('u-joao', 'João Neto')]],
  ['y', [face('u-eva', 'Eva Dias'), face('u-gil', 'Gil Maia')]],
]);

describe('agenda-filters', () => {
  describe('normalizeSearch', () => {
    it('ignora acento e caixa', () => {
      expect(normalizeSearch('  JOÃO  ')).toBe('joao');
    });
  });

  describe('matchPassesFilters', () => {
    it('sem filtro nenhum passa tudo', () => {
      expect(matchPassesFilters(match(), EMPTY_AGENDA_FILTERS, FACES)).toBeTrue();
    });

    it('recorta por categoria', () => {
      const filters = { ...EMPTY_AGENDA_FILTERS, categoryId: 'mascA' };
      expect(matchPassesFilters(match(), filters, FACES)).toBeFalse();
      expect(matchPassesFilters(match({ categoryId: 'mascA' }), filters, FACES)).toBeTrue();
    });

    it('recorta por fase', () => {
      const filters = { ...EMPTY_AGENDA_FILTERS, round: 'Quartas' };
      expect(matchPassesFilters(match(), filters, FACES)).toBeFalse();
      expect(matchPassesFilters(match({ round: 'Quartas' }), filters, FACES)).toBeTrue();
    });

    it('acha pelo nome do atleta que não está no rótulo da equipe', () => {
      const named = match({ team1Label: 'As Poderosas' });
      expect(matchPassesFilters(named, { ...EMPTY_AGENDA_FILTERS, query: 'souza' }, FACES)).toBeTrue();
    });

    it('acha sem acento e exige todos os termos', () => {
      const mixed = match({ id: 'm2', teamAId: 'x', teamBId: 'y', team1Label: 'Ana / João', team2Label: 'Eva / Gil' });
      expect(matchPassesFilters(mixed, { ...EMPTY_AGENDA_FILTERS, query: 'joao eva' }, FACES)).toBeTrue();
      expect(matchPassesFilters(mixed, { ...EMPTY_AGENDA_FILTERS, query: 'joao bia' }, FACES)).toBeFalse();
    });

    it('acha pelo número do jogo', () => {
      expect(matchPassesFilters(match({ matchNumber: 17 }), { ...EMPTY_AGENDA_FILTERS, query: '#17' }, FACES)).toBeTrue();
    });

    it('equipe em foco traz também o jogo do mesmo atleta em outra categoria', () => {
      const filters = { ...EMPTY_AGENDA_FILTERS, teamId: 'a' };
      const other = match({ id: 'm2', categoryId: 'mista', teamAId: 'x', teamBId: 'y' });
      const stranger = match({ id: 'm3', teamAId: 'y', teamBId: 'b' });
      expect(matchPassesFilters(match(), filters, FACES)).toBeTrue();
      expect(matchPassesFilters(other, filters, FACES)).toBeTrue();
      expect(matchPassesFilters(stranger, filters, FACES)).toBeFalse();
    });
  });

  describe('isReadyToSchedule', () => {
    it('duelo só está pronto com os dois lados definidos', () => {
      expect(isReadyToSchedule(match())).toBeTrue();
      expect(isReadyToSchedule(match({ teamBId: '' }))).toBeFalse();
    });
  });

  describe('roundOptions', () => {
    it('lista as fases sem repetir, na ordem dos jogos', () => {
      const rounds = roundOptions([
        match({ id: 'm3', matchNumber: 9, round: 'Quartas' }),
        match({ id: 'm1', matchNumber: 1, round: 'Grupo A' }),
        match({ id: 'm2', matchNumber: 2, round: 'Grupo A' }),
        match({ id: 'm4', matchNumber: 3, round: null }),
      ]);
      expect(rounds).toEqual(['Grupo A', 'Quartas']);
    });
  });

  describe('relatedMatches', () => {
    it('aponta o atleta em comum mesmo com equipes diferentes', () => {
      const target = match();
      const other = match({ id: 'm2', categoryId: 'mista', teamAId: 'x', teamBId: 'y' });
      const related = relatedMatches(target, [target, other], FACES);
      expect(related.map((r) => r.match.id)).toEqual(['m2']);
      expect(related[0]!.sharedNames).toEqual(['Ana Souza']);
    });

    it('sem elenco hidratado cai na equipe em comum', () => {
      const target = match();
      const next = match({ id: 'm2', teamAId: 'a', teamBId: 'z', team2Label: 'Zeca / Zico' });
      const related = relatedMatches(target, [target, next], new Map());
      expect(related[0]!.sharedNames).toEqual(['Ana / Bia']);
    });

    it('ignora cancelada e a própria partida', () => {
      const target = match();
      const canceled = match({ id: 'm2', status: 'canceled' });
      expect(relatedMatches(target, [target, canceled], FACES)).toEqual([]);
    });

    it('ordena com horário primeiro, no relógio', () => {
      const target = match();
      const late = match({ id: 'late', matchNumber: 2, scheduledAt: new Date('2026-10-24T15:00:00-03:00') });
      const early = match({ id: 'early', matchNumber: 3, scheduledAt: new Date('2026-10-24T09:00:00-03:00') });
      const none = match({ id: 'none', matchNumber: 4 });
      const related = relatedMatches(target, [target, none, late, early], FACES);
      expect(related.map((r) => r.match.id)).toEqual(['early', 'late', 'none']);
    });
  });

  describe('categoryTone', () => {
    it('dá a volta na paleta em vez de devolver vazio', () => {
      expect(categoryTone(8)).toBe(categoryTone(0));
      expect(categoryTone(1)).not.toBe(categoryTone(0));
    });
  });
});
