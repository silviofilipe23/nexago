import { matchesWithTeamNames, rawMatchFromDoc, type TournamentMatch } from '../data/matches-repository';
import { isReadyToSchedule, matchTeamIds, relatedMatches } from './agenda-filters';
import type { BracketFace } from './bracket-faces';
import {
  isKobSlot,
  kobAriaNames,
  kobBusyTeamIds,
  kobCanScore,
  kobListOrder,
  kobPointsPerWin,
  kobProfilesFromFaces,
  kobScheduleGroups,
  kobScoreText,
  kobShortAthleteNames,
  kobShortSideLabel,
  kobSideFaces,
  kobSideLabel,
  kobSidePlayers,
  kobSitsOutText,
  kobWinText,
} from './kob-match-view';
import { revertWalkoverMessage } from './reverter-wo-dialog.component';

const NO_PROFILES = new Map<string, { name: string; photoUrl: string | null }>();

function matchOf(id: string, extra: Record<string, unknown> = {}): TournamentMatch {
  const data = {
    tournamentId: 't1',
    categoryId: 'rainha',
    matchType: 'kob_round',
    kobStage: 1,
    kobGroupId: 'B',
    round: 2,
    matchNumber: 7,
    poolId: '',
    teamAId: 'kobside_a_b',
    teamBId: 'kobside_c_d',
    teamADescription: 'Ana / Bia',
    teamBDescription: 'Carla / Duda',
    kobSideA: ['a', 'b'],
    kobSideB: ['c', 'd'],
    kobSitsOut: ['e'],
    status: 'scheduled',
    ...extra,
  };
  return matchesWithTeamNames([rawMatchFromDoc(id, data)], new Map())[0]!;
}

function slotOf(id: string, extra: Record<string, unknown> = {}): TournamentMatch {
  return matchOf(id, {
    kobStage: 2,
    kobGroupId: '2',
    round: 1,
    matchNumber: 12,
    teamAId: '',
    teamBId: '',
    teamADescription: '1º classificado / 4º classificado',
    teamBDescription: '2º classificado / 3º classificado',
    kobSideA: [],
    kobSideB: [],
    kobSitsOut: [],
    kobSlots: { A: ['1º classificado', '4º classificado'], B: ['2º classificado', '3º classificado'] },
    ...extra,
  });
}

function duelOf(id: string, extra: Record<string, unknown> = {}): TournamentMatch {
  return matchesWithTeamNames(
    [rawMatchFromDoc(id, { tournamentId: 't1', categoryId: 'dupla', matchType: 'group', poolId: 'A', round: 1, matchNumber: 1, teamAId: 'x', teamBId: 'y', status: 'scheduled', ...extra })],
    new Map(),
  )[0]!;
}

function face(uid: string, name: string, photoUrl: string | null = null): BracketFace {
  return { uid, name, initials: name.slice(0, 1), photoUrl };
}

