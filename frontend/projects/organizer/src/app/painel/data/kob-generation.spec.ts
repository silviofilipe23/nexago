import {
  clampKobQualifiers,
  friendlyKobGenerationError,
  kobFieldNotice,
  kobGenerationError,
  kobGenerationErrorMessage,
  kobGenerationPlan,
  kobQualifierOptions,
  kobRoundsPreview,
  maxKobGroupCount,
  moveKobAthlete,
  proposeKobGeneration,
  redistributeKobGroups,
  type KobGenerationDraft,
} from './kob-generation';
import type { KobDraftConfig } from './tournament-create.model';

const ids = (count: number): string[] => Array.from({ length: count }, (_, i) => `t${i + 1}`);

const planned = (over: Partial<KobDraftConfig> = {}): KobDraftConfig => ({
  groupCount: 3,
  groupSize: 4,
  qualifiers: 4,
  pointsPerWin: 3,
  ...over,
});

describe('proposeKobGeneration', () => {
  it('13 pagos para 3 grupos de 4: divide 5, 4 e 4 em serpentina', () => {
    const draft = proposeKobGeneration(ids(13), planned())!;

    expect(draft.sizes).toEqual([5, 4, 4]);
    expect(draft.qualifiers).toBe(4);
    expect(draft.groups).toEqual([
      { id: 'A', teamIds: ['t1', 't6', 't7', 't12', 't13'] },
      { id: 'B', teamIds: ['t2', 't5', 't8', 't11'] },
      { id: 'C', teamIds: ['t3', 't4', 't9', 't10'] },
    ]);
  });

  it('pagos iguais ao planejado mantêm a divisão', () => {
    expect(proposeKobGeneration(ids(12), planned())!.sizes).toEqual([4, 4, 4]);
  });

  it('poucos pagos para os grupos planejados: propõe menos grupos', () => {
    expect(proposeKobGeneration(ids(9), planned())!.sizes).toEqual([5, 4]);
  });

  it('pagos demais para os grupos planejados: propõe mais grupos', () => {
    expect(proposeKobGeneration(ids(13), planned({ groupCount: 1, groupSize: 8 }))!.sizes).toEqual([7, 6]);
  });

  it('nunca propõe grupo fora de 4 a 8', () => {
    for (let count = 4; count <= 60; count++) {
      for (let groupCount = 1; groupCount <= 8; groupCount++) {
        const draft = proposeKobGeneration(ids(count), planned({ groupCount }))!;
        expect(kobGenerationError(draft, ids(count))).withContext(`${count} em ${groupCount}`).toBeNull();
      }
    }
  });

  it('rebaixa os classificados para o maior número abaixo do total', () => {
    expect(proposeKobGeneration(ids(6), planned({ groupCount: 1, groupSize: 8, qualifiers: 6 }))!.qualifiers).toBe(5);
  });

  it('com 4 pagos não cabe segunda fase', () => {
    const draft = proposeKobGeneration(ids(4), planned({ groupCount: 1 }))!;
    expect(draft.sizes).toEqual([4]);
    expect(draft.qualifiers).toBe(0);
  });

  it('"sem segunda fase" não sobrevive a mais de um grupo', () => {
    expect(proposeKobGeneration(ids(9), planned({ groupCount: 1, groupSize: 8, qualifiers: 0 }))!.qualifiers).toBe(4);
  });

  it('menos de 4 pagos não gera proposta', () => {
    expect(proposeKobGeneration(ids(3), planned())).toBeNull();
  });
});

