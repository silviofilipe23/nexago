import type { TournamentMatch } from '../data/matches-repository';
import { countByFilter, emptyFilterMessage, isMatchUpcoming, matchScoreLabel, matchesFilter } from './grupos-match-filter';

type M = Pick<TournamentMatch, 'scheduledAt' | 'status' | 'score'>;
const at = new Date('2026-12-11T10:37:00Z');
const scheduled: M = { scheduledAt: at, status: 'scheduled', score: null };
const pending: M = { scheduledAt: null, status: 'scheduled', score: null };
const done: M = { scheduledAt: at, status: 'completed', score: '21-15' };

describe('grupos-match-filter', () => {
  it('conta todos, agendados e sem horário', () => {
    expect(countByFilter([scheduled, pending, pending, done])).toEqual({ all: 4, scheduled: 2, pending: 2 });
  });

  it('filtra por horário marcado', () => {
    expect(matchesFilter(scheduled, 'all')).toBeTrue();
    expect(matchesFilter(pending, 'all')).toBeTrue();
    expect(matchesFilter(scheduled, 'scheduled')).toBeTrue();
    expect(matchesFilter(pending, 'scheduled')).toBeFalse();
    expect(matchesFilter(pending, 'pending')).toBeTrue();
    expect(matchesFilter(done, 'pending')).toBeFalse();
  });

  it('destaca só partida com horário que ainda não terminou', () => {
    expect(isMatchUpcoming(scheduled)).toBeTrue();
    expect(isMatchUpcoming({ ...scheduled, status: 'in_progress' })).toBeTrue();
    expect(isMatchUpcoming(pending)).toBeFalse();
    expect(isMatchUpcoming(done)).toBeFalse();
    expect(isMatchUpcoming({ ...scheduled, status: 'canceled' })).toBeFalse();
  });

  it('placar: real, 0-0 com horário, null sem horário', () => {
    expect(matchScoreLabel(done)).toBe('21-15');
    expect(matchScoreLabel(scheduled)).toBe('0-0');
    expect(matchScoreLabel(pending)).toBeNull();
  });

  it('mensagem de vazio por filtro', () => {
    expect(emptyFilterMessage('scheduled')).toContain('agendado');
    expect(emptyFilterMessage('pending')).toContain('já têm horário');
  });
});