describe('visão da partida do Rei/Rainha da Praia', () => {
  it('kobSidePlayers devolve os dois atletas de cada lado, na ordem do elenco', () => {
    const profiles = new Map([
      ['b', { name: 'Bia Lima', photoUrl: 'b.jpg' }],
      ['a', { name: 'Ana Souza', photoUrl: null }],
    ]);
    expect(kobSidePlayers(matchOf('m'), 'A', profiles)).toEqual([
      { teamId: 'a', name: 'Ana Souza', photoUrl: null },
      { teamId: 'b', name: 'Bia Lima', photoUrl: 'b.jpg' },
    ]);
  });

  it('kobSidePlayers sem perfil usa o nome da descrição', () => {
    expect(kobSidePlayers(matchOf('m'), 'B', NO_PROFILES).map((p) => p.name)).toEqual(['Carla', 'Duda']);
  });

  it('kobSidePlayers é vazio em vaga e em duelo comum', () => {
    expect(kobSidePlayers(slotOf('m'), 'A', NO_PROFILES)).toEqual([]);
    expect(kobSidePlayers(duelOf('d'), 'A', NO_PROFILES)).toEqual([]);
  });

  it('perfil sem nome real não apaga o nome da descrição, mas a foto fica', () => {
    const faces = new Map([['a', [face('uidA', 'Atleta', 'a.jpg')]]]);
    expect(kobSidePlayers(matchOf('m'), 'A', kobProfilesFromFaces(faces))[0]).toEqual({ teamId: 'a', name: 'Ana', photoUrl: 'a.jpg' });
    expect(kobSideFaces(matchOf('m'), 'A', faces)[0]).toEqual({ uid: 'uidA', name: 'Ana', initials: 'A', photoUrl: 'a.jpg' });
  });

  it('kobBusyTeamIds devolve os 4 atletas, e nada em vaga', () => {
    expect(kobBusyTeamIds(matchOf('m'))).toEqual(['a', 'b', 'c', 'd']);
    expect(kobBusyTeamIds(slotOf('m'))).toEqual([]);
  });

  it('vaga não abre placar; jogo com atletas e duelo abrem', () => {
    expect(kobCanScore(slotOf('m'))).toBeFalse();
    expect(isKobSlot(slotOf('m'))).toBeTrue();
    expect(kobCanScore(matchOf('m'))).toBeTrue();
    expect(kobCanScore(duelOf('d'))).toBeTrue();
    expect(isKobSlot(duelOf('d'))).toBeFalse();
  });

  it('kobSideLabel concorda com o gênero só na vaga, e a final em vaga fala da parceria', () => {
    expect(kobSideLabel(slotOf('m'), 'A', 'female')).toBe('1ª e 4ª classificadas');
    expect(kobSideLabel(slotOf('m'), 'B', 'male')).toBe('2º e 3º classificados');
    const final = slotOf('f', { matchType: 'kob_final', kobStage: null, teamADescription: '1º da 2ª fase / parceiro' });
    expect(kobSideLabel(final, 'A', 'female')).toBe('1ª da 2ª fase e parceira');
    expect(kobSideLabel(matchOf('m'), 'A', 'female')).toBe('Ana / Bia');
  });

  it('a folga usa os nomes que os outros jogos já trazem', () => {
    const other = matchOf('m2', { kobSideA: ['e', 'c'], teamADescription: 'Eva Maria Dias / Carla' });
    const names = kobShortAthleteNames([matchOf('m1'), other, slotOf('s')]);
    expect(kobSitsOutText(matchOf('m1'), names)).toBe('folga: Eva');
    expect(kobSitsOutText(matchOf('m1', { kobSitsOut: ['e', 'd'] }), names)).toBe('folga: Eva e Duda');
    expect(kobSitsOutText(matchOf('m1', { kobSitsOut: [] }), names)).toBe('');
    expect(kobSitsOutText(duelOf('d'), names)).toBe('');
  });

  it('lado com nome curto: o repetido na categoria leva a inicial, e a vaga diz de onde vem', () => {
    const long = matchOf('m1', { teamADescription: 'Maria Fernanda Cavalcanti / Bia Lima', teamBDescription: 'Maria Clara Fontes / Duda Reis' });
    const names = kobShortAthleteNames([long, slotOf('s'), duelOf('d')]);
    expect(kobShortSideLabel(long, 'A', 'female', names)).toBe('Maria C. / Bia');
    expect(kobShortSideLabel(long, 'B', 'female', names)).toBe('Maria F. / Duda');
    expect(kobShortSideLabel(slotOf('s'), 'A', 'female', names)).toBe('1ª e 4ª classificadas');
    expect(kobShortSideLabel(long, 'A', 'female', new Map())).toBe('Maria Fernanda Cavalcanti / Bia Lima');
  });

  it('a mesma pessoa em duas categorias não disputa o nome curto com ela mesma', () => {
    const first = matchOf('m1', { teamADescription: 'Ana Lima / Bia Reis' });
    const second = matchOf('m2', { categoryId: 'mista', kobSideA: ['a2', 'b2'], teamADescription: 'Ana Lima / Bia Reis' });
    expect(kobShortAthleteNames([first, second]).get('a')).toBe('Ana');
    expect(kobShortAthleteNames([first, second]).get('a2')).toBe('Ana');
  });

  it('W.O. não vira placar "W.O.-0" no formato; nos outros o texto segue como vem', () => {
    const walkover = { status: 'Completed', winnerId: 'kobside_a_b', resultA: 'W.O.', resultB: '0' };
    expect(kobScoreText(matchOf('m', walkover))).toBe('W.O.');
    expect(kobScoreText(matchOf('m', { status: 'Completed', sets: [{ a: 21, b: 18 }] }))).toBe(matchOf('m', { status: 'Completed', sets: [{ a: 21, b: 18 }] }).score);
    expect(kobScoreText(matchOf('m'))).toBeNull();
    const duel = duelOf('d', { ...walkover, winnerId: 'x' });
    expect(kobScoreText(duel)).toBe(duel.score);
  });

  it('nomes para leitor de tela', () => {
    expect(kobAriaNames('Ana / Bia')).toBe('Ana e Bia');
  });

  it('o fim de jogo diz quantos pontos cada atleta soma, no gênero da categoria', () => {
    expect(kobWinText(matchOf('m'), 'A', 'female', 3)).toBe('Vitória de Ana / Bia. Cada uma soma 3 pontos na tabela do Grupo B.');
    expect(kobWinText(matchOf('m', { kobStage: 2, kobGroupId: '2' }), 'B', 'male', 1)).toBe('Vitória de Carla / Duda. Cada um soma 1 ponto na tabela da segunda fase.');
  });

  it('pontos por vitória: o da geração vence o do cadastro; sem nenhum, o padrão', () => {
    const config = (pointsPerWin: number) => ({ groupCount: 1, groupSize: 5, qualifiers: 4, pointsPerWin });
    const ops = { config: config(2), groups: [], stage2Qualified: null, final: null };
    expect(kobPointsPerWin({ kobOps: ops, kobConfig: config(5) })).toBe(2);
    expect(kobPointsPerWin({ kobOps: null, kobConfig: config(5) })).toBe(5);
    expect(kobPointsPerWin(null)).toBe(3);
  });

  it('o fim da final coroa o finalista, não a parceria', () => {
    const final = matchOf('f', { matchType: 'kob_final', kobStage: null, kobGroupId: 'F', kobFinalists: { A: 'b', B: 'c' } });
    expect(kobWinText(final, 'A', 'female', 3)).toBe('Vitória de Ana / Bia. Bia é a Rainha da Praia.');
    expect(kobWinText(final, 'B', 'male', 3)).toBe('Vitória de Carla / Duda. Carla é o Rei da Praia.');
  });

  it('lista: ao vivo, agendados por horário, vagas e encerrados', () => {
    const at = (h: string) => new Date(`2027-01-16T${h}:00-03:00`);
    const ids = kobListOrder([
      matchOf('fim', { matchNumber: 1, status: 'Completed', scheduleTime: at('08:00') }),
      slotOf('vaga', { scheduleTime: at('09:00') }),
      matchOf('tarde', { matchNumber: 2, scheduleTime: at('11:00') }),
      matchOf('sem', { matchNumber: 3 }),
      matchOf('cedo', { matchNumber: 9, scheduleTime: at('10:00') }),
      matchOf('vivo', { matchNumber: 5, status: 'In Progress' }),
    ]).map((m) => m.id);
    expect(ids).toEqual(['vivo', 'cedo', 'tarde', 'sem', 'vaga', 'fim']);
  });

  it('fila: agrupa por fase e rodada, com os duelos soltos no começo', () => {
    const groups = kobScheduleGroups(
      [duelOf('d'), slotOf('f', { matchType: 'kob_final', kobStage: null, round: 1 }), slotOf('s2'), matchOf('r2'), matchOf('r1c', { round: 1, kobGroupId: 'C' }), matchOf('r1b', { round: 1 })],
      () => 'Rainha da Praia',
    );
    expect(groups.map((g) => [g.label, g.matches.map((m) => m.id)])).toEqual([
      [null, ['d']],
      ['Rainha da Praia · Classificatória · Rodada 1', ['r1c', 'r1b']],
      ['Rainha da Praia · Classificatória · Rodada 2', ['r2']],
      ['Rainha da Praia · Segunda fase · Rodada 1', ['s2']],
      ['Rainha da Praia · Final', ['f']],
    ]);
    expect(kobScheduleGroups([matchOf('r2')], () => null)[0]!.label).toBe('Classificatória · Rodada 2');
  });

  it('agenda: quem ocupa horário são os atletas, não a chave do lado', () => {
    const target = matchOf('m1');
    const other = matchOf('m2', { teamAId: 'kobside_a_e', kobSideA: ['a', 'e'], teamADescription: 'Ana / Eva', kobSideB: ['f', 'g'], teamBDescription: 'Fê / Gabi' });
    expect(matchTeamIds(target)).toEqual(['a', 'b', 'c', 'd']);
    expect(relatedMatches(target, [target, other], new Map()).map((r) => r.sharedNames)).toEqual([['Ana']]);
    expect(isReadyToSchedule(slotOf('s'))).toBeFalse();
  });

  it('reverter W.O. fala da classificação, não de chave', () => {
    const win = { ...matchOf('m'), winnerSide: 1 as const };
    expect(revertWalkoverMessage(win)).toContain('Os pontos de Ana / Bia saem da classificação.');
    expect(revertWalkoverMessage(win)).not.toContain('chave');
    const final = { ...matchOf('f', { matchType: 'kob_final', kobStage: null }), winnerSide: 1 as const };
    expect(revertWalkoverMessage(final)).toContain('O título da categoria é desfeito.');
  });
});