describe('grupos e classificados', () => {
  it('o máximo de grupos sempre fecha', () => {
    expect(maxKobGroupCount(13)).toBe(3);
    expect(maxKobGroupCount(8)).toBe(2);
    expect(maxKobGroupCount(7)).toBe(1);
  });

  it('oferece de 4 a 8 classificados, menos que o total; "sem segunda fase" só com um grupo', () => {
    expect(kobQualifierOptions(13, 3)).toEqual([4, 5, 6, 7, 8]);
    expect(kobQualifierOptions(6, 1)).toEqual([0, 4, 5]);
    expect(kobQualifierOptions(4, 1)).toEqual([0]);
    expect(kobQualifierOptions(8, 2)).toEqual([4, 5, 6, 7]);
  });

  it('prende os classificados às opções', () => {
    expect(clampKobQualifiers(8, 8, 2)).toBe(7);
    expect(clampKobQualifiers(0, 8, 2)).toBe(4);
    expect(clampKobQualifiers(0, 6, 1)).toBe(0);
  });

  it('mover troca o tamanho dos dois grupos sem mutar o rascunho', () => {
    const draft = proposeKobGeneration(ids(13), planned())!;
    const snapshot = structuredClone(draft);

    const moved = moveKobAthlete(draft, 't8', 'A');

    expect(moved.sizes).toEqual([6, 3, 4]);
    expect(moved.groups[0]!.teamIds.at(-1)).toBe('t8');
    expect(moved.groups[1]!.teamIds).toEqual(['t2', 't5', 't11']);
    expect(draft).toEqual(snapshot);
  });

  it('mover para o próprio grupo não muda nada', () => {
    const draft = proposeKobGeneration(ids(13), planned())!;
    expect(moveKobAthlete(draft, 't1', 'A')).toBe(draft);
  });
});

describe('kobGenerationError', () => {
  const valid = (): KobGenerationDraft => proposeKobGeneration(ids(13), planned())!;

  it('aceita o rascunho proposto', () => {
    expect(kobGenerationError(valid(), ids(13))).toBeNull();
  });

  it('nomeia o grupo que saiu de 4 a 8', () => {
    expect(kobGenerationError(moveKobAthlete(valid(), 't8', 'A'), ids(13))).toBe(
      'O Grupo B está com 3 atletas. Cada grupo precisa de 4 a 8: mude a quantidade de grupos ou mova atletas.',
    );
  });

  it('explica a quantidade de grupos que não fecha e diz quantos usar', () => {
    expect(kobGenerationError(redistributeKobGroups(ids(13), 1, 4), ids(13))).toBe(
      '13 atletas em 1 grupo não fecha: cada grupo precisa de 4 a 8. Use de 2 a 3 grupos.',
    );
    expect(kobGenerationError(redistributeKobGroups(ids(9), 1, 4), ids(9))).toBe(
      '9 atletas em 1 grupo não fecha: cada grupo precisa de 4 a 8. Use 2 grupos.',
    );
  });

  it('recusa grupos que não batem com os pagos', () => {
    expect(kobGenerationError(valid(), ids(14))).toContain('não batem com as inscrições pagas');
  });

  it('recusa atleta repetido', () => {
    const draft = valid();
    const repeated = {
      ...draft,
      groups: draft.groups.map((g) => (g.id === 'B' ? { ...g, teamIds: ['t1', 't2', 't5', 't8'] } : g)),
    };
    expect(kobGenerationError(repeated, ids(13))).toContain('mais de um grupo');
  });

  it('recusa classificados fora da regra', () => {
    const eight = proposeKobGeneration(ids(8), planned({ groupCount: 2 }))!;
    expect(kobGenerationError({ ...eight, qualifiers: 8 }, ids(8))).toContain('menos que o total');
    expect(kobGenerationError({ ...eight, qualifiers: 3 }, ids(8))).toContain('de 4 a 8');
    expect(kobGenerationError({ ...eight, qualifiers: 0 }, ids(8))).toContain('um grupo só');
  });
});

describe('kobRoundsPreview', () => {
  const names = new Map([
    ['a', 'Ana Lima'],
    ['b', 'Bia Costa'],
    ['c', 'Carla Dias'],
    ['d', 'Duda Reis'],
    ['e', 'Eva Melo'],
  ]);

  it('grupo de 5: cinco rodadas, uma folga em cada, lados com o primeiro nome', () => {
    const rounds = kobRoundsPreview({ id: 'A', teamIds: ['a', 'b', 'c', 'd', 'e'] }, names);

    expect(rounds.map((r) => r.round)).toEqual([1, 2, 3, 4, 5]);
    expect(rounds[0]).toEqual({ round: 1, sideA: 'Bia / Eva', sideB: 'Carla / Duda', sitsOut: ['Ana'] });
    expect(rounds.every((r) => r.sitsOut.length === 1)).toBeTrue();
  });

  it('primeiro nome repetido no grupo leva a inicial do sobrenome', () => {
    const twins = new Map([...names, ['b', 'Ana Souza']]);
    const rounds = kobRoundsPreview({ id: 'A', teamIds: ['a', 'b', 'c', 'd'] }, twins);
    expect(rounds[1]!.sideA).toBe('Ana L. / Ana S.');
  });

  it('grupo fora de 4 a 8 não tem rodízio', () => {
    expect(kobRoundsPreview({ id: 'A', teamIds: ['a', 'b', 'c'] }, names)).toEqual([]);
  });
});

