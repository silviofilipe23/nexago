import type { TournamentCategoryOffer } from '../../data/tournaments-repository';
import { campaignPlacementOf, campaignShareDataOf } from '../campaign/campaign-share';
import { recentCampaignsOf } from '../campaign/recent-campaigns';
import { kobCampaignOf } from './kob-campaign';
import { kobFinal, kobGroupGames } from './kob-testing';

const GROUP = ['a1', 'a2', 'a3', 'a4'];
const CATEGORY = {
  genderType: 'F',
  kob: { config: { groupCount: 1, groupSize: 4, qualifiers: 0, pointsPerWin: 3 }, groups: [], builtStages: [], final: null },
} as unknown as TournamentCategoryOffer;
const groupGames = kobGroupGames({ athletes: GROUP, scores: ['21-10', '21-12', '21-19'] });
const matchesWith = (score?: string) => [...groupGames, kobFinal({ matchNumber: 4, sideA: ['a1', 'a3'], sideB: ['a2', 'a4'], score })];

function placementOf(me: string, score?: string) {
  const matches = matchesWith(score);
  return campaignPlacementOf(matches, 'c1', new Set([me]), kobCampaignOf(CATEGORY, matches));
}

describe('campanha no Rei/Rainha da Praia', () => {
  it('o título é da finalista vencedora; a parceira vence o jogo e não sobe por isso', () => {
    expect(placementOf('a1', '21-12')).toBe('champion');
    expect(placementOf('a2', '21-12')).toBe('runner-up');
    const third = kobCampaignOf(CATEGORY, matchesWith('21-12'))!.third!;
    const other = ['a3', 'a4'].find((id) => id !== third)!;
    expect(placementOf(third, '21-12')).toBe('third');
    expect(placementOf(other, '21-12')).toBe('none');
  });

  it('com a final em aberto ninguém tem colocação', () => {
    expect(GROUP.map((id) => placementOf(id))).toEqual(['none', 'none', 'none', 'none']);
  });

  it('o card é de um atleta: título, formato e uma foto só', () => {
    const matches = matchesWith('21-12');
    const data = campaignShareDataOf({
      matches,
      categoryId: 'c1',
      myTeamIds: new Set(['a1']),
      duoNameOf: (_id, fallback) => fallback ?? '',
      teamName: 'Ana',
      players: [{ initial: 'A', photo: 'ana.jpg' }, { initial: '—', photo: null }],
      categoryName: 'Feminino',
      teamSize: 1,
      kob: kobCampaignOf(CATEGORY, matches),
      tournamentName: 'Open',
      locationName: null,
      startAt: null,
      endAt: null,
    });
    expect([data.placement, data.championTitle, data.categoryLine]).toEqual(['champion', 'RAINHA', 'Feminino · Rainha da Praia']);
    expect(data.players).toEqual([{ initial: 'A', photo: 'ana.jpg' }]);
    expect([data.wins, data.losses]).toEqual([4, 0]);
    const last = data.trajectory.rows.at(-1);
    expect(last?.kind === 'match' ? [last.phaseLabel, last.opponentName] : null).toEqual(['Final', 'a2 / a4']);
  });

  it('fora do formato não há campanha própria', () => {
    expect(kobCampaignOf({ genderType: 'F', kob: null })).toBeNull();
    expect(kobCampaignOf(null)).toBeNull();
  });
});

describe('recentCampaignsOf com inscrição individual', () => {
  const now = new Date('2026-10-26T12:00:00Z');
  const source = (me: string, isKob: boolean) => ({
    registrations: [{ tournamentId: 't1', categoryId: 'c1', teamId: me, teamSize: 1 }],
    tournamentsById: new Map([['t1', { name: 'Open', startAt: now, endAt: now, isCancelled: false }]]),
    categoryNameOf: () => 'Feminino',
    kobOf: () => (isKob ? { formatLabel: 'Rainha da Praia', championTitle: 'RAINHA', third: 'a4' } : null),
    // A home só tem as partidas do próprio atleta.
    matches: matchesWith('21-12').filter((m) => [...m.kob!.sideA, ...m.kob!.sideB].includes(me)),
    myTeamIds: new Set([me]),
    now,
  });

  it('traz o card do Rei/Rainha da Praia com o cartel e a colocação', () => {
    expect(recentCampaignsOf(source('a1', true)).map((c) => [c.placement, c.wins, c.losses, c.kob?.formatLabel])).toEqual([['champion', 4, 0, 'Rainha da Praia']]);
    expect(recentCampaignsOf(source('a4', true))[0]?.placement).toBe('third');
    expect(recentCampaignsOf(source('a3', true))[0]?.placement).toBe('none');
  });

  it('individual de outro formato segue sem card', () => {
    expect(recentCampaignsOf(source('a1', false))).toEqual([]);
  });
});
