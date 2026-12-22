import type { TournamentMatch } from '../data/matches-repository';
import { KOB_NAMES, kobBuilt, kobFinalMatch, kobGroup, kobSlotMatches, kobStageMatches, type KobResult } from './kob-fases.fixtures';
import { buildKobCategoryView, kobTieOrders, type KobCategoryView } from './kob-fases';
import { kobTieView } from './kob-corte-text';
import { joinNames, kobShortNames } from './kob-fases-format';
import {
  kobBestPlaceCard,
  kobBuildErrorMessage,
  kobCollapsedLine,
  kobDriftSide,
  kobGameRow,
  kobPlacementText,
  kobQualifiedList,
  kobRowNote,
  kobStageLead,
} from './kob-fases-text';
import { kobFooter, kobTrail } from './kob-fases-trilho';

const FIRST_WINS: KobResult[] = [[21, 10], [21, 12], [21, 14]];
const DEAD_GROUP: KobResult[] = ['B', 'A', 'A'];
const A = kobGroup('A');
const B = kobGroup('B');
const C = kobGroup('C');

function view(matches: TournamentMatch[], over: { qualifiers?: number; groups?: typeof A[]; stage2?: string[] } = {}): KobCategoryView {
  const groups = over.groups ?? [A, B];
  return buildKobCategoryView({
    config: { groupCount: groups.length, groupSize: 4, qualifiers: over.qualifiers ?? 4, pointsPerWin: 3 },
    groups, matches, names: KOB_NAMES, builtStages: over.stage2 ? [kobBuilt(2, over.stage2)] : [], finalSnapshot: null,
  });
}

const at = (time: string): Date => new Date(`2027-03-13T${time}:00-03:00`);
const done = [...kobStageMatches(1, A, FIRST_WINS), ...kobStageMatches(1, B, FIRST_WINS, 10)];
const dead = [...kobStageMatches(1, A, FIRST_WINS), ...kobStageMatches(1, B, DEAD_GROUP, 10)];
const three = [...kobStageMatches(1, A, FIRST_WINS), ...kobStageMatches(1, B, [[21, 10], [21, 12], [21, 19]], 10), ...kobStageMatches(1, C, FIRST_WINS, 20)];

