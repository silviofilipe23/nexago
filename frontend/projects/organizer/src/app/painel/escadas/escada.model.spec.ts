import {
  calendarErrors,
  createPayload,
  divisionErrors,
  emptyLadderDraft,
  formatDayKey,
  groupPlan,
  groupPlanLabel,
  identityErrors,
  accountRow,
  importPayloadRows,
  isMondayKey,
  ladderStages,
  showcaseOf,
  parseImportText,
  parseLadderEntry,
  parseLadderSummary,
  publishReadiness,
  roundCalendar,
  sortEntries,
  upcomingMondays,
  withDuplicateErrors,
  type LadderEntry,
  type LadderSummary,
} from './escada.model';

const LADDER: LadderSummary = parseLadderSummary('l1', {
  name: 'Ranking Teste',
  sport: 'padel',
  status: 'draft',
  divisions: [{ id: 'masculino', label: 'Masculino', categories: ['A', 'B', 'C'] }],
  roundDurationDays: 21,
  firstRoundStartsOn: '2027-02-01',
  currentRound: 0,
});

function entry(id: string, patch: Partial<LadderEntry> = {}): LadderEntry {
  return { ...parseLadderEntry(id, { divisionId: 'masculino', category: 'A', status: 'active', name: id }), ...patch };
}

describe('escada.model · datas', () => {
  it('reconhece segunda-feira pelo calendário, sem fuso', () => {
    expect(isMondayKey('2027-02-01')).toBeTrue();
    expect(isMondayKey('2027-02-02')).toBeFalse();
    expect(isMondayKey('2027-02-30')).toBeFalse();
  });

  it('lista as próximas segundas, incluindo hoje se for segunda', () => {
    expect(upcomingMondays('2027-01-28', 2)).toEqual(['2027-02-01', '2027-02-08']);
    expect(upcomingMondays('2027-02-01', 1)).toEqual(['2027-02-01']);
  });

  it('faz as mesmas contas de prazo do servidor para 21 dias', () => {
    expect(roundCalendar('2027-02-01', 21)).toEqual({
      lastDay: '2027-02-21',
      closesOn: '2027-02-22',
      publishBy: '2027-02-02',
      proposalBy: '2027-02-05',
    });
    expect(formatDayKey('2027-02-01')).toBe('seg, 01/02/2027');
  });
});

describe('escada.model · wizard', () => {
  it('exige nome e esporte do catálogo do formato', () => {
    const draft = emptyLadderDraft('2027-02-01');
    expect(identityErrors(draft).length).toBe(1);
    expect(identityErrors({ ...draft, name: 'Ranking PVA' })).toEqual([]);
    expect(identityErrors({ ...draft, name: 'Ranking PVA', sport: 'beachVolleyball' }).length).toBe(1);
  });

  it('recusa divisão sem nome, nome repetido e categoria repetida', () => {
    const draft = emptyLadderDraft('2027-02-01');
    expect(divisionErrors(draft)).toEqual([]);
    expect(divisionErrors({ ...draft, divisions: [{ label: '', categoriesText: 'A' }] }).length).toBe(1);
    expect(
      divisionErrors({
        ...draft,
        divisions: [
          { label: 'Masculino', categoriesText: 'A' },
          { label: 'masculino', categoriesText: 'A' },
        ],
      }),
    ).toContain('Há duas divisões com o mesmo nome.');
    expect(divisionErrors({ ...draft, divisions: [{ label: 'M', categoriesText: 'A, a' }] })).toContain(
      'A divisão M tem categoria repetida.',
    );
  });

  it('só aceita segunda-feira futura e número de rodadas válido', () => {
    const draft = emptyLadderDraft('2027-02-01');
    expect(calendarErrors(draft, '2027-01-20')).toEqual([]);
    expect(calendarErrors({ ...draft, firstRoundStartsOn: '2027-02-02' }, '2027-01-20').length).toBe(1);
    expect(calendarErrors(draft, '2027-02-05').length).toBe(1);
    expect(calendarErrors({ ...draft, finalRoundText: 'quinze' }, '2027-01-20').length).toBe(1);
  });

  it('monta o payload da callable em dias e com as categorias separadas', () => {
    const payload = createPayload({
      ...emptyLadderDraft('2027-02-01'),
      name: '  Ranking PVA  ',
      divisions: [{ label: ' Masculino ', categoriesText: 'A; B ,C' }],
      finalRoundText: '15',
    });
    expect(payload).toEqual({
      name: 'Ranking PVA',
      sport: 'padel',
      divisions: [{ label: 'Masculino', categories: ['A', 'B', 'C'] }],
      firstRoundStartsOn: '2027-02-01',
      roundDurationDays: 21,
      finalRound: 15,
      acceptsNewcomers: true,
      organizationName: '',
      state: '',
      city: '',
      description: '',
      listed: true,
    });
  });
});

