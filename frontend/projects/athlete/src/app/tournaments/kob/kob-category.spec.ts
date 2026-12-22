import type { ArenaTeam } from '../../data/teams-repository';
import type { AthletePublicProfile } from '../../data/public-profiles-repository';
import {
  isKingOfBeachCategory,
  kingOfBeachFormatLabelOf,
  kobAthleteIdsOf,
  kobAthleteMatchOf,
  kobGenderOf,
  teamIdsToHydrateOf,
} from './kob-category';
import { kobAthleteNameOf, kobAthletePlayerOf, kobSideIdentityOf } from './kob-identity';
import { kobMatchSectionsOf } from './kob-match-sections';
import { baseMatch, kobFinal, kobGame, kobGroupGames, kobVacancy } from './kob-testing';

function team(id: string, uid: string): ArenaTeam {
  return { id, player1Id: uid, player2Id: '', teamName: null } as unknown as ArenaTeam;
}

function profile(id: string, displayName: string, avatarUrl: string | null = null): AthletePublicProfile {
  return { id, displayName, avatarUrl } as unknown as AthletePublicProfile;
}

const TEAMS = new Map([
  ['a1', team('a1', 'u1')],
  ['a2', team('a2', 'u2')],
]);
const PROFILES = new Map([
  ['u1', profile('u1', 'Ana Souza', 'https://foto/ana.jpg')],
  ['u2', profile('u2', 'Bia / Beatriz')],
]);

describe('categoria de Rei/Rainha da Praia', () => {
  it('é reconhecida pelo formato da categoria', () => {
    expect(isKingOfBeachCategory({ bracketFormat: 'king_of_beach' })).toBeTrue();
    expect(isKingOfBeachCategory({ bracketFormat: 'single_elimination' })).toBeFalse();
    expect(isKingOfBeachCategory(null)).toBeFalse();
  });

  it('o rótulo do formato segue o gênero da categoria', () => {
    expect(kingOfBeachFormatLabelOf('F')).toBe('Rainha da Praia');
    expect(kingOfBeachFormatLabelOf('M')).toBe('Rei da Praia');
    expect(kingOfBeachFormatLabelOf('Mix')).toBe('Rei/Rainha da Praia');
    expect(kingOfBeachFormatLabelOf(null)).toBe('Rei/Rainha da Praia');
  });

  it('as palavras da tela usam o gênero da categoria', () => {
    expect(kobGenderOf({ genderType: 'F' })).toBe('female');
    expect(kobGenderOf({ genderType: 'M' })).toBe('male');
    expect(kobGenderOf({ genderType: 'Mix' })).toBe('mixed');
    expect(kobGenderOf(null)).toBeNull();
  });
});

describe('kobAthleteMatchOf', () => {
  it('ignora partida de outro formato', () => {
    expect(kobAthleteMatchOf(baseMatch({ id: 'm1' }))).toBeNull();
  });

  it('traduz o vencedor (uma chave de lado) e soma os pontos de cada lado', () => {
    const game = kobAthleteMatchOf(kobGame({ id: 'g1', matchNumber: 3, round: 2, sideA: ['a1', 'a2'], sideB: ['a3', 'a4'], score: '15-21' }))!;
    expect(game.completed).toBeTrue();
    expect(game.winner).toBe('B');
    expect([game.pointsA, game.pointsB]).toEqual([15, 21]);
    expect([game.matchNumber, game.round]).toEqual([3, 2]);
  });

  it('partida em aberto não tem vencedor', () => {
    const game = kobAthleteMatchOf(kobGame({ id: 'g1', matchNumber: 1, round: 1, sideA: ['a1', 'a2'], sideB: ['a3', 'a4'] }))!;
    expect(game.completed).toBeFalse();
    expect(game.winner).toBeNull();
  });
});

describe('kobAthleteIdsOf / teamIdsToHydrateOf', () => {
  const five = kobGroupGames({ athletes: ['e1', 'e2', 'e3', 'e4', 'e5'] });

  it('conta atletas pelo elenco — quem joga e quem folga —, nunca pelas chaves de lado', () => {
    expect(kobAthleteIdsOf(five).sort()).toEqual(['e1', 'e2', 'e3', 'e4', 'e5']);
    expect(kobAthleteIdsOf([baseMatch({ id: 'm1' })])).toEqual([]);
  });

  it('pede as inscrições solo do elenco e jamais as chaves `kobside_*`', () => {
    const ids = teamIdsToHydrateOf([...five, baseMatch({ id: 'm1', teamAId: 'duo-1', teamBId: 'duo-2' })]);
    expect(ids.some((id) => id.startsWith('kobside_'))).toBeFalse();
    expect(ids.sort()).toEqual(['duo-1', 'duo-2', 'e1', 'e2', 'e3', 'e4', 'e5']);
  });

  it('inclui os atletas dos grupos sorteados, da segunda fase e da final do plano', () => {
    const ids = teamIdsToHydrateOf(
      [],
      [
        { kob: null },
        {
          kob: {
            config: { groupCount: 1, groupSize: 4, qualifiers: 0, pointsPerWin: 3 },
            groups: [{ id: 'A', teamIds: ['a1', 'a2'] }],
            builtStages: [{ stage: 2, qualified: ['a3'], groups: [{ id: '2', teamIds: ['a3'] }] }],
            final: { finalists: ['a1', 'a2'], partners: ['a3', 'a4'], third: null },
          },
        },
      ],
    );
    expect(ids.sort()).toEqual(['a1', 'a2', 'a3', 'a4']);
  });

  it('vaga não pede equipe nenhuma', () => {
    const vacancy = kobVacancy({ id: 'v', matchNumber: 9, round: 1, stage: 2, descriptionA: '1º classificado / 4º classificado', descriptionB: '2º classificado / 3º classificado' });
    expect(teamIdsToHydrateOf([vacancy])).toEqual([]);
  });
});

