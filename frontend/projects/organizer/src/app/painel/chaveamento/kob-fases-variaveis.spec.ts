import { kobSerpentineGroups } from '@nexago/king-of-beach';
import { kobTieView } from './kob-corte-text';
import type { KobBuiltStage, KobGroupRoster } from '../data/kob-category';
import type { TournamentMatch } from '../data/matches-repository';
import type { KobDraftConfig } from '../data/tournament-create.model';
import { buildKobCategoryView, kobPartnerChoices, kobPlacements, type KobCategoryView } from './kob-fases';
import { kobBuilt, kobFinalMatch, kobSlotMatches, kobStageMatches, type KobResult } from './kob-fases.fixtures';
import { kobPlacementText, kobRowNote, kobStageDriftText, kobStageLead } from './kob-fases-text';
import { kobFooter, kobTrail } from './kob-fases-trilho';

/** 25 atletas: 5 grupos de 5, passam 10; 2 grupos de 5, passam 4; um grupo de 4, passam 2; final. */
const CONFIG: KobDraftConfig = {
  groupCount: 5, groupSize: 5, qualifiers: 10, pointsPerWin: 3,
  stages: [{ groupCount: 2, qualifiers: 4 }, { groupCount: 1, qualifiers: 2 }],
};
const IDS = Array.from({ length: 25 }, (_, i) => `t${String(i + 1).padStart(2, '0')}`);
const NAMES = new Map(IDS.map((id) => [id, `Atleta ${id}`]));
const GROUPS: KobGroupRoster[] = kobSerpentineGroups(IDS, [5, 5, 5, 5, 5]);

const strength = (id: string): number => 100 - Number(id.slice(1));

/** Todos os jogos de um grupo, com a dupla mais forte vencendo por uma margem própria. */
function played(stage: number, group: KobGroupRoster): TournamentMatch[] {
  return kobStageMatches(stage, group, []).map((m) => {
    const sum = (ids: readonly string[]): number => ids.reduce((total, id) => total + strength(id) ** 2, 0);
    const gap = sum(m.kob!.sideA) - sum(m.kob!.sideB);
    const loser = Math.max(0, 13 - Math.min(13, Math.round(Math.abs(gap) / 90)));
    return { ...m, status: 'completed' as const, winnerSide: gap > 0 ? 1 as const : 2 as const, sets: [gap > 0 ? { a: 15, b: loser } : { a: loser, b: 15 }] };
  });
}

const slots2 = [...kobSlotMatches(5, 26, 2, 'A'), ...kobSlotMatches(5, 31, 2, 'B')];
const slots3 = kobSlotMatches(4, 36, 3);

function view(matches: TournamentMatch[], builtStages: KobBuiltStage[] = []): KobCategoryView {
  return buildKobCategoryView({ config: CONFIG, groups: GROUPS, matches, names: NAMES, builtStages, finalSnapshot: null });
}

const first = GROUPS.flatMap((group) => played(1, group));
const afterFirst = view([...first, ...slots2, ...slots3, kobFinalMatch(null)]);
const ten = afterFirst.stages[0]!.qualified;
const groups2 = kobSerpentineGroups(ten, [5, 5]);
const built2 = kobBuilt(2, ten, groups2);
const second = groups2.flatMap((group) => played(2, group));

