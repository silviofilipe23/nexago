import { ladderPublicPath } from '@nexago/ladders';
import type { League } from '../data/leagues-repository';
import type { CompeteBadge, CompeteLeagueCard } from './tournament-discovery.component';
import type { DiscoveryLadderInfo, DiscoveryLeague, FilterCategory } from './tournament-discovery.models';

/** Liga em escada na descoberta: não tem torneio nenhum, então o cartão e os filtros saem do
 *  próprio doc da liga (o resto da listagem deriva tudo dos torneios das etapas). */

export function ladderInfoOf(l: League): DiscoveryLadderInfo | undefined {
  if (!l.ladderId) return undefined;
  return {
    ladderId: l.ladderId,
    acceptsNewcomers: l.acceptsNewcomers,
    ended: l.rawStatus === 'closed',
    categories: [...new Set(l.categories.map((c) => c.genderType))],
    endsAt: l.seasonEndAt,
  };
}

/** O cartão da liga em escada abre a página do ranking; o do circuito, a da liga. */
export function leagueLink(league: DiscoveryLeague): string {
  return league.ladder ? ladderPublicPath(league.ladder.ladderId) : `/ligas/${league.id}`;
}

export interface LadderLeagueFilters {
  query: string;
  category: FilterCategory;
  dateFrom: string;
  openOnly: boolean;
}

function ladderBadge(ladder: DiscoveryLadderInfo, running: boolean): CompeteBadge {
  if (ladder.ended) return { label: 'Encerrado', tone: 'ended' };
  if (ladder.acceptsNewcomers) return { label: 'Aberto', tone: 'open' };
  return running ? { label: 'Em andamento', tone: 'live' } : { label: 'Em breve', tone: 'upcoming' };
}

export function ladderLeagueMatches(league: DiscoveryLeague, ladder: DiscoveryLadderInfo, f: LadderLeagueFilters): boolean {
  const q = f.query.trim().toLowerCase();
  if (f.openOnly && (ladder.ended || !ladder.acceptsNewcomers)) return false;
  if (f.category !== 'all' && !ladder.categories.includes(f.category)) return false;
  if (q && !league.name.toLowerCase().includes(q) && !(league.city ?? '').toLowerCase().includes(q)) return false;
  // A temporada dura meses: vale se ainda tem etapa depois da data escolhida.
  if (f.dateFrom && ladder.endsAt && ladder.endsAt < new Date(f.dateFrom)) return false;
  return true;
}

export function ladderLeagueCard(league: DiscoveryLeague, ladder: DiscoveryLadderInfo, filters: LadderLeagueFilters): CompeteLeagueCard {
  const stageViews = [...league.stages]
    .sort((a, b) => a.order - b.order)
    .map((stage) => ({ stage, state: stage.state ?? ('upcoming' as const) }));
  return {
    league,
    badge: ladderBadge(ladder, stageViews.some((s) => s.state === 'current')),
    stageViews,
    completedCount: stageViews.filter((s) => s.state === 'done').length,
    completed: ladder.ended,
    dateRangeLabel: league.seasonLabel ?? null,
    priceRangeLabel: null,
    categories: ladder.categories,
    matchesFilters: ladderLeagueMatches(league, ladder, filters),
  };
}