describe('textos da geração', () => {
  it('aviso só quando os pagos diferem do planejado', () => {
    expect(kobFieldNotice(12, planned(), redistributeKobGroups(ids(12), 3, 4), 'female')).toBeNull();
    expect(kobFieldNotice(13, planned(), redistributeKobGroups(ids(13), 3, 4), 'female')).toEqual({
      title: 'Pagaram 13 atletas. O planejado eram 12.',
      text: 'Refizemos a divisão da forma mais parelha: 5 · 4 · 4. No grupo de 5 cada atleta joga 4 vezes; nos de 4, joga 3. Por isso a melhor 2ª sai da média por jogo.',
    });
  });

  it('depois de mover atleta, o aviso descreve a divisão que está na tela', () => {
    const start = redistributeKobGroups(ids(13), 3, 4);
    const uneven = moveKobAthlete(start, start.groups[1]!.teamIds.at(-1)!, 'A');
    expect(kobFieldNotice(13, planned(), uneven, 'female')?.text).toBe('Com as suas mudanças, a divisão está assim: 6 · 3 · 4.');
    const swapped = moveKobAthlete(start, start.groups[0]!.teamIds.at(-1)!, 'C');
    expect(kobFieldNotice(13, planned(), swapped, 'female')?.text).toBe(
      'Com as suas mudanças, a divisão está assim: 4 · 4 · 5. No grupo de 5 cada atleta joga 4 vezes; nos de 4, joga 3. Por isso a melhor 2ª sai da média por jogo.',
    );
  });

  it('sem diferença de jogos por atleta, o aviso não fala em média', () => {
    expect(kobFieldNotice(11, planned({ groupCount: 2 }), redistributeKobGroups(ids(11), 2, 5), 'male')?.text).toBe(
      'Refizemos a divisão da forma mais parelha: 6 · 5. Cada atleta joga 4 vezes.',
    );
  });

  it('conta os jogos de cada fase', () => {
    const plan = kobGenerationPlan(redistributeKobGroups(ids(13), 3, 4));
    expect(plan.total).toBe(15);
    expect(plan.rows.map((r) => [r.label, r.games])).toEqual([
      ['Classificatória', 11],
      ['Segunda fase', 3],
      ['Final', 1],
    ]);
    expect(plan.rows[0]!.detail).toBe('A: 5 · B: 3 · C: 3');
  });

  it('sem segunda fase a linha some do plano', () => {
    const plan = kobGenerationPlan(redistributeKobGroups(ids(5), 1, 0));
    expect(plan.rows.map((r) => r.label)).toEqual(['Classificatória', 'Final']);
    expect(plan.total).toBe(6);
  });
});

describe('erros da callable', () => {
  const REASONS = ['kob_field_too_small', 'kob_invalid_layout', 'kob_invalid_qualifiers', 'kob_format_mismatch'];

  it('cada recusa tem a sua mensagem, sem nome de código', () => {
    const messages = REASONS.map(kobGenerationErrorMessage);
    expect(new Set(messages).size).toBe(REASONS.length);
    for (const message of [...messages, kobGenerationErrorMessage(undefined)]) expect(message).not.toMatch(/kob/i);
  });

  it('usa o motivo quando existe e nunca mostra o erro cru', () => {
    expect(friendlyKobGenerationError({ message: 'x', details: { reason: 'kob_invalid_qualifiers' } })).toBe(
      kobGenerationErrorMessage('kob_invalid_qualifiers'),
    );
    expect(friendlyKobGenerationError({ code: 'functions/internal', message: 'INTERNAL' })).toBe(kobGenerationErrorMessage(undefined));
    expect(friendlyKobGenerationError({ code: 'functions/permission-denied', message: 'x' })).toContain('permissão');
  });
});