describe('trilho das fases', () => {
  it('classificatória em andamento: atletas, um traço por jogo e o que falta', () => {
    const slots = kobSlotMatches(4).map((m, i) => ({ ...m, scheduledAt: at(`1${3 + i}:00`) }));
    const v = view([...kobStageMatches(1, A, [[21, 10], 'live']), ...kobStageMatches(1, B, [], 10), ...slots, kobFinalMatch(null)]);
    const [first, second, final] = kobTrail(v, 'female');
    expect(first).toEqual(jasmine.objectContaining({ number: 8, caption: 'atletas em 2 grupos', line: '1 de 6 jogos encerrado, 1 ao vivo', isCurrent: true }));
    expect(first!.status).toEqual({ label: 'Em andamento', tone: 'active' });
    expect(first!.dashes).toEqual(['done', 'live', 'todo', 'todo', 'todo', 'todo']);
    expect(second).toEqual(jasmine.objectContaining({ number: 4, caption: 'passam para cá', line: '3 jogos, a partir das 13:00', isCurrent: false }));
    expect(final).toEqual(jasmine.objectContaining({ number: 2, line: '1 jogo, sem horário na agenda' }));
    expect(kobFooter(v, 'female', KOB_NAMES)).toEqual({
      title: 'Faltam 5 jogos para gerar a segunda fase',
      text: 'Quando o último placar da classificatória entrar, o botão aparece aqui.',
      action: 'open_games', label: 'Abrir jogos e placares', icon: 'whistle',
    });
  });

  it('refazer os grupos só enquanto nenhum jogo começou', () => {
    const fresh = [...kobStageMatches(1, A, []), ...kobStageMatches(1, B, [], 10), ...kobSlotMatches(4), kobFinalMatch(null)];
    expect(kobFooter(view(fresh), 'female', KOB_NAMES)!.secondary).toEqual({ action: 'redo_groups', label: 'Refazer grupos', icon: 'shuffle' });
    const live = [...kobStageMatches(1, A, ['live']), ...fresh.slice(3)];
    expect(kobFooter(view(live), 'female', KOB_NAMES)!.secondary).toBeUndefined();
  });

  it('empate resolvido pode ser revisto até a fase começar', () => {
    const roster = { id: '2', teamIds: ['a1', 'b3', 'b1', 'a4'] };
    const built = (results: KobResult[]) => view([...dead, ...kobStageMatches(2, roster, results, 50)], { stage2: roster.teamIds });
    expect(kobFooter(built([]), 'female', KOB_NAMES)!.secondary).toEqual({ action: 'review_tie', label: 'Rever desempate', icon: 'review' });
    expect(kobFooter(built(['live']), 'female', KOB_NAMES)!.secondary).toBeUndefined();
  });

  it('sem segunda fase são dois passos, e o que falta é a final', () => {
    const v = view([...kobStageMatches(1, A, [[21, 10]]), kobFinalMatch(null)], { qualifiers: 0, groups: [A] });
    expect(kobTrail(v, 'male').map((p) => p.title)).toEqual(['Classificatória', 'Final']);
    expect(kobFooter(v, 'male', KOB_NAMES)?.title).toBe('Faltam 2 jogos para montar a final');
  });

  it('classificatória completa: pronta para gerar, avisando o empate antes', () => {
    const v = view([...dead, ...kobSlotMatches(4)]);
    expect(kobTrail(v, 'female')[1]!.status.label).toBe('Pronta para gerar');
    const footer = kobFooter(v, 'female', KOB_NAMES)!;
    expect(footer.title).toBe('A classificatória acabou. Quatro atletas passam.');
    expect(footer.text).toBe('Antes de gerar, confirme a ordem do Grupo B, que terminou empatado.');
    expect(footer.action).toBe('build_stage');
  });

  it('final: quem escolhe primeiro, a dupla montada e o título, no gênero da categoria', () => {
    const roster = { id: '2', teamIds: ['a1', 'b1', 'a4', 'b4'] };
    const played = [...done, ...kobStageMatches(2, roster, FIRST_WINS, 50)];
    const ready = view([...played, kobFinalMatch(null)], { stage2: roster.teamIds });
    expect(kobFooter(ready, 'female', KOB_NAMES)).toEqual(jasmine.objectContaining({
      title: 'Ana Lima e Hilda Sá estão na final',
      text: 'Falta registrar a parceira que cada uma escolheu. Ana Lima escolhe primeiro.',
      action: 'build_final',
    }));
    expect(kobFooter(ready, 'male', KOB_NAMES)!.text).toContain('o parceiro que cada um escolheu');
    const lineup = { A: ['a1', 'c1'] as [string, string], B: ['b4', 'c2'] as [string, string] };
    const built = { ...kobFinalMatch(lineup), team1Label: 'Ana Lima / Iara Nunes', team2Label: 'Hilda Sá / Jô Prado', scheduledAt: at('16:00'), court: '1' };
    expect(kobFooter(view([...played, built], { stage2: roster.teamIds }), 'female', KOB_NAMES)).toEqual(jasmine.objectContaining({
      text: 'Ana Lima / Iara Nunes × Hilda Sá / Jô Prado, às 16:00 na Quadra 1.', action: 'swap_partners', label: 'Trocar duplas da final',
    }));
    const reopened = played.map((m) => (m.id === 's2-2-1' ? { ...m, status: 'scheduled' as const, winnerSide: null, sets: [] } : m));
    expect(kobFooter(view([...reopened, built], { stage2: roster.teamIds }), 'female', KOB_NAMES)).toEqual({
      title: 'Há 1 jogo em aberto na segunda fase',
      text: 'A final já está montada. Encerre o jogo para conferir se as finalistas continuam as mesmas.',
      isWarning: true, action: 'open_games', label: 'Abrir jogos e placares', icon: 'whistle',
    });
    const over = view([...played, kobFinalMatch(lineup, [21, 19])], { stage2: roster.teamIds });
    expect(kobTrail(over, 'female')[2]).toEqual(jasmine.objectContaining({ number: 1, caption: 'Rainha da Praia', line: '1 jogo encerrado' }));
    expect(kobFooter(over, 'male', KOB_NAMES)).toEqual(jasmine.objectContaining({ title: 'Ana Lima é o Rei da Praia', action: 'podium' }));
  });
});