describe('escada.model · lista colada', () => {
  it('lê numeração da planilha, colunas e novato', () => {
    const rows = parseImportText('1. João Silva ; a\n2) Pedro\tB\n\n  Marcos Dias | C | novato', ['A', 'B', 'C']);
    expect(rows.map((r) => [r.line, r.name, r.category, r.newcomer, r.error])).toEqual([
      [1, 'João Silva', 'A', false, null],
      [2, 'Pedro', 'B', false, null],
      [4, 'Marcos Dias', 'C', true, null],
    ]);
  });

  it('marca categoria inexistente e categoria faltando quando a divisão tem mais de uma', () => {
    const rows = parseImportText('Ana ; D\nBia', ['A', 'B']);
    expect(rows[0]!.error).toContain('"D" não existe');
    expect(rows[1]!.error).toBe('Informe a categoria.');
    expect(parseImportText('Bia', ['Única'])[0]!.category).toBe('Única');
  });

  it('não deixa a mesma conta em duas linhas e aponta o nº da primeira', () => {
    const rows = parseImportText('Ana ; A\n\nAna Maria ; A', ['A']).map((r) => ({ ...r, athleteId: 'u1', athleteName: 'Ana' }));
    expect(withDuplicateErrors(rows).map((r) => r.error)).toEqual([null, 'Mesma conta do nº 1.']);
  });

  it('linha colada começa sem conta', () => {
    expect(parseImportText('Ana ; A', ['A'])[0]!.athleteId).toBeNull();
  });

  it('atleta escolhido pela busca entra com a conta e pede a categoria quando há mais de uma', () => {
    const one = accountRow({ uid: 'u9', name: 'Bia' }, ['Única'], 7);
    expect([one.line, one.name, one.athleteId, one.athleteName, one.category, one.error]).toEqual([
      7, 'Bia', 'u9', 'Bia', 'Única', null,
    ]);
    const many = accountRow({ uid: 'u9', name: 'Bia' }, ['A', 'B'], 1);
    expect([many.category, many.error]).toEqual(['', 'Informe a categoria.']);
  });

  it('manda só a conta de cada atleta, nunca o nome', () => {
    const [ana, bia] = parseImportText('Ana ; A\nBia ; B ; novo', ['A', 'B']);
    expect(
      importPayloadRows([
        { ...ana!, athleteId: 'u1', athleteName: 'Ana' },
        { ...bia!, athleteId: 'u2', athleteName: 'Bia' },
      ]),
    ).toEqual([
      { athleteId: 'u1', category: 'A', newcomer: false },
      { athleteId: 'u2', category: 'B', newcomer: true },
    ]);
  });

  it('recusa montar o envio com linha sem conta', () => {
    const [ana] = parseImportText('Ana ; A', ['A']);
    expect(() => importPayloadRows([ana!])).toThrowError(/sem conta/);
  });
});

