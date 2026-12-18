import type { TournamentMatch } from '../data/matches-repository';

/** Filtro dos confrontos da fase de grupos: todos, com horário marcado ou ainda sem horário. */
export type GroupMatchFilter = 'all' | 'scheduled' | 'pending';

type MatchLike = Pick<TournamentMatch, 'scheduledAt' | 'status' | 'score'>;

export interface GroupMatchFilterCounts {
  all: number;
  scheduled: number;
  pending: number;
}

export function isMatchScheduled(m: MatchLike): boolean {
  return m.scheduledAt !== null;
}

export function matchesFilter(m: MatchLike, filter: GroupMatchFilter): boolean {
  if (filter === 'all') return true;
  return filter === 'scheduled' ? isMatchScheduled(m) : !isMatchScheduled(m);
}

export function countByFilter(matches: readonly MatchLike[]): GroupMatchFilterCounts {
  const scheduled = matches.filter(isMatchScheduled).length;
  return { all: matches.length, scheduled, pending: matches.length - scheduled };
}

/** Partida com horário que ainda vai (ou está) acontecer — ganha a borda de destaque. */
export function isMatchUpcoming(m: MatchLike): boolean {
  return isMatchScheduled(m) && m.status !== 'completed' && m.status !== 'canceled';
}

/** Placar exibido na pílula: o real; "0-0" se já tem horário e ainda não saiu ponto;
 *  `null` quando nem horário tem (a tela mostra "Não jogado"). */
export function matchScoreLabel(m: MatchLike): string | null {
  if (m.score) return m.score;
  return isMatchScheduled(m) ? '0-0' : null;
}

/** Mensagem do grupo que ficou sem confronto depois do filtro. */
export function emptyFilterMessage(filter: GroupMatchFilter): string {
  if (filter === 'scheduled') return 'Nenhum confronto agendado neste grupo ainda.';
  if (filter === 'pending') return 'Todos os confrontos deste grupo já têm horário.';
  return 'Nenhum confronto neste grupo.';
}
