import {
  OVERALL_QUALIFIER_OPTIONS,
  defaultOverallQualifiers,
  describeByeHolders,
  describeGroupSizes,
  estimateDurationMin,
  extraQualifierOptions,
  extraQualifiersErrorMessage,
  extraQualifiersLabel,
  extraQualifiersNote,
  extraQualifiersShortLabel,
  firstRoundPairings,
  knockoutPhaseLabel,
  formatDuration,
  groupSizesFor,
  maxGroupCount,
  maxQualifiersPerGroup,
  nearestValidFormat,
  overallQualifiersLabel,
  overallQualifiersNote,
  overallSlotLabel,
  planGroupsKnockout,
  suggestGroupFormats,
} from './groups-knockout-plan';

describe('groupSizesFor', () => {
  it('divide por igual quando fecha', () => {
    expect(groupSizesFor(16, 4)).toEqual([4, 4, 4, 4]);
  });

  it('a sobra vai uma por grupo — nunca mais de 1 de diferença', () => {
    expect(groupSizesFor(14, 4)).toEqual([4, 4, 3, 3]);
    expect(groupSizesFor(10, 3)).toEqual([4, 3, 3]);
  });

  it('sem duplas ou sem grupos não há o que dividir', () => {
    expect(groupSizesFor(0, 4)).toEqual([]);
    expect(groupSizesFor(8, 0)).toEqual([]);
  });
});

describe('describeGroupSizes', () => {
  it('grupos iguais', () => {
    expect(describeGroupSizes([4, 4, 4, 4])).toBe('4 grupos de 4');
    expect(describeGroupSizes([8])).toBe('1 grupo de 8');
  });

  it('grupos desiguais', () => {
    expect(describeGroupSizes([4, 4, 3, 3])).toBe('2 grupos de 4 e 2 de 3');
    expect(describeGroupSizes([4, 3, 3])).toBe('1 grupo de 4 e 2 de 3');
  });
});

describe('describeByeHolders', () => {
  it('folgas vão primeiro para os melhores 1ºs', () => {
    expect(describeByeHolders(1, 3)).toBe('o melhor 1º colocado');
    expect(describeByeHolders(2, 3)).toBe('os 2 melhores 1ºs colocados');
  });

  it('quando cobrem todos os 1ºs, seguem para os 2ºs', () => {
    expect(describeByeHolders(4, 4)).toBe('todos os 1ºs colocados');
    expect(describeByeHolders(6, 5)).toBe('todos os 1ºs colocados e o melhor 2º colocado');
    expect(describeByeHolders(7, 5)).toBe('todos os 1ºs colocados e os 2 melhores 2ºs colocados');
  });

  it('sem folga não há o que descrever', () => {
    expect(describeByeHolders(0, 4)).toBe('');
  });
});

