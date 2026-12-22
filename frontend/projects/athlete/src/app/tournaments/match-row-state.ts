import { matchIsCanceled, matchIsCompleted, matchIsLive, type TournamentMatch } from '../data/matches-repository';

/** O estado de uma partida numa linha de lista — é ele que pinta o selo do card. */
export type MatchRowState = 'done' | 'live' | 'scheduled' | 'canceled' | 'tbd';

export const MATCH_ROW_STATE_LABEL: Record<MatchRowState, string> = {
  done: 'Encerrada',
  live: 'Ao vivo',
  scheduled: 'Agendada',
  canceled: 'Cancelada',
  tbd: 'A definir',
};

export function matchRowStateOf(m: Pick<TournamentMatch, 'status' | 'scheduleTime'>): MatchRowState {
  if (matchIsCompleted(m)) return 'done';
  if (matchIsLive(m)) return 'live';
  if (matchIsCanceled(m)) return 'canceled';
  return m.scheduleTime ? 'scheduled' : 'tbd';
}