describe('escada.model · publicar a 1ª rodada', () => {
  const four = ['a1', 'a2', 'a3', 'a4'].map((id, i) => entry(id, { position: i + 1 }));

  it('bloqueia sem 4 atletas com conta numa divisão', () => {
    const r = publishReadiness(LADDER, four.slice(0, 3), '2027-01-20');
    expect(r.canPublish).toBeFalse();
    expect(r.blocker).toContain('4 atletas com conta');
  });

  it('libera com 4 e avisa dos convites que perdem a posição', () => {
    const r = publishReadiness(LADDER, [...four, entry('inv_1', { status: 'invited', uid: null })], '2027-01-20');
    expect(r.canPublish).toBeTrue();
    expect(r.warnings[0]).toContain('1 convite ainda não foi aceito');
  });

  it('bloqueia depois do prazo e depois de publicada', () => {
    expect(publishReadiness(LADDER, four, '2027-02-03').blocker).toContain('prazo');
    expect(publishReadiness({ ...LADDER, status: 'running' }, four, '2027-01-20').canPublish).toBeFalse();
  });

  it('corta como o servidor: grupos de 5 no fim ou os últimos fora', () => {
    expect(groupPlan(6)).toEqual({ fours: 1, fives: 0, idle: 2 });
    expect(groupPlan(9)).toEqual({ fours: 1, fives: 1, idle: 0 });
    expect(groupPlan(16)).toEqual({ fours: 4, fives: 0, idle: 0 });
    expect(groupPlanLabel(groupPlan(9))).toBe('1 grupo de 4 e 1 de 5');
    expect(groupPlanLabel(groupPlan(3))).toBe('nenhum grupo');
  });

  it('avisa quando os últimos da lista ficam sem grupo', () => {
    const six = ['a1', 'a2', 'a3', 'a4', 'a5', 'a6'].map((id, i) => entry(id, { position: i + 1 }));
    expect(publishReadiness(LADDER, six, '2027-01-20').warnings).toContain(
      'Masculino: 6 atletas não fecham em grupos de 4 e 5, então os 2 últimos da lista ficam sem grupo nesta rodada.',
    );
  });

  it('ordena pela posição e deixa quem não tem posição no fim', () => {
    const list = sortEntries([entry('z', { position: null }), entry('b', { position: 2 }), entry('a', { position: 1 })]);
    expect(list.map((e) => e.id)).toEqual(['a', 'b', 'z']);
  });
});

describe('escada.model · liga', () => {
  const base = {
    status: 'running', firstRoundStartsOn: '2027-02-01', roundDurationDays: 21, currentRound: 2, finalRound: 3,
  };
  const states = (over: Record<string, unknown>) => ladderStages(parseLadderSummary('l1', { ...base, ...over })).map((s) => s.state);

  it('cada rodada é uma etapa com período e situação', () => {
    const stages = ladderStages(parseLadderSummary('l1', base));
    expect(stages.map((s) => s.state)).toEqual(['done', 'current', 'upcoming']);
    expect(stages[1]).toEqual({ round: 2, startsOn: '2027-02-22', lastDay: '2027-03-14', state: 'current' });
  });

  it('sem fim definido mostra a próxima; encerrada, só as que aconteceram', () => {
    expect(states({ finalRound: null })).toEqual(['done', 'current', 'upcoming']);
    expect(states({ status: 'draft', currentRound: 0, finalRound: null })).toEqual(['upcoming']);
    expect(states({ status: 'closed', finalRound: 5 })).toEqual(['done', 'done']);
  });

  it('sem escolha gravada, rascunho fica escondido e ranking rodando aparece', () => {
    expect(showcaseOf(parseLadderSummary('l1', { status: 'draft' })).listed).toBeFalse();
    expect(showcaseOf(parseLadderSummary('l1', { status: 'running' })).listed).toBeTrue();
    expect(showcaseOf(parseLadderSummary('l1', { status: 'running', listed: false })).listed).toBeFalse();
  });
});