describe('planGroupsKnockout', () => {
  it('16 duplas, 4 grupos, 2 classificam: quartas diretas', () => {
    const plan = planGroupsKnockout(16, 4, 2);
    expect(plan.groupSizes).toEqual([4, 4, 4, 4]);
    expect(plan.groupMatches).toBe(24);
    expect(plan.qualifiers).toBe(8);
    expect(plan.byes).toBe(0);
    expect(plan.seeding).toBe('crossover');
    expect(plan.phases).toEqual([
      { label: 'Quartas', matches: 4, byes: 0 },
      { label: 'Semifinais', matches: 2, byes: 0 },
      { label: 'Final', matches: 1, byes: 0 },
    ]);
    expect(plan.thirdPlace).toBeTrue();
    expect(plan.knockoutMatches).toBe(8);
    expect(plan.totalMatches).toBe(32);
    expect(plan.eliminatedInGroups).toBe(8);
    expect(plan.minMatchesPerTeam).toBe(3);
    expect(plan.maxMatchesPerTeam).toBe(6);
    expect(plan.issue).toBeNull();
  });

  it('10 duplas, 3 grupos, 2 classificam: 6 classificados, 2 folgas nas quartas', () => {
    const plan = planGroupsKnockout(10, 3, 2);
    expect(plan.groupSizes).toEqual([4, 3, 3]);
    expect(plan.groupMatches).toBe(12);
    expect(plan.qualifiers).toBe(6);
    expect(plan.bracketSize).toBe(8);
    expect(plan.byes).toBe(2);
    expect(plan.seeding).toBe('ranked');
    expect(plan.phases).toEqual([
      { label: 'Quartas', matches: 2, byes: 2 },
      { label: 'Semifinais', matches: 2, byes: 0 },
      { label: 'Final', matches: 1, byes: 0 },
    ]);
    // 2 quartas + 2 semis + final + 3º lugar.
    expect(plan.knockoutMatches).toBe(6);
    expect(plan.totalMatches).toBe(18);
    expect(plan.issue).toBeNull();
  });

  it('3 classificados: uma semifinal, o melhor 1º espera na final, sem 3º lugar', () => {
    const plan = planGroupsKnockout(9, 3, 1);
    expect(plan.phases).toEqual([
      { label: 'Semifinais', matches: 1, byes: 1 },
      { label: 'Final', matches: 1, byes: 0 },
    ]);
    expect(plan.thirdPlace).toBeFalse();
    expect(plan.knockoutMatches).toBe(2);
  });

  it('2 classificados: só a final', () => {
    const plan = planGroupsKnockout(8, 2, 1);
    expect(plan.phases).toEqual([{ label: 'Final', matches: 1, byes: 0 }]);
    expect(plan.thirdPlace).toBeFalse();
    expect(plan.knockoutMatches).toBe(1);
  });

  it('um classificado só não forma mata-mata', () => {
    expect(planGroupsKnockout(6, 1, 1).issue).toBe('too_few_qualifiers');
  });

  it('grupo menor que o número de classificados é recusado (mesma regra do servidor)', () => {
    expect(planGroupsKnockout(6, 3, 3).issue).toBe('group_too_small');
  });

  it('menos de 2 duplas: nada a planejar', () => {
    expect(planGroupsKnockout(1, 1, 1).issue).toBe('too_few_teams');
  });
});

describe('limites dos controles', () => {
  it('no máximo um grupo para cada 2 duplas', () => {
    expect(maxGroupCount(10)).toBe(5);
    expect(maxGroupCount(3)).toBe(1);
    expect(maxGroupCount(0)).toBe(1);
  });

  it('classificados vão até o tamanho do menor grupo, como no servidor', () => {
    expect(maxQualifiersPerGroup(16, 4)).toBe(4);
    expect(maxQualifiersPerGroup(10, 3)).toBe(3);
    expect(maxQualifiersPerGroup(4, 2)).toBe(2);
    expect(maxQualifiersPerGroup(40, 2)).toBe(4);
  });

  it('2 duplas: um grupo com as duas classificadas segue publicável', () => {
    expect(maxQualifiersPerGroup(2, 1)).toBe(2);
    expect(planGroupsKnockout(2, 1, 2).issue).toBeNull();
  });
});

describe('knockoutPhaseLabel', () => {
  it('cada tamanho de fase tem um nome só — nada de rótulo repetido na mesma chave', () => {
    const labels = [32, 16, 8, 4, 2].map(knockoutPhaseLabel);
    expect(labels).toEqual(['64-avos', '32-avos', 'Oitavas', 'Quartas', 'Semifinais']);
  });
});

