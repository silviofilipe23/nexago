import {
  isKingOfBeachFormat,
  isKingOfBeachMatchType,
  kobCategoryOpsFrom,
  kobConfigFromRaw,
  kobPhaseLabel,
  kobPhaseOrder,
  kobRoundLabel,
  kobSideIds,
  kobSideOfAthlete,
  kobSideText,
  kobSlotText,
  kobStateFrom,
  kobWords,
} from '@nexago/king-of-beach';

/** O módulo compartilhado não tem projeto de teste próprio (o Karma só enxerga `src` de cada
 *  portal): a leitura que o portal do atleta usa é coberta daqui. */
describe('Rei/Rainha da Praia — leitura da partida', () => {
  it('reconhece o tipo de partida do formato em qualquer grafia', () => {
    expect(isKingOfBeachMatchType('kob_round')).toBeTrue();
    expect(isKingOfBeachMatchType('KOB_FINAL')).toBeTrue();
    expect(isKingOfBeachMatchType(' Kob Round ')).toBeTrue();
    expect(isKingOfBeachMatchType('final')).toBeFalse();
    expect(isKingOfBeachMatchType('group')).toBeFalse();
  });

  it('devolve null para partida de outro formato', () => {
    expect(kobStateFrom('quarterfinal', { kobSideA: ['a', 'b'] })).toBeNull();
  });

  it('lê elenco, folga, grupo e fase de uma partida de rodada', () => {
    const state = kobStateFrom('kob_round', {
      kobStage: 1,
      kobGroupId: 'B',
      kobSideA: ['a1', 'a4'],
      kobSideB: ['a2', 'a3'],
      kobSitsOut: ['a5'],
    });
    expect(state).toEqual({
      stage: 1,
      groupId: 'B',
      sideA: ['a1', 'a4'],
      sideB: ['a2', 'a3'],
      sitsOut: ['a5'],
      slots: null,
      finalists: null,
      isFinal: false,
      isPlaceholder: false,
    });
  });

  it('trata como vaga a partida sem os dois atletas de cada lado', () => {
    const state = kobStateFrom('kob_round', { kobStage: 2, kobSlots: { A: ['1º classificado', '4º classificado'], B: ['2º classificado', '3º classificado'] } });
    expect(state?.isPlaceholder).toBeTrue();
    expect(state?.sideA).toEqual([]);
    expect(state?.slots?.A).toEqual(['1º classificado', '4º classificado']);
  });

  it('lê a final com os finalistas de cada lado', () => {
    const state = kobStateFrom('kob_final', { kobSideA: ['a1', 'a3'], kobSideB: ['a4', 'a2'], kobFinalists: { A: 'a1', B: 'a4' } });
    expect(state?.isFinal).toBeTrue();
    expect(state?.stage).toBeNull();
    expect(state?.finalists).toEqual({ A: 'a1', B: 'a4' });
  });
});