describe('tabelas', () => {
  it('a linha diz se passaria e por qual vaga', () => {
    const live = three.map((m) => (m.id === 's1-A-3' ? { ...m, status: 'scheduled' as const, winnerSide: null, sets: [] } : m));
    const v = view([...live, ...kobSlotMatches(4)], { groups: [A, B, C] });
    const note = (group: number, row: number) => kobRowNote(v, 1, v.stages[0]!.tables[group]!.rows[row]!, 'female')?.text;
    expect(note(0, 0)).toBe('Passaria como 1ª');
    const texts = v.stages[0]!.tables.map((_, g) => note(g, 1));
    expect(texts.filter((t) => t === 'Passaria como melhor 2ª').length).toBe(1);
    expect(texts.filter((t) => t === 'Disputa a vaga da melhor 2ª').length).toBe(2);
    expect(note(0, 3)).toBeUndefined();
  });

  it('empatada em tudo tem texto próprio; a segunda fase zerada mostra de onde cada uma veio', () => {
    const v = view([...dead, ...kobSlotMatches(4)]);
    expect(kobRowNote(v, 1, v.stages[0]!.tables[1]!.rows[0]!, 'female')).toEqual({ text: 'Empatada em tudo', tone: 'warn' });
    const roster = { id: '2', teamIds: ['a1', 'b1', 'a4', 'b4'] };
    const next = view([...done, ...kobStageMatches(2, roster, [], 50)], { stage2: roster.teamIds });
    expect(kobRowNote(next, 2, next.stages[1]!.tables[0]!.rows[2]!, 'male')?.text).toBe('2º do Grupo A');
  });

  it('explica quantas passam direto e de quem é a vaga que sobra', () => {
    expect(kobStageLead(view([...three.slice(0, 7), ...kobSlotMatches(4)], { groups: [A, B, C] }), 1, 'female'))
      .toBe('As 1ªs de cada grupo passam direto. A última vaga é da melhor 2ª. A marcação mostra quem passaria se a fase terminasse agora.');
    expect(kobStageLead(view(done), 1, 'female')).toBe('Tabelas finais por grupo.');
  });

  it('a vaga da melhor 2ª só existe quando o corte não fecha nos grupos', () => {
    expect(kobBestPlaceCard(view([...done.slice(0, 5), ...kobSlotMatches(4)]).stages[0]!, 'female')).toBeNull();
    const live = three.slice(0, -1).concat({ ...three.at(-1)!, status: 'scheduled', winnerSide: null, sets: [] });
    const card = kobBestPlaceCard(view([...live, ...kobSlotMatches(4)], { groups: [A, B, C] }).stages[0]!, 'female')!;
    expect(card.title).toBe('A vaga da melhor 2ª');
    expect(card.rows.length).toBe(3);
    expect(card.rows.map((r) => r.isIn)).toEqual([true, false, false]);
    expect(card.rows.every((r) => /^\d+%$/.test(r.percent))).toBeTrue();
  });

  it('quem passa e por quê: campanha, vaga da melhor 2ª e empate', () => {
    const list = kobQualifiedList(view([...three, ...kobSlotMatches(4)], { groups: [A, B, C] }).stages[0]!, 'female', KOB_NAMES);
    expect(list.length).toBe(4);
    expect(list[0]!.reason).toMatch(/^1ª do Grupo [ABC], venceu os 3 jogos$/);
    expect(list[3]!.reason).toBe('Melhor 2ª: 33% e saldo 0 por jogo, contra 33% e −1,7 de Dora Melo (A) e 33% e −1,7 de Lia Mota (C)');
    const tied = kobQualifiedList(view([...dead, ...kobSlotMatches(4)]).stages[0]!, 'female', KOB_NAMES).find((r) => r.id === 'b1')!;
    expect(tied).toEqual(jasmine.objectContaining({ needsOrder: true, reason: '1ª do Grupo B, empatada em tudo com Fábia Cruz e Gina Luz' }));
  });
});