describe('suggestGroupFormats', () => {
  it('só sugere formato que o servidor aceita', () => {
    for (let teams = 4; teams <= 40; teams++) {
      for (const plan of suggestGroupFormats(teams)) {
        expect(plan.issue).withContext(`${teams} duplas`).toBeNull();
      }
    }
  });

  it('10 duplas: oferece 2 e 3 grupos', () => {
    const options = suggestGroupFormats(10).map((p) => `${p.groupCount}x${p.qualifiersPerGroup}`);
    expect(options).toContain('2x2');
    expect(options).toContain('3x2');
  });

  it('16 duplas: o clássico 4 grupos × 2 vem primeiro', () => {
    const [first] = suggestGroupFormats(16);
    expect(first?.groupCount).toBe(4);
    expect(first?.qualifiersPerGroup).toBe(2);
  });

  it('toda sugestão elimina alguém em todos os grupos', () => {
    for (let teams = 4; teams <= 40; teams++) {
      for (const plan of suggestGroupFormats(teams)) {
        const smallest = plan.groupSizes[plan.groupSizes.length - 1]!;
        expect(plan.qualifiersPerGroup).withContext(`${teams} duplas`).toBeLessThan(smallest);
      }
    }
  });

  it('respeita o limite e não repete combinação', () => {
    const options = suggestGroupFormats(32, 5);
    expect(options.length).toBeLessThanOrEqual(5);
    const keys = options.map((p) => `${p.groupCount}x${p.qualifiersPerGroup}`);
    expect(new Set(keys).size).toBe(keys.length);
  });

  it('poucas duplas: nenhuma sugestão em vez de sugestão quebrada', () => {
    expect(suggestGroupFormats(3)).toEqual([]);
  });
});

describe('nearestValidFormat', () => {
  it('devolve o próprio formato quando ele já vale', () => {
    const fix = nearestValidFormat(16, 4, 2);
    expect(fix?.groupCount).toBe(4);
    expect(fix?.qualifiersPerGroup).toBe(2);
  });

  it('um grupo com um classificado: sugere subir os classificados', () => {
    const fix = nearestValidFormat(6, 1, 1);
    expect(fix?.issue).toBeNull();
    expect(fix?.groupCount).toBe(1);
    expect(fix?.qualifiersPerGroup).toBe(2);
  });
});

/** MESMO gabarito de `functions/src/groups-knockout-ranked.test.ts` — a prévia
 *  desta tela é cópia da regra do servidor, e os dois specs prendem os mesmos
 *  valores para a cópia não derivar. */
describe('firstRoundPairings — gabarito do servidor', () => {
  const GOLDEN: Array<[number, number, Array<[string, string | null]>]> = [
    [2, 2, [['1º Grupo A', '2º Grupo B'], ['2º Grupo A', '1º Grupo B']]],
    [4, 2, [['1º Grupo A', '2º Grupo D'], ['1º Grupo B', '2º Grupo C'], ['1º Grupo C', '2º Grupo B'], ['1º Grupo D', '2º Grupo A']]],
    [8, 1, [['1º Grupo A', '1º Grupo H'], ['1º Grupo B', '1º Grupo G'], ['1º Grupo C', '1º Grupo F'], ['1º Grupo D', '1º Grupo E']]],
    [3, 2, [['1º · melhor campanha', null], ['2º · melhor campanha', '2º · 2ª melhor campanha'], ['1º · 2ª melhor campanha', null], ['1º · 3ª melhor campanha', '2º · 3ª melhor campanha']]],
    [3, 1, [['1º · melhor campanha', null], ['1º · 2ª melhor campanha', '1º · 3ª melhor campanha']]],
    [1, 3, [['1º Grupo A', null], ['2º Grupo A', '3º Grupo A']]],
    [5, 2, [
      ['1º · melhor campanha', null], ['2º · 3ª melhor campanha', '2º · 4ª melhor campanha'], ['1º · 4ª melhor campanha', null], ['1º · 5ª melhor campanha', null],
      ['1º · 2ª melhor campanha', null], ['2º · 2ª melhor campanha', '2º · 5ª melhor campanha'], ['1º · 3ª melhor campanha', null], ['2º · melhor campanha', null],
    ]],
  ];

  for (const [groupCount, qualifiers, expected] of GOLDEN) {
    it(`${groupCount} grupos × ${qualifiers}`, () => {
      expect(firstRoundPairings(groupCount, qualifiers).map((p) => [p.a, p.b])).toEqual(expected);
    });
  }
});

/** Modo "melhores campanhas": as K melhores de UMA classificação geral, sem
 *  olhar a colocação no grupo. Mesmo gabarito do servidor para os confrontos. */
