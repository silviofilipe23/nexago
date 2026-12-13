import type { PillTone } from '../ui/pill.component';
import type { ArenaClubSession } from './club.model';

/** Histórico do clubinho: sessões que já terminaram, da mais recente para a mais antiga.
 *  Lógica pura (sem Firestore) — a tela busca por janela de datas e filtra aqui. */

/** Janela de cada carga do histórico (e de cada "Carregar mais antigas"). */
export const CLUB_HISTORY_WINDOW_DAYS = 90;

export type ClubHistoryOutcome = 'held' | 'canceled';

export const CLUB_HISTORY_OUTCOME_LABEL: Record<ClubHistoryOutcome, string> = {
  held: 'Realizada',
  canceled: 'Cancelada',
};

export const CLUB_HISTORY_OUTCOME_TONE: Record<ClubHistoryOutcome, PillTone> = {
  held: 'green',
  canceled: 'dim',
};

/** Sessão que passou do horário fica `scheduled` até alguém concluir; no histórico ela
 *  conta como realizada. Só a cancelada é diferente. */
export function clubHistoryOutcome(session: Pick<ArenaClubSession, 'status'>): ClubHistoryOutcome {
  return session.status === 'canceled' ? 'canceled' : 'held';
}

/** `2026-12-13` + (-90) → `2026-09-14`. Conta em UTC para o horário de verão não pular dia. */
export function shiftDateKey(dateKey: string, days: number): string {
  const [y, m, d] = dateKey.split('-').map(Number);
  const shifted = new Date(Date.UTC(y, m - 1, d + days));
  return shifted.toISOString().slice(0, 10);
}

function timeKey(now: Date): string {
  return `${String(now.getHours()).padStart(2, '0')}:${String(now.getMinutes()).padStart(2, '0')}`;
}

/** Já passou: dia anterior a hoje, ou hoje com o horário de fim já atingido. */
export function isPastClubSession(
  session: Pick<ArenaClubSession, 'date' | 'endTime'>,
  todayKey: string,
  now: Date,
): boolean {
  if (session.date < todayKey) return true;
  if (session.date > todayKey) return false;
  return Boolean(session.endTime) && session.endTime <= timeKey(now);
}

/** Filtra o que já passou e ordena do mais recente para o mais antigo. A cancelada que foi
 *  reaberta sai: a sessão nova do mesmo dia/horário já representa aquele jogo. */
export function pastClubSessions<T extends ArenaClubSession>(
  sessions: readonly T[],
  todayKey: string,
  now: Date,
): T[] {
  return sessions
    .filter((s) => !(s.status === 'canceled' && s.reopenedAsSessionId))
    .filter((s) => isPastClubSession(s, todayKey, now))
    .sort((a, b) => b.date.localeCompare(a.date) || b.startTime.localeCompare(a.startTime));
}
