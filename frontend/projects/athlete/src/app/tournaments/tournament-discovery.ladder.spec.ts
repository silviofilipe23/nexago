import { ladderLeagueCard, leagueLink, type LadderLeagueFilters } from './tournament-discovery.ladder';
import type { DiscoveryLeague } from './tournament-discovery.models';

const NO_FILTERS: LadderLeagueFilters = { query: '', category: 'all', dateFrom: '', openOnly: false };

function league(over: Partial<NonNullable<DiscoveryLeague['ladder']>> = {}): DiscoveryLeague {
  return {
    id: 'l1',
    name: 'Liga Padel 2027',
    city: 'Goiânia',
    seasonLabel: 'fev – abr 2027',
    coverUrl: null,
    stages: [
      { id: 'round-2', name: 'Rodada 2', order: 2, tournamentIds: [], state: 'current' },
      { id: 'round-1', name: 'Rodada 1', order: 1, tournamentIds: [], state: 'done' },
      { id: 'round-3', name: 'Rodada 3', order: 3, tournamentIds: [], state: 'upcoming' },
    ],
    ladder: { ladderId: 'l1', acceptsNewcomers: true, ended: false, categories: ['M'], endsAt: new Date('2027-04-05'), ...over },
  };
}

function card(l: DiscoveryLeague, filters: Partial<LadderLeagueFilters> = {}) {
  return ladderLeagueCard(l, l.ladder!, { ...NO_FILTERS, ...filters });
}

describe('liga em escada na descoberta', () => {
  it('aparece mesmo sem nenhum torneio, com a rodada como etapa', () => {
    const c = card(league());
    expect(c.matchesFilters).toBeTrue();
    expect(c.stageViews.map((s) => s.stage.name)).toEqual(['Rodada 1', 'Rodada 2', 'Rodada 3']);
    expect(c.completedCount).toBe(1);
    expect(c.badge.label).toBe('Aberto');
    expect(c.dateRangeLabel).toBe('fev – abr 2027');
  });

  it('o selo segue a situação da liga', () => {
    expect(card(league({ acceptsNewcomers: false })).badge.label).toBe('Em andamento');
    expect(card(league({ ended: true })).badge.label).toBe('Encerrado');
  });

  it('respeita busca, categoria, data e "só abertos"', () => {
    expect(card(league(), { query: 'goiâ' }).matchesFilters).toBeTrue();
    expect(card(league(), { query: 'recife' }).matchesFilters).toBeFalse();
    expect(card(league(), { category: 'F' }).matchesFilters).toBeFalse();
    expect(card(league(), { dateFrom: '2027-03-01' }).matchesFilters).toBeTrue();
    expect(card(league(), { dateFrom: '2027-05-01' }).matchesFilters).toBeFalse();
    expect(card(league({ acceptsNewcomers: false }), { openOnly: true }).matchesFilters).toBeFalse();
  });

  it('abre a página do ranking; a liga de circuito segue na página da liga', () => {
    expect(leagueLink(league())).toBe('/ranking-escada/l1');
    expect(leagueLink({ ...league(), ladder: undefined })).toBe('/ligas/l1');
  });
});