describe('melhores campanhas (overallQualifiers)', () => {
  it('33 duplas em 6 grupos, 16 melhores campanhas: oitavas cheias, sem folga', () => {
    const plan = planGroupsKnockout(33, 6, 2, 16);
    expect(plan.groupSizes).toEqual([6, 6, 6, 5, 5, 5]);
    expect(plan.groupMatches).toBe(75);
    expect(plan.qualifiers).toBe(16);
    expect(plan.bracketSize).toBe(16);
    expect(plan.byes).toBe(0);
    expect(plan.seeding).toBe('overall');
    expect(plan.phases).toEqual([
      { label: 'Oitavas', matches: 8, byes: 0 },
      { label: 'Quartas', matches: 4, byes: 0 },
      { label: 'Semifinais', matches: 2, byes: 0 },
      { label: 'Final', matches: 1, byes: 0 },
    ]);
    expect(plan.thirdPlace).toBeTrue();
    // 15 jogos da chave + 3º lugar = K.
    expect(plan.knockoutMatches).toBe(16);
    expect(plan.totalMatches).toBe(91);
    expect(plan.eliminatedInGroups).toBe(17);
    expect(plan.minMatchesPerTeam).toBe(4);
    expect(plan.maxMatchesPerTeam).toBe(9);
    expect(plan.issue).toBeNull();
  });

  it('o total não depende dos classificados por grupo', () => {
    expect(planGroupsKnockout(33, 6, 1, 16).qualifiers).toBe(16);
    expect(planGroupsKnockout(33, 6, 4, 16).qualifiers).toBe(16);
  });

  it('a regra "grupo menor que os classificados" não bloqueia este modo', () => {
    expect(planGroupsKnockout(6, 3, 3).issue).toBe('group_too_small');
    expect(planGroupsKnockout(6, 3, 3, 4).issue).toBeNull();
  });

  it('K maior que o número de duplas bloqueia', () => {
    expect(planGroupsKnockout(12, 3, 2, 16).issue).toBe('overall_qualifiers_exceed_teams');
    expect(planGroupsKnockout(16, 4, 2, 16).issue).toBeNull();
  });

  it('K fora de potência de 2 bloqueia (o servidor recusa)', () => {
    expect(planGroupsKnockout(20, 4, 2, 6).issue).toBe('invalid_overall_qualifiers');
  });

  it('menos de 2 duplas continua sendo "nada a planejar"', () => {
    expect(planGroupsKnockout(1, 1, 1, 4).issue).toBe('too_few_teams');
  });

  it('0 ou ausente é o modo por grupo — saída idêntica à de antes', () => {
    for (const [teams, groups, perGroup] of [[16, 4, 2], [10, 3, 2], [9, 3, 1], [6, 3, 3], [1, 1, 1]] as const) {
      const before = planGroupsKnockout(teams, groups, perGroup);
      expect(planGroupsKnockout(teams, groups, perGroup, 0)).withContext(`${teams}/${groups}/${perGroup}`).toEqual(before);
      expect(before.seeding).not.toBe('overall');
      expect(firstRoundPairings(groups, perGroup, 0)).toEqual(firstRoundPairings(groups, perGroup));
    }
  });

  it('texto da vaga: o mesmo que o servidor grava na chave', () => {
    expect(overallSlotLabel(1)).toBe('Melhor campanha');
    expect(overallSlotLabel(2)).toBe('2ª melhor campanha');
    expect(overallSlotLabel(16)).toBe('16ª melhor campanha');
  });

  it('confrontos de K=16 na ordem da chave: 1×16, 8×9, 4×13, 5×12, 2×15, 7×10, 3×14, 6×11', () => {
    const ranks = (label: string | null): number => (label === 'Melhor campanha' ? 1 : Number.parseInt(label ?? '', 10));
    const pairings = firstRoundPairings(6, 2, 16);
    expect(pairings.map((p) => [ranks(p.a), ranks(p.b)])).toEqual([
      [1, 16], [8, 9], [4, 13], [5, 12], [2, 15], [7, 10], [3, 14], [6, 11],
    ]);
    expect(pairings[0]).toEqual({ a: 'Melhor campanha', b: '16ª melhor campanha' });
    expect(pairings[1]).toEqual({ a: '8ª melhor campanha', b: '9ª melhor campanha' });
  });

  it('confrontos de K=4 e K=8, sempre sem folga', () => {
    expect(firstRoundPairings(3, 2, 4).map((p) => [p.a, p.b])).toEqual([
      ['Melhor campanha', '4ª melhor campanha'],
      ['2ª melhor campanha', '3ª melhor campanha'],
    ]);
    const eight = firstRoundPairings(4, 2, 8);
    expect(eight.length).toBe(4);
    expect(eight.every((p) => p.b !== null)).toBeTrue();
    expect(eight[0]).toEqual({ a: 'Melhor campanha', b: '8ª melhor campanha' });
  });

  it('K inválido não promete confronto nenhum', () => {
    expect(firstRoundPairings(4, 2, 6)).toEqual([]);
  });

  it('opções da tela: 4, 8, 16 e 32', () => {
    expect([...OVERALL_QUALIFIER_OPTIONS]).toEqual([4, 8, 16, 32]);
  });

  it('total sugerido ao trocar de modo: o maior que ainda elimina metade das duplas', () => {
    expect(defaultOverallQualifiers(33)).toBe(16);
    expect(defaultOverallQualifiers(32)).toBe(16);
    expect(defaultOverallQualifiers(16)).toBe(8);
    expect(defaultOverallQualifiers(10)).toBe(4);
    expect(defaultOverallQualifiers(6)).toBe(4);
    expect(defaultOverallQualifiers(64)).toBe(32);
    expect(defaultOverallQualifiers(0)).toBe(4);
  });

  it('rótulo e explicação do modo', () => {
    expect(overallQualifiersLabel(16)).toBe('16 melhores campanhas');
    expect(overallQualifiersNote(16)).toBe(
      'As 16 melhores campanhas entre todos os grupos avançam; os confrontos seguem a ordem da campanha (1ª × 16ª…).',
    );
  });
});