describe('empate no corte', () => {
  it('um grupo só: título, campanha e o destino de cada posição', () => {
    const v = view([...dead, ...kobSlotMatches(4)]);
    const order = kobTieOrders(v.stages[0]!.qualified, v.stages[0]!.openTies)[0]!;
    const tie = kobTieView({ source: v.stages[0]!, order, proposed: v.stages[0]!.qualified, target: 2, gender: 'female', names: KOB_NAMES });
    expect(tie.title).toBe('Confirme a ordem do Grupo B');
    expect(tie.description).toBe('Eva Pinto, Fábia Cruz e Gina Luz empataram em todos os critérios: 2 vitórias e saldo zero cada uma.');
    expect(tie.rows.map((r) => [r.position, r.fate, r.isIn])).toEqual([['1ª', 'Passa como 1ª do grupo', true], ['2ª', 'Passa como 2ª do grupo', true], ['3ª', 'Fica fora', false]]);
    expect(tie.cutAfter).toBe(2);
  });
});

describe('grupo único', () => {
  it('tem o mesmo rótulo em todos os textos', () => {
    const roster = { id: '2', teamIds: ['a1', 'a2', 'a3', 'a4'] };
    const five = kobGroup('A', 5);
    const results: KobResult[] = [[21, 10], [21, 12], [21, 14], [21, 9], [21, 8]];
    const v = view([...kobStageMatches(1, five, results), ...kobStageMatches(2, roster, [], 50)], { groups: [five], stage2: roster.teamIds });
    const texts = [
      kobRowNote(v, 2, v.stages[1]!.tables[0]!.rows[0]!, 'female')!.text,
      kobCollapsedLine(v.stages[0]!, KOB_NAMES),
      ...kobQualifiedList(v.stages[0]!, 'female', KOB_NAMES).map((r) => r.reason),
      ...kobDriftSide(['a1'], v.stages[0]!, 'female', KOB_NAMES).map((r) => r.where),
      kobPlacementText({ stage: 1, groupId: 'A', place: 2 }, 'female', false),
    ];
    for (const text of texts) expect(text).toContain('Grupo único');
    const tied = view([...kobStageMatches(1, A, DEAD_GROUP), kobFinalMatch(null)], { groups: [A], qualifiers: 2 });
    const tie = kobTieView({ source: tied.stages[0]!, order: ['a1', 'a2', 'a3'], proposed: ['a1', 'a2'], target: 2, gender: 'female', names: KOB_NAMES });
    expect(tie.title).toBe('Confirme a ordem do Grupo único');
    expect(kobFooter(tied, 'female', KOB_NAMES)!.text).toContain('Grupo único');
  });
});

describe('mudança depois de gerada', () => {
  it('mostra de quem é a vaga com a campanha atual', () => {
    const v = view(done);
    expect(kobDriftSide(['a4'], v.stages[0]!, 'female', KOB_NAMES)).toEqual([{ id: 'a4', name: 'Dora Melo', where: '2ª do Grupo A', percent: '33%', balance: 'saldo −1,7 por jogo' }]);
  });
});

