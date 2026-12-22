import { kobErrorDetails, kobRoundLabel, kobStateFrom } from './kob';
import {
  buildBracketColumns,
  matchesWithTeamNames,
  rawMatchFromDoc,
  teamIdsForNameJoin,
  type TournamentMatch,
} from './matches-repository';

/** Partida do Rei/Rainha da Praia: `teamAId`/`teamBId` são chaves de lado sintéticas, sem
 *  doc em `teams`. O nome vem da descrição e o elenco real, de `kob`. */
function kobDoc(extra: Record<string, unknown> = {}): Record<string, unknown> {
  return {
    tournamentId: 't1',
    categoryId: 'rei-open',
    matchType: 'kob_round',
    kobStage: 1,
    kobGroupId: 'B',
    round: 2,
    matchNumber: 5,
    isGroupMatch: false,
    poolId: '',
    teamAId: 'kobside_a_b',
    teamBId: 'kobside_c_d',
    teamADescription: 'Ana / Bia',
    teamBDescription: 'Carla / Duda',
    kobSideA: ['a', 'b'],
    kobSideB: ['c', 'd'],
    kobTeamIds: ['a', 'b', 'c', 'd'],
    kobSitsOut: ['e'],
    status: 'scheduled',
    ...extra,
  };
}

/** Vaga da segunda fase: sem elenco, só os rótulos de quem vai ocupar cada lado. */
function slotDoc(extra: Record<string, unknown> = {}): Record<string, unknown> {
  return kobDoc({
    kobStage: 2,
    kobGroupId: '2',
    round: 1,
    teamAId: '',
    teamBId: '',
    teamADescription: '1º classificado / 4º classificado',
    teamBDescription: '2º classificado / 3º classificado',
    kobSideA: [],
    kobSideB: [],
    kobTeamIds: [],
    kobSitsOut: [],
    kobSlots: { A: ['1º classificado', '4º classificado'], B: ['2º classificado', '3º classificado'] },
    ...extra,
  });
}

function finalDoc(extra: Record<string, unknown> = {}): Record<string, unknown> {
  return kobDoc({ matchType: 'kob_final', kobStage: null, kobGroupId: 'F', round: 1, matchNumber: 10, kobSitsOut: [], ...extra });
}

function matchOf(id: string, data: Record<string, unknown>, names = new Map<string, string>()): TournamentMatch {
  return matchesWithTeamNames([rawMatchFromDoc(id, data)], names)[0]!;
}