describe('Rei/Rainha da Praia — rótulos e lados', () => {
  it('nomeia cada fase sem expor o código do tipo de partida', () => {
    expect(kobRoundLabel({ isFinal: false, stage: 1, groupId: 'A' }, 2)).toBe('Classificatória · Grupo A · Rodada 2');
    expect(kobRoundLabel({ isFinal: false, stage: 2, groupId: '2' }, 3)).toBe('Segunda fase · Rodada 3');
    expect(kobRoundLabel({ isFinal: false, stage: 2, groupId: 'B' }, 1)).toBe('Segunda fase · Grupo B · Rodada 1');
    expect(kobRoundLabel({ isFinal: false, stage: 3, groupId: '3' }, 2)).toBe('Terceira fase · Rodada 2');
    expect(kobRoundLabel({ isFinal: true, stage: null, groupId: '' }, 1)).toBe('Final');
    expect(kobPhaseLabel({ isFinal: false, stage: 1 })).toBe('Classificatória');
  });

  it('ordena as fases de grupos pelo número e a final depois de todas', () => {
    expect(kobPhaseOrder({ isFinal: false, stage: 1 })).toBe(1);
    expect(kobPhaseOrder({ isFinal: false, stage: 2 })).toBe(2);
    expect(kobPhaseOrder({ isFinal: false, stage: 5 })).toBe(5);
    expect(kobPhaseOrder({ isFinal: true, stage: null })).toBe(6);
  });

  it('acha o lado do atleta pelo elenco da rodada', () => {
    const state = { sideA: ['a1', 'a4'], sideB: ['a2', 'a3'] };
    expect(kobSideOfAthlete(state, new Set(['a4']))).toBe('A');
    expect(kobSideOfAthlete(state, new Set(['a2']))).toBe('B');
    expect(kobSideOfAthlete(state, new Set(['a9']))).toBeNull();
    expect(kobSideIds(state, 'B')).toEqual(['a2', 'a3']);
  });

  it('vaga não é de ninguém, nem de quem tem id vazio', () => {
    expect(kobSideOfAthlete({ sideA: [], sideB: [] }, new Set(['a1', '']))).toBeNull();
  });

  it('as vagas por colocação no grupo também concordam com o gênero', () => {
    expect(kobSlotText('1º do Grupo A', 'female')).toBe('1ª do Grupo A');
    expect(kobSlotText('1º melhor 3º', 'female')).toBe('1ª melhor 3ª');
    expect(kobSlotText('1º melhor 3º', 'male')).toBe('1º melhor 3º');
    expect(kobSideText('1º do Grupo A / 2º do Grupo D', 'female')).toBe('1ª do Grupo A / 2ª do Grupo D');
  });

  it('reescreve o rótulo da vaga no gênero da categoria', () => {
    expect(kobSideText('1º classificado / 4º classificado', 'female')).toBe('1ª e 4ª classificadas');
    expect(kobSideText('1º classificado / 4º classificado', 'male')).toBe('1º e 4º classificados');
    expect(kobSideText('1º da 2ª fase / parceiro', 'female')).toBe('1ª da 2ª fase e parceira');
    expect(kobSideText('Ana / Bia', 'female')).toBe('Ana / Bia');
    expect(kobWords('female').fullTitle).toBe('Rainha da Praia');
    expect(kobWords('male').fullTitle).toBe('Rei da Praia');
  });
});

describe('Rei/Rainha da Praia — plano da categoria', () => {
  it('reconhece o formato como o cadastro grava e nas variações antigas', () => {
    expect(isKingOfBeachFormat('king_of_beach')).toBeTrue();
    expect(isKingOfBeachFormat('King Of Beach')).toBeTrue();
    expect(isKingOfBeachFormat('king-of-beach')).toBeTrue();
    expect(isKingOfBeachFormat('single_elimination')).toBeFalse();
    expect(isKingOfBeachFormat(null)).toBeFalse();
  });

  it('completa com o padrão do formato o campo que falta na config', () => {
    expect(kobConfigFromRaw({ groupCount: 1, qualifiers: 0 })).toEqual({ groupCount: 1, groupSize: 4, qualifiers: 0, pointsPerWin: 3 });
    expect(kobConfigFromRaw(null)).toBeNull();
  });

  it('lê grupos, retrato da segunda fase e da final de categoryOps', () => {
    const ops = kobCategoryOpsFrom(
      {
        c1: {
          bracketConfig: { groupCount: 2, groupSize: 4, qualifiers: 4, pointsPerWin: 3 },
          groupsPreview: [
            { id: 'A', teamIds: ['a1', 'a2', 'a3', 'a4'] },
            { id: '', teamIds: ['x'] },
          ],
          kobStage2: { qualified: ['a1', 'b1', 'a2', 'b2'] },
          kobFinal: { finalists: ['a1', 'b1'], partners: ['a2', 'b2'], third: 'a3' },
        },
      },
      'c1',
    );
    expect(ops?.config?.qualifiers).toBe(4);
    expect(ops?.groups).toEqual([{ id: 'A', teamIds: ['a1', 'a2', 'a3', 'a4'] }]);
    expect(ops?.builtStages).toEqual([{ stage: 2, qualified: ['a1', 'b1', 'a2', 'b2'], groups: [{ id: '2', teamIds: ['a1', 'b1', 'a2', 'b2'] }] }]);
    expect(ops?.final).toEqual({ finalists: ['a1', 'b1'], partners: ['a2', 'b2'], third: 'a3' });
  });

  it('categoria sem nada gravado não tem plano de operação', () => {
    expect(kobCategoryOpsFrom({}, 'c1')).toBeNull();
    expect(kobCategoryOpsFrom({ c1: {} }, 'c1')).toEqual({ config: null, groups: [], builtStages: [], final: null });
  });
});