describe('jogos e nomes', () => {
  it('placar, vencedor, folga, ao vivo e W.O.', () => {
    const short = kobShortNames(KOB_NAMES);
    const [played, live, wo] = kobStageMatches(1, A, [[21, 18], 'live', 'B']);
    expect(kobGameRow(played!, short, 'female')).toEqual(jasmine.objectContaining({ round: 'Rodada 1', sideA: 'Ana / Dora', sideB: 'Bela / Clara', winner: 'A', detail: 'Venceu Ana / Dora', score: '21–18' }));
    expect(kobGameRow(live!, short, 'female')).toEqual(jasmine.objectContaining({ isLive: true, score: '3–2' }));
    expect(kobGameRow(wo!, short, 'female').score).toBe('W.O.');
    const slot = { ...kobSlotMatches(4)[0]!, scheduledAt: at('13:00'), court: '1' };
    expect(kobGameRow({ ...slot, status: 'in_progress', sets: [{ a: 1, b: 0 }] }, short, 'female')).toEqual(jasmine.objectContaining({ isLive: false, score: '', when: '13:00 · Quadra 1' }));
    expect(kobGameRow(slot, short, 'female')).toEqual(jasmine.objectContaining({ sideA: '1ª e 4ª classificadas', when: '13:00 · Quadra 1' }));
  });

  it('primeiro nome repetido ganha a inicial do sobrenome', () => {
    const short = kobShortNames(new Map([['1', 'Ana Lima'], ['2', 'Ana Souza'], ['3', 'Bia Reis']]));
    expect([...short.values()]).toEqual(['Ana L.', 'Ana S.', 'Bia']);
  });

  it('se a inicial também repete, o sobrenome vai inteiro; nunca dois nomes curtos iguais', () => {
    const short = kobShortNames(new Map([['1', 'Maria Clara Castro'], ['2', 'Maria Fernanda Cavalcanti'], ['3', 'Maria Fontes'], ['4', 'Maria Rita Castro']]));
    expect([...short.values()]).toEqual(['Maria Clara Castro', 'Maria Cavalcanti', 'Maria F.', 'Maria Rita Castro']);
  });

  it('junta nomes, colocações e a linha da fase encerrada', () => {
    expect(joinNames(['A', 'B', 'C'])).toBe('A, B e C');
    expect(kobPlacementText({ stage: 2, groupId: '2', place: 3 }, 'female', true)).toBe('3ª da segunda fase');
    expect(kobPlacementText(undefined, 'female', true)).toBe('Fora dos grupos');
    expect(kobCollapsedLine(view(done).stages[0]!, KOB_NAMES)).toBe('Grupos A e B · 6 jogos');
  });
});

describe('kobBuildErrorMessage', () => {
  const error = (reason: string) => ({ code: 'functions/failed-precondition', message: 'raw', details: { reason } });
  it('traduz a recusa pelo motivo, no gênero da categoria, e nunca mostra o erro cru', () => {
    expect(kobBuildErrorMessage(error('kob_stage_incomplete'), 'female')).toBe('Ainda há jogos em aberto nesta fase.');
    expect(kobBuildErrorMessage(error('kob_cut_tie'), 'female')).toBe('A classificação mudou enquanto você confirmava. Confira quem passa agora e tente de novo.');
    expect(kobBuildErrorMessage(error('kob_next_stage_started'), 'female')).toBe('A fase seguinte já começou; não dá mais para regerar.');
    expect(kobBuildErrorMessage(error('kob_invalid_partner'), 'female')).toBe('Escolha uma atleta da categoria que não seja finalista nem a parceira da outra.');
    const vacant = { ...error('kob_match_vacant'), message: 'Esta partida ainda não tem atletas definidos.' };
    expect(kobBuildErrorMessage(vacant, 'female')).toBe('Esta partida ainda não tem atletas definidos.');
    expect(kobBuildErrorMessage({ code: 'functions/internal', message: 'INTERNAL' }, 'male')).toBe('Não foi possível concluir a ação. Tente de novo em instantes.');
    expect(kobBuildErrorMessage({ code: 'functions/not-found', message: 'NOT FOUND' }, 'male')).not.toContain('NOT');
  });
});