/** Modo "N por grupo + os melhores X-ésimos" (`extraQualifiers`): Q é a
 *  colocação das vagas extras. Mesmo gabarito de
 *  `functions/src/organizer-category-ops.extra-qualifiers.test.ts`. */
describe('vagas extras (extraQualifiers)', () => {
  it('6 grupos 5/5/5/6/6/6, 2 por grupo + 4 melhores 3ºs: gabarito do servidor', () => {
    expect(firstRoundPairings(6, 3, 0, 4).map((p) => [p.a, p.b])).toEqual([
      ['1º · melhor campanha', '3º · 4ª melhor campanha'],
      ['2º · 2ª melhor campanha', '2º · 3ª melhor campanha'],
      ['1º · 4ª melhor campanha', '3º · melhor campanha'],
      ['1º · 5ª melhor campanha', '2º · 6ª melhor campanha'],
      ['1º · 2ª melhor campanha', '3º · 3ª melhor campanha'],
      ['2º · melhor campanha', '2º · 4ª melhor campanha'],
      ['1º · 3ª melhor campanha', '3º · 2ª melhor campanha'],
      ['1º · 6ª melhor campanha', '2º · 5ª melhor campanha'],
    ]);
  });

  it('o plano de 33 duplas: 16 classificados, oitavas cheias, 75 + 16 jogos', () => {
    const plan = planGroupsKnockout(33, 6, 3, 0, 4);
    expect(plan.groupSizes).toEqual([6, 6, 6, 5, 5, 5]);
    expect(plan.issue).toBeNull();
    expect(plan.seeding).toBe('extra');
    expect(plan.extraQualifiers).toBe(4);
    expect(plan.qualifiers).toBe(16);
    expect(plan.byes).toBe(0);
    expect(plan.groupMatches).toBe(75);
    expect(plan.knockoutMatches).toBe(16);
    expect(plan.eliminatedInGroups).toBe(17);
  });

  it('recusa o que o servidor recusa', () => {
    expect(planGroupsKnockout(33, 6, 3, 0, 3).issue).toBe('extra_qualifiers_unbalanced');
    expect(planGroupsKnockout(10, 2, 3, 0, 2).issue).toBe('invalid_extra_qualifiers');
    expect(planGroupsKnockout(12, 3, 1, 0, 1).issue).toBe('invalid_extra_qualifiers');
    // 6 grupos de 2: 2 diretos cabem, mas nenhum grupo tem 3º.
    expect(planGroupsKnockout(12, 6, 3, 0, 4).issue).toBe('extra_qualifiers_group_too_small');
    expect(firstRoundPairings(6, 3, 0, 3)).toEqual([]);
  });

  it('melhores campanhas vence as vagas extras, como no servidor', () => {
    const plan = planGroupsKnockout(33, 6, 3, 16, 4);
    expect(plan.seeding).toBe('overall');
    expect(plan.extraQualifiers).toBe(0);
  });

  it('sem vagas extras, Q é o "por grupo" de sempre', () => {
    expect(planGroupsKnockout(33, 6, 3).seeding).toBe('ranked');
    expect(planGroupsKnockout(33, 6, 3).extraQualifiers).toBe(0);
  });

  it('só oferece combinações que fecham a chave nos grupos atuais', () => {
    expect(extraQualifierOptions(33, 6)).toEqual([
      { qualifiersPerGroup: 2, extraQualifiers: 2 },
      { qualifiersPerGroup: 3, extraQualifiers: 4 },
    ]);
    expect(extraQualifierOptions(12, 3)).toEqual([
      { qualifiersPerGroup: 2, extraQualifiers: 1 },
      { qualifiersPerGroup: 3, extraQualifiers: 2 },
    ]);
    // Total já em potência de 2 por grupo: não sobra vaga extra.
    expect(extraQualifierOptions(16, 4)).toEqual([]);
    expect(extraQualifierOptions(8, 1)).toEqual([]);
    // 2 grupos: X teria de ser 1, e 2 × N + 1 nunca é potência de 2.
    expect(extraQualifierOptions(8, 2)).toEqual([]);
  });

  it('erro do servidor vira a mesma mensagem da prévia', () => {
    const err = { message: 'cru', details: { reason: 'extra_qualifiers_unbalanced', qualifiersPerGroup: 3, extraQualifiers: 3, groupCount: 6 } };
    expect(extraQualifiersErrorMessage(err)).toBe(
      '6 grupos × 2 + 3 = 15 classificados: o total precisa ser 4, 8, 16 ou 32 para o mata-mata fechar sem folgas.',
    );
    expect(extraQualifiersErrorMessage({ message: 'Total inválido.', details: { reason: 'invalid_extra_qualifiers' } })).toBe('Total inválido.');
    expect(extraQualifiersErrorMessage({ message: 'outro', details: { reason: 'bracket_has_results' } })).toBeNull();
    expect(extraQualifiersErrorMessage(new Error('sem details'))).toBeNull();
  });

  it('rótulos', () => {
    expect(extraQualifiersLabel(3, 4)).toBe('2 por grupo + 4 melhores 3ºs');
    expect(extraQualifiersLabel(2, 1)).toBe('1 por grupo + o melhor 2º');
    expect(extraQualifiersShortLabel(3, 4)).toBe('melhores 3ºs');
    expect(extraQualifiersNote(3, 4)).toBe(
      'Os 2 primeiros de cada grupo passam direto; os 4 melhores 3ºs colocados entre os grupos também avançam (aproveitamento, saldo de sets e de pontos).',
    );
  });
});

describe('duração estimada', () => {
  it('jogos × duração ÷ quadras, arredondando a última leva pra cima', () => {
    expect(estimateDurationMin(32, 30, 4)).toBe(240);
    expect(estimateDurationMin(18, 30, 4)).toBe(150);
  });

  it('sem quadra cadastrada conta uma', () => {
    expect(estimateDurationMin(10, 30, 0)).toBe(300);
  });

  it('formata em horas e minutos', () => {
    expect(formatDuration(240)).toBe('4h');
    expect(formatDuration(150)).toBe('2h30');
    expect(formatDuration(45)).toBe('45 min');
  });
});