describe('identidade de atleta e de lado', () => {
  it('resolve o nome pela inscrição solo, trocando a barra por hífen como o servidor', () => {
    expect(kobAthleteNameOf(TEAMS, PROFILES, 'a1')).toBe('Ana Souza');
    expect(kobAthleteNameOf(TEAMS, PROFILES, 'a2')).toBe('Bia - Beatriz');
    expect(kobAthleteNameOf(TEAMS, PROFILES, 'a9')).toBeNull();
  });

  it('o retrato do atleta é a foto dele', () => {
    expect(kobAthletePlayerOf(TEAMS, PROFILES, 'a1').photo).toBe('https://foto/ana.jpg');
  });

  it('monta o lado pelos dois atletas da rodada', () => {
    const side = kobSideIdentityOf(TEAMS, PROFILES, ['a1', 'a2'], 'Ana / Bia', 'female');
    expect(side.name).toBe('Ana Souza / Bia - Beatriz');
    expect(side.tbd).toBeFalse();
    expect(side.players[0].photo).toBe('https://foto/ana.jpg');
  });

  it('enquanto os nomes não chegam, vale o que o servidor gravou na partida — nunca nome vazio', () => {
    expect(kobSideIdentityOf(new Map(), new Map(), ['a1', 'a2'], 'Ana / Bia', 'female').name).toBe('Ana / Bia');
    expect(kobSideIdentityOf(new Map(), new Map(), ['a1', 'a2'], null, 'female').name).toBe('Atleta / Atleta');
  });

  it('vaga mostra o rótulo no gênero da categoria, sem retrato de ninguém', () => {
    const side = kobSideIdentityOf(TEAMS, PROFILES, [], '1º classificado / 4º classificado', 'female');
    expect(side.name).toBe('1ª e 4ª classificadas');
    expect(side.tbd).toBeTrue();
    expect(side.players.map((player) => player.photo)).toEqual([null, null]);
    expect(side.players.map((player) => player.initial)).toEqual(['—', '—']);
    expect(kobSideIdentityOf(TEAMS, PROFILES, [], null, 'male').name).toBe('A definir');
  });
});

describe('kobMatchSectionsOf', () => {
  const groupA = kobGroupGames({ athletes: ['a1', 'a2', 'a3', 'a4'] });
  const groupB = kobGroupGames({ athletes: ['b1', 'b2', 'b3', 'b4'], groupId: 'B', firstNumber: 4 });
  const stage2 = kobGroupGames({ athletes: ['a1', 'b1', 'a2', 'b2'], stage: 2, groupId: '2', firstNumber: 7 });
  const final = kobFinal({ matchNumber: 10, sideA: ['a1', 'a2'], sideB: ['b1', 'b2'] });

  it('separa por fase e rodada, na ordem de disputa, sem rótulo de mata-mata', () => {
    const sections = kobMatchSectionsOf([final, ...stage2, ...groupB, ...groupA]);
    expect(sections.map((section) => section.title)).toEqual([
      'Classificatória · Rodada 1',
      'Classificatória · Rodada 2',
      'Classificatória · Rodada 3',
      'Segunda fase · Rodada 1',
      'Segunda fase · Rodada 2',
      'Segunda fase · Rodada 3',
      'Final',
    ]);
    expect(sections[0]?.matches.map((m) => m.matchNumber)).toEqual([1, 4]);
    expect(new Set(sections.map((section) => section.id)).size).toBe(sections.length);
  });

  it('só pede o grupo no card quando a rodada mistura grupos', () => {
    const twoGroups = kobMatchSectionsOf([...groupA, ...groupB, ...stage2]);
    expect(twoGroups[0]?.showGroup).toBeTrue();
    expect(twoGroups[3]?.showGroup).toBeFalse();
    expect(kobMatchSectionsOf(groupA)[0]?.showGroup).toBeFalse();
  });

  it('fase seguinte com vários grupos também diz o grupo no card, e a mesma letra não junta fases', () => {
    const second = ['A', 'B'].flatMap((groupId, i) =>
      kobGroupGames({ athletes: [1, 2, 3, 4].map((n) => `${groupId}${n}`), stage: 2, groupId, firstNumber: 7 + i * 3 }));
    const third = kobGroupGames({ athletes: ['A1', 'B1', 'A2', 'B2'], stage: 3, groupId: '3', firstNumber: 13 });
    const sections = kobMatchSectionsOf([final, ...third, ...second, ...groupA]);
    expect(sections.map((section) => section.title)).toEqual([
      ...[1, 2, 3].map((round) => `Classificatória · Rodada ${round}`),
      ...[1, 2, 3].map((round) => `Segunda fase · Rodada ${round}`),
      ...[1, 2, 3].map((round) => `Terceira fase · Rodada ${round}`),
      'Final',
    ]);
    expect([0, 3, 6, 9].map((index) => sections[index]?.showGroup)).toEqual([false, true, false, false]);
    expect(sections[3]?.matches.map((m) => m.kob?.groupId)).toEqual(['A', 'B']);
  });

  it('ignora partidas de outro formato', () => {
    expect(kobMatchSectionsOf([baseMatch({ id: 'm1' })])).toEqual([]);
  });
});
