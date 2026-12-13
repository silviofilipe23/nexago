import type { ArenaClubSession } from './club.model';
import { clubHistoryOutcome, isPastClubSession, pastClubSessions, shiftDateKey } from './club-history';

const TODAY = '2026-12-13';
const NOW = new Date(2026, 11, 13, 20, 30);

function session(id: string, overrides: Partial<ArenaClubSession> = {}): ArenaClubSession {
  return {
    id,
    clubId: 'club-1',
    arenaId: 'arena-1',
    clubName: 'Clubinho de quinta',
    date: '2026-12-10',
    startTime: '19:00',
    endTime: '21:00',
    startAt: null,
    courtNames: ['Quadra 1'],
    capacity: 12,
    priceReais: 25,
    cancelWindowHours: 4,
    confirmedCount: 8,
    pendingCount: 0,
    status: 'scheduled',
    source: 'series',
    reopenedAsSessionId: null,
    reopenedFromSessionId: null,
    ...overrides,
  };
}

describe('club-history', () => {
  describe('shiftDateKey', () => {
    it('volta 89 dias atravessando mês e ano', () => {
      expect(shiftDateKey('2026-01-15', -89)).toBe('2025-10-18');
    });

    it('anda um dia no fim do mês', () => {
      expect(shiftDateKey('2026-02-28', 1)).toBe('2026-03-01');
    });
  });

  describe('isPastClubSession', () => {
    it('dia anterior já passou', () => {
      expect(isPastClubSession(session('a', { date: '2026-12-12', endTime: '23:00' }), TODAY, NOW)).toBeTrue();
    });

    it('hoje só passou depois do horário de fim', () => {
      expect(isPastClubSession(session('a', { date: TODAY, endTime: '20:30' }), TODAY, NOW)).toBeTrue();
      expect(isPastClubSession(session('b', { date: TODAY, endTime: '21:00' }), TODAY, NOW)).toBeFalse();
    });

    it('dia futuro não passou', () => {
      expect(isPastClubSession(session('a', { date: '2026-12-14', endTime: '08:00' }), TODAY, NOW)).toBeFalse();
    });
  });

  describe('clubHistoryOutcome', () => {
    it('agendada que passou conta como realizada; cancelada continua cancelada', () => {
      expect(clubHistoryOutcome({ status: 'scheduled' })).toBe('held');
      expect(clubHistoryOutcome({ status: 'completed' })).toBe('held');
      expect(clubHistoryOutcome({ status: 'canceled' })).toBe('canceled');
    });
  });

  describe('pastClubSessions', () => {
    it('ordena da mais recente para a mais antiga, com horário no mesmo dia', () => {
      const result = pastClubSessions(
        [
          session('old', { date: '2026-12-01' }),
          session('morning', { date: '2026-12-10', startTime: '08:00', endTime: '10:00' }),
          session('evening', { date: '2026-12-10', startTime: '19:00' }),
        ],
        TODAY,
        NOW,
      );
      expect(result.map((s) => s.id)).toEqual(['evening', 'morning', 'old']);
    });

    it('tira as que ainda não passaram e a cancelada que foi reaberta', () => {
      const result = pastClubSessions(
        [
          session('future', { date: '2026-12-20' }),
          session('later-today', { date: TODAY, endTime: '22:00' }),
          session('canceled-reopened', { status: 'canceled', reopenedAsSessionId: 'reopened' }),
          session('reopened', { reopenedFromSessionId: 'canceled-reopened' }),
          session('canceled', { date: '2026-12-03', status: 'canceled' }),
        ],
        TODAY,
        NOW,
      );
      expect(result.map((s) => s.id)).toEqual(['reopened', 'canceled']);
    });

    it('não altera a lista recebida', () => {
      const input = [session('a', { date: '2026-12-01' }), session('b', { date: '2026-12-05' })];
      pastClubSessions(input, TODAY, NOW);
      expect(input.map((s) => s.id)).toEqual(['a', 'b']);
    });
  });
});