describe('partida do Rei/Rainha da Praia no repositório', () => {
  it('carrega o elenco da fase 1 em `kob`', () => {
    const m = matchOf('m1', kobDoc());
    expect(m.kob).toEqual({
      stage: 1,
      groupId: 'B',
      sideA: ['a', 'b'],
      sideB: ['c', 'd'],
      sitsOut: ['e'],
      slots: null,
      finalists: null,
      isFinal: false,
      isPlaceholder: false,
    });
    expect(m.teamAId).toBe('kobside_a_b');
  });

  it('usa a descrição como nome do lado', () => {
    const m = matchOf('m1', kobDoc());
    expect(m.team1Label).toBe('Ana / Bia');
    expect(m.team2Label).toBe('Carla / Duda');
  });

  it('não busca a chave de lado em `teams`, só as equipes de duelo', () => {
    const rows = [
      rawMatchFromDoc('m1', kobDoc()),
      rawMatchFromDoc('d1', { matchType: 'group', poolId: 'A', teamAId: 'x', teamBId: 'y' }),
    ];
    expect(teamIdsForNameJoin(rows)).toEqual(['x', 'y']);
  });

  it('mostra a vaga pelo rótulo, sem elenco', () => {
    const m = matchOf('v1', slotDoc());
    expect(m.kob?.isPlaceholder).toBeTrue();
    expect(m.kob?.slots).toEqual({ A: ['1º classificado', '4º classificado'], B: ['2º classificado', '3º classificado'] });
    expect(m.team1Label).toBe('1º classificado / 4º classificado');
  });

  it('monta o rótulo da vaga por `kobSlots` quando falta a descrição', () => {
    const m = matchOf('v1', slotDoc({ teamADescription: '', teamBDescription: '' }));
    expect(m.team1Label).toBe('1º classificado / 4º classificado');
    expect(m.team2Label).toBe('2º classificado / 3º classificado');
  });

  it('lê os finalistas da final preenchida', () => {
    const m = matchOf('f1', finalDoc({ kobFinalists: { A: 'a', B: 'c' } }));
    expect(m.kob?.isFinal).toBeTrue();
    expect(m.kob?.stage).toBeNull();
    expect(m.kob?.finalists).toEqual({ A: 'a', B: 'c' });
  });

  it('resolve o lado vencedor pela chave de lado', () => {
    expect(matchOf('m1', kobDoc({ status: 'completed', winnerId: 'kobside_c_d' })).winnerSide).toBe(2);
  });

  it('deixa a partida de duelo sem `kob` e com o nome da equipe primeiro', () => {
    const m = matchOf(
      'd1',
      { matchType: 'group', poolId: 'A', teamAId: 'x', teamBId: 'y', teamADescription: '1º Grupo A' },
      new Map([['x', 'Time X']]),
    );
    expect(m.kob).toBeNull();
    expect(m.team1Label).toBe('Time X');
    expect(m.team2Label).toBe('A definir');
    expect(kobStateFrom('koc_round', {})).toBeNull();
  });

  it('tolera campos ausentes ou malformados', () => {
    const state = kobStateFrom('kob_round', { kobSideA: ['a', 7, ' '], kobSlots: { A: ['só um'] }, kobFinalists: { A: 'a' } });
    expect(state?.sideA).toEqual(['a']);
    expect(state?.slots).toBeNull();
    expect(state?.finalists).toBeNull();
    expect(state?.stage).toBeNull();
    expect(state?.isPlaceholder).toBeTrue();
  });
});

describe('rótulos do Rei/Rainha da Praia', () => {
  it('nomeia cada fase', () => {
    expect(kobRoundLabel(kobStateFrom('kob_round', kobDoc())!, 2)).toBe('Classificatória · Grupo B · Rodada 2');
    expect(kobRoundLabel(kobStateFrom('kob_round', slotDoc())!, 1)).toBe('Segunda fase · Rodada 1');
    expect(kobRoundLabel(kobStateFrom('kob_final', finalDoc())!, 1)).toBe('Final');
  });

  it('usa o rótulo na rodada da partida', () => {
    expect(rawMatchFromDoc('m1', kobDoc()).round).toBe('Classificatória · Grupo B · Rodada 2');
    expect(rawMatchFromDoc('f1', finalDoc()).round).toBe('Final');
  });

  it('separa as colunas por fase, em ordem e sem o identificador cru', () => {
    const columns = buildBracketColumns([
      matchOf('f1', finalDoc()),
      matchOf('v1', slotDoc()),
      matchOf('m1', kobDoc({ round: 5 })),
      matchOf('m2', kobDoc({ round: 1, matchNumber: 1 })),
    ]);
    expect(columns.map((c) => c.label)).toEqual(['Classificatória', 'Segunda fase', 'Final']);
    expect(columns[0]!.matches.map((m) => m.id)).toEqual(['m2', 'm1']);
  });
});

describe('kobErrorDetails', () => {
  it('lê motivo, empates e ordem proposta', () => {
    const error = { code: 'functions/failed-precondition', message: 'x', details: { reason: 'kob_cut_tie', ties: [['a', 'b']], proposed: ['c', 'a', 'b'] } };
    expect(kobErrorDetails(error)).toEqual({ reason: 'kob_cut_tie', ties: [['a', 'b']], proposed: ['c', 'a', 'b'] });
  });

  it('devolve vazio quando não há detalhes', () => {
    const empty = { reason: null, ties: [], proposed: [] };
    expect(kobErrorDetails(new Error('rede'))).toEqual(empty);
    expect(kobErrorDetails(null)).toEqual(empty);
    expect(kobErrorDetails({ details: { reason: 3, ties: 'x', proposed: null } })).toEqual(empty);
  });
});