describe('Rei/Rainha da Praia com fases variáveis · 25 atletas', () => {
  it('nasce com os 39 jogos do plano e espera a classificatória', () => {
    const v = view([...GROUPS.flatMap((g) => kobStageMatches(1, g, [])), ...slots2, ...slots3, kobFinalMatch(null)]);
    expect(v.stages.reduce((total, { count }) => total + count.total, 1)).toBe(39);
    expect(v.stages.map((s) => [s.entrants, s.groupCount, s.cutSize])).toEqual([[25, 5, 10], [10, 2, 4], [4, 1, 2]]);
    expect([v.nextAction, v.nextStage]).toEqual(['wait_stage', 1]);
    expect(v.staleSnapshotKey).toBeNull();
    expect(kobTrail(v, 'female').map((p) => [p.title, p.number, p.caption])).toEqual([
      ['Classificatória', 25, 'atletas em 5 grupos'], ['Segunda fase', 10, 'passam para cá, em 2 grupos'], ['Terceira fase', 4, 'passam para cá'], ['Final', 2, 'finalistas, cada uma com a parceira'],
    ]);
  });

  it('classificatória encerrada: dez passam e a ação é gerar a segunda fase', () => {
    expect(ten.length).toBe(10);
    expect([afterFirst.nextAction, afterFirst.nextStage]).toEqual(['build_stage', 2]);
    expect(kobFooter(afterFirst, 'female', NAMES)).toEqual(jasmine.objectContaining({ action: 'build_stage', label: 'Gerar segunda fase' }));
  });

  it('a mesma letra em fases diferentes não mistura as tabelas', () => {
    const v = view([...first, ...second, ...slots3, kobFinalMatch(null)], [built2]);
    expect(v.staleSnapshotKey).toBeNull();
    expect(v.stages[0]!.tables.map((t) => t.rows.length)).toEqual([5, 5, 5, 5, 5]);
    expect(v.stages[1]!.tables.map((t) => [t.groupId, t.rows.length])).toEqual([['A', 5], ['B', 5]]);
    expect([v.nextAction, v.nextStage]).toEqual(['build_stage', 3]);
    expect(kobFooter(v, 'female', NAMES)!.title).toBe('A segunda fase acabou. Quatro atletas passam.');
    const placement = kobPlacements(v).get(groups2[1]!.teamIds[0]!)!;
    expect(kobPlacementText({ ...placement, place: 3 }, 'female', true)).toBe('3ª do Grupo B da segunda fase');
  });

  it('fase nova mostra de onde cada uma veio e explica quem passa', () => {
    const fresh = groups2.flatMap((group) => kobStageMatches(2, group, []));
    const v = view([...first, ...fresh, ...slots3, kobFinalMatch(null)], [built2]);
    expect([v.nextAction, v.nextStage]).toEqual(['wait_stage', 2]);
    expect(kobRowNote(v, 2, v.stages[1]!.tables[0]!.rows[0]!, 'female')!.text).toMatch(/^1ª do Grupo [A-E]$/);
    expect(kobStageLead(v, 2, 'female')).toBe(
      'Tabela zerada: nada da classificatória conta aqui. As duas primeiras de cada grupo passam direto. A marcação mostra quem passaria se a fase terminasse agora.',
    );
  });

  it('a final sai da última fase, e quem foi mais longe aparece primeiro na escolha', () => {
    const four = view([...first, ...second, ...slots3], [built2]).stages[1]!.qualified;
    const third = played(3, { id: '3', teamIds: four });
    const v = view([...first, ...second, ...third, kobFinalMatch(null)], [built2, kobBuilt(3, four)]);
    expect(v.nextAction).toBe('build_final');
    expect(v.finalists!.every((id) => four.includes(id))).toBeTrue();
    expect(four).toContain(v.third!);
    const choices = kobPartnerChoices({ categoryTeamIds: IDS, finalists: v.finalists!, chooser: 0, firstPartner: null, placements: kobPlacements(v) });
    expect(choices[0]!.id).toBe(v.third!);
    expect(four).toContain(choices[1]!.id);
    expect(ten).toContain(choices[2]!.id);
    expect(kobStageLead(v, 3, 'female')).toBe('Tabela final. As duas primeiras estão na final.');
  });

  it('placar corrigido na segunda fase acusa só a terceira', () => {
    const four = view([...first, ...second, ...slots3], [built2]).stages[1]!.qualified;
    const outsider = ten.find((id) => !four.includes(id))!;
    const wrong = [...four.slice(0, 3), outsider];
    const v = view([...first, ...second, ...kobStageMatches(3, { id: '3', teamIds: wrong }, []), kobFinalMatch(null)], [built2, kobBuilt(3, wrong)]);
    expect(v.stages[0]!.drift).toBeNull();
    expect(v.stages[1]!.drift).toEqual(jasmine.objectContaining({ added: [four[3]!], removed: [outsider] }));
    expect(kobStageDriftText(v.stages[1]!, v.stages[2]!)).toContain('até o primeiro jogo da terceira fase começar');
  });

  it('fase gerada em outra aba pede para reler o torneio e não acusa mudança que não houve', () => {
    const v = view([...first, ...second, ...slots3, kobFinalMatch(null)], []);
    expect(v.staleSnapshotKey).not.toBeNull();
    expect(v.stages[0]!.drift).toBeNull();
    expect(new Set(v.stages[1]!.roster)).toEqual(new Set(ten));
  });

  it('empate na segunda fase fala da terceira', () => {
    const dead: KobResult[] = ['A', 'A', 'A', 'A', 'A'];
    const tiedGroup = kobStageMatches(2, groups2[0]!, dead);
    const v = view([...first, ...tiedGroup, ...played(2, groups2[1]!), ...slots3, kobFinalMatch(null)], [built2]);
    const source = v.stages[1]!;
    expect(source.openTies.length).toBeGreaterThan(0);
    const tie = kobTieView({ source, order: source.openTies[0]!, proposed: source.qualified, target: 3, gender: 'female', names: NAMES });
    expect(tie.title).toBe('Confirme a ordem do Grupo A');
  });
});
