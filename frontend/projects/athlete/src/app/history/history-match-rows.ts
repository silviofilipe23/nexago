import { matchIsCompleted, roundFullLabel, type ArenaMatch } from '../data/teams-repository';
import type { TournamentSummary } from '../data/tournaments-repository';
import { kobHistoryTextOf } from '../tournaments/kob/kob-history';
import { outcomeOf } from '../tournaments/tournament-live.selectors';
import type { HistoryRow } from './athlete-history.component';

export interface HistoryMatchRowsInput {
  matches: readonly ArenaMatch[];
  /** Equipes e inscrições individuais do atleta (`fetchAthleteMatches`). */
  myTeamIds: ReadonlySet<string>;
  tournaments: ReadonlyMap<string, Pick<TournamentSummary, 'id' | 'name' | 'leagueId' | 'leagueStageName' | 'location' | 'city' | 'categories'>>;
  leagueNameById: ReadonlyMap<string, string>;
  /** Nome do atleta de uma inscrição individual; `null` quando não foi achado. */
  athleteNameOf: (soloTeamId: string) => string | null;
}

/** Só partida encerrada com vencedor: sem isso não há vitória nem derrota para contar. */
export function isHistoryMatch(m: ArenaMatch): boolean {
  return matchIsCompleted(m) && m.winnerId != null;
}

/** As linhas de jogo do histórico: dupla, equipe e Rei/Rainha da Praia na mesma lista. */
export function historyMatchRowsOf(input: HistoryMatchRowsInput): HistoryRow[] {
  const { matches, myTeamIds, tournaments, leagueNameById, athleteNameOf } = input;
  return matches.flatMap((m): HistoryRow[] => {
    const outcome = outcomeOf(m, myTeamIds);
    const date = m.matchEndedAt ?? m.scheduleTime;
    if (!outcome || !date) return [];

    const tournament = tournaments.get(m.tournamentId);
    const isLeague = tournament?.leagueId != null;
    const leagueName = tournament?.leagueId ? leagueNameById.get(tournament.leagueId) : null;
    const categoryName = tournament?.categories.find((c) => c.id === m.categoryId)?.categoryName ?? '';
    const venue = tournament?.location || tournament?.city || 'Arena';
    const kob = kobHistoryTextOf(m, myTeamIds, athleteNameOf);
    // Na liga o título é a etapa, então a fase do jogo vai para a linha de baixo.
    const people = kob ? [isLeague ? kob.phaseLabel : '', kob.partnerLabel, `vs ${kob.opponentName}`] : [];
    const isWin = outcome === 'win';

    return [
      {
        id: `match-${m.id}`,
        date,
        kind: isLeague ? 'liga' : 'torneio',
        kindLabel: isLeague ? 'LIGA' : 'TORNEIO',
        title: isLeague
          ? `${leagueName ?? tournament?.name ?? 'Liga'} · ${tournament?.leagueStageName ?? tournament?.name ?? ''}`
          : `${tournament?.name ?? 'Torneio'} · ${kob?.phaseLabel ?? roundFullLabel(m.matchType)}`,
        subtitle: [...people, venue, categoryName].filter((v) => v).join(' · '),
        badgeLabel: isWin ? 'VITÓRIA' : 'DERROTA',
        badgeTone: isWin ? 'win' : 'loss',
        amountReais: null,
        amountLabel: null,
        link: tournament ? ['/torneios', tournament.id] : null,
        booking: null,
      },
    ];
  });
}
