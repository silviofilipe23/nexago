import type { ArenaMatch } from '../data/teams-repository';
import { baseMatch, kobFinal, kobGame } from '../tournaments/kob/kob-testing';
import { historyMatchRowsOf, isHistoryMatch, type HistoryMatchRowsInput } from './history-match-rows';

const ENDED = new Date(2026, 9, 24, 15);
const NAMES: Record<string, string> = { solo: 'Ana', b: 'Bia', c: 'Cida', d: 'Duda' };

function played(match: ReturnType<typeof baseMatch>, extra: Partial<ArenaMatch> = {}): ArenaMatch {
  return { ...match, matchEndedAt: ENDED, ...extra };
}

const duoMatch = played(baseMatch({ id: 'm1', matchType: 'group', teamAId: 'rival', teamBId: 'duo', status: 'Completed', winnerId: 'rival' }));
const kobMatch = played(kobGame({ id: 'k1', matchNumber: 1, round: 1, sideA: ['b', 'c'], sideB: ['solo', 'd'], score: '15-21' }));

function rowsOf(matches: readonly ArenaMatch[], partial: Partial<HistoryMatchRowsInput> = {}) {
  const tournament = { id: 't1', name: 'Open', leagueId: null, leagueStageName: null, location: 'Arena Sol', city: 'Goiânia', categories: [{ id: 'c1', categoryName: 'Feminino' }] };
  return historyMatchRowsOf({
    matches,
    myTeamIds: new Set(['duo', 'solo']),
    tournaments: new Map([['t1', tournament]]) as unknown as HistoryMatchRowsInput['tournaments'],
    leagueNameById: new Map([['l1', 'Liga Verão']]),
    athleteNameOf: (id) => NAMES[id] ?? null,
    ...partial,
  });
}

describe('historyMatchRowsOf', () => {
  it('mistura dupla fixa e Rei/Rainha da Praia, cada uma com o resultado do atleta', () => {
    const [duo, kob] = rowsOf([duoMatch, kobMatch]);
    expect([duo?.title, duo?.subtitle, duo?.badgeLabel]).toEqual(['Open · Fase de grupos', 'Arena Sol · Feminino', 'DERROTA']);
    expect([kob?.title, kob?.subtitle, kob?.badgeLabel]).toEqual(['Open · Classificatória', 'com Duda · vs Bia / Cida · Arena Sol · Feminino', 'VITÓRIA']);
    expect(kob?.link).toEqual(['/torneios', 't1']);
  });

  it('a final é vitória para o finalista e para o parceiro', () => {
    const final = played(kobFinal({ matchNumber: 9, sideA: ['solo', 'b'], sideB: ['c', 'd'], score: '21-10' }));
    expect(rowsOf([final])[0]?.badgeTone).toBe('win');
    expect(rowsOf([final], { myTeamIds: new Set(['b']) })[0]?.badgeTone).toBe('win');
    expect(rowsOf([final], { myTeamIds: new Set(['c']) })[0]?.badgeTone).toBe('loss');
  });

  it('na liga o título é a etapa, e a fase vai para a linha de baixo', () => {
    const tournaments = new Map([['t1', { id: 't1', name: 'Open', leagueId: 'l1', leagueStageName: 'Etapa 1', location: '', city: '', categories: [] }]]);
    const [row] = rowsOf([kobMatch], { tournaments: tournaments as unknown as HistoryMatchRowsInput['tournaments'] });
    expect(row?.title).toBe('Liga Verão · Etapa 1');
    expect(row?.subtitle).toBe('Classificatória · com Duda · vs Bia / Cida · Arena');
  });

  it('partida sem vencedor ou por jogar não entra na conta', () => {
    expect([duoMatch, kobMatch].every(isHistoryMatch)).toBeTrue();
    expect(isHistoryMatch({ ...kobMatch, winnerId: null })).toBeFalse();
    expect(isHistoryMatch({ ...kobMatch, status: 'Scheduled' })).toBeFalse();
  });
});
