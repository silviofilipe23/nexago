import type { KobFinalSnapshot } from '../data/kob-category';
import type { TournamentMatch } from '../data/matches-repository';
import { KOB_NAMES, kobBuilt, kobFinalMatch, kobGroup, kobMatch, kobSlotMatches, kobStageMatches, type KobResult } from './kob-fases.fixtures';
import {
  applyKobTieOrder,
  buildKobCategoryView,
  kobChampion,
  kobFinalOrderToSend,
  kobGameFromMatch,
  kobLevelRanking,
  kobMatchStarted,
  kobPartnerChoices,
  kobPartnerOptions,
  kobPlacements,
  kobReviewableTie,
  kobTieOrders,
  type KobCategoryView,
} from './kob-fases';
import { kobRespectsTies } from './kob-cut-order';

// Rodízio de 4: (1,4)×(2,3) · (1,2)×(3,4) · (1,3)×(2,4). A 1ª vence tudo; as outras vencem uma cada.
const FIRST_WINS: KobResult[] = [[21, 10], [21, 12], [21, 14]];
/** A 4ª desistiu: três W.O. contra o lado dela. As outras três empatam em tudo. */
const DEAD_GROUP: KobResult[] = ['B', 'A', 'A'];

const A = kobGroup('A');
const B = kobGroup('B');

interface Setup {
  qualifiers?: number;
  groups?: typeof A[];
  matches: TournamentMatch[];
  stage2Snapshot?: string[] | null;
  finalSnapshot?: Pick<KobFinalSnapshot, 'finalists'> | null;
}

function view({ qualifiers = 4, groups = [A, B], matches, stage2Snapshot = null, finalSnapshot = null }: Setup): KobCategoryView {
  return buildKobCategoryView({
    config: { groupCount: groups.length, groupSize: 4, qualifiers, pointsPerWin: 3 },
    groups, matches, names: KOB_NAMES, builtStages: stage2Snapshot ? [kobBuilt(2, stage2Snapshot)] : [], finalSnapshot,
  });
}

const stage1Done = [...kobStageMatches(1, A, FIRST_WINS), ...kobStageMatches(1, B, FIRST_WINS, 10)];

describe('kobGameFromMatch', () => {
  const [played] = kobStageMatches(1, A, [[21, 18]]);

  it('soma os sets e tira o vencedor do lado', () => {
    expect(kobGameFromMatch(played!)).toEqual({ sideA: ['a1', 'a4'], sideB: ['a2', 'a3'], winner: 'A', pointsA: 21, pointsB: 18 });
  });

  it('W.O. sem sets vale vitória e derrota sem pontos de jogo', () => {
    const [wo] = kobStageMatches(1, A, ['B']);
    expect(kobGameFromMatch(wo!)).toEqual(jasmine.objectContaining({ winner: 'B', pointsA: 0, pointsB: 0 }));
  });

  it('ignora jogo em andamento, vaga sem elenco e partida de outro formato', () => {
    expect(kobGameFromMatch(kobStageMatches(1, A, ['live'])[0]!)).toBeNull();
    expect(kobGameFromMatch({ ...kobSlotMatches(4)[0]!, status: 'completed' })).toBeNull();
    expect(kobGameFromMatch(kobMatch({ status: 'completed' }))).toBeNull();
  });
});

describe('kobMatchStarted · vaga com resíduo', () => {
  const residue = { status: 'completed' as const, winnerSide: 1 as const, sets: [{ a: 21, b: 10 }] };

  it('partida sem elenco nunca começou, mesmo com status, sets ou vencedor gravados', () => {
    const slot = kobSlotMatches(4)[0]!;
    expect(kobMatchStarted({ ...slot, ...residue })).toBeFalse();
    expect(kobMatchStarted({ ...slot, status: 'in_progress' })).toBeFalse();
    expect(kobMatchStarted({ ...kobStageMatches(1, A, [])[0]!, ...residue })).toBeTrue();
  });

  it('o resíduo não trava gerar a segunda fase nem montar a final', () => {
    const slots = kobSlotMatches(4).map((m) => ({ ...m, ...residue }));
    const v = view({ matches: [...stage1Done, ...slots, { ...kobFinalMatch(null), ...residue }] });
    expect(v.nextAction).toBe('build_stage');
    expect(v.stages[1]!.started).toBeFalse();
    expect(v.stages[1]!.count).toEqual({ total: 3, done: 0, live: 0 });
    const single = view({ qualifiers: 0, groups: [A], matches: [...kobStageMatches(1, A, FIRST_WINS), { ...kobFinalMatch(null), ...residue }] });
    expect(single.nextAction).toBe('build_final');
  });
});

describe('buildKobCategoryView · classificatória', () => {
  it('em andamento espera os jogos e marca quem estaria dentro do corte agora', () => {
    const v = view({ matches: [...kobStageMatches(1, A, [[21, 10], 'live']), ...kobStageMatches(1, B, [], 10), ...kobSlotMatches(4), kobFinalMatch(null)] });
    expect(v.nextAction).toBe('wait_stage');
    expect(v.stages[0]!.count).toEqual({ total: 6, done: 1, live: 1 });
    const a = v.stages[0]!.tables[0]!;
    expect(a.rows.map((r) => [r.teamId, r.place, r.qualifying])).toEqual([['a1', 1, true], ['a4', 2, true], ['a2', 3, false], ['a3', 4, false]]);
    expect(a.cutAfter).toBe(2);
    expect(a.rows[0]!.name).toBe('Ana Lima');
    expect(v.stages[0]!.openTies).toEqual([]);
  });

  it('sem nenhum jogo encerrado não aponta ninguém, só a linha das vagas diretas', () => {
    const v = view({ matches: [...kobStageMatches(1, A, []), ...kobStageMatches(1, B, [], 10), ...kobSlotMatches(4)] });
    expect(v.stages[0]!.started).toBeFalse();
    expect(v.stages[0]!.tables.flatMap((t) => t.rows).some((r) => r.qualifying)).toBeFalse();
    expect(v.stages[0]!.tables.map((t) => t.cutAfter)).toEqual([2, 2]);
  });

  it('com vaga da melhor 2ª, a linha de corte cai em lugar diferente em cada grupo', () => {
    const C = kobGroup('C');
    const matches = [
      ...kobStageMatches(1, A, FIRST_WINS), ...kobStageMatches(1, B, [[21, 10], [21, 12], [21, 19]], 10), ...kobStageMatches(1, C, FIRST_WINS, 20),
      ...kobSlotMatches(4),
    ];
    const v = view({ groups: [A, B, C], matches });
    expect(v.stages[0]!.qualified.length).toBe(4);
    const extras = v.stages[0]!.tables.filter((t) => t.cutAfter === 2);
    expect(extras.length).toBe(1);
    expect(v.stages[0]!.tables.filter((t) => t.cutAfter === 1).length).toBe(2);
    expect(kobLevelRanking(v.stages[0]!.tables, 2)[0]).toBe(extras[0]!.rows[1]!.teamId);
  });

  it('completa com a segunda fase em vaga pede para gerar, com os X classificados', () => {
    const v = view({ matches: [...stage1Done, ...kobSlotMatches(4), kobFinalMatch(null)] });
    expect(v.nextAction).toBe('build_stage');
    expect(v.stages[0]!.qualified.length).toBe(4);
    expect(new Set(v.stages[0]!.qualified.slice(0, 2))).toEqual(new Set(['a1', 'b1']));
    expect(v.stages[1]!.matches.length).toBe(3);
    expect(v.stages[1]!.tables).toEqual([]);
  });

  it('grupo morto por W.O. cruzando o corte devolve o empate para confirmar', () => {
    const v = view({ matches: [...kobStageMatches(1, A, FIRST_WINS), ...kobStageMatches(1, B, DEAD_GROUP, 10), ...kobSlotMatches(4)] });
    expect(v.stages[0]!.openTies).toEqual([['b1', 'b2', 'b3']]);
    expect(v.stages[0]!.tables[1]!.rows.map((r) => r.tied)).toEqual([true, true, true, false]);
  });

  it('jogo concluído sem vencedor não fecha a fase', () => {
    const broken = stage1Done.map((m, i) => (i === 0 ? { ...m, winnerSide: null } : m));
    expect(view({ matches: [...broken, ...kobSlotMatches(4)] }).nextAction).toBe('wait_stage');
  });
});

describe('buildKobCategoryView · retrato da segunda fase', () => {
  const dead = [...kobStageMatches(1, A, FIRST_WINS), ...kobStageMatches(1, B, DEAD_GROUP, 10)];

  function withSnapshot(stage1: TournamentMatch[], snapshot: string[], stage2: KobResult[] = []): KobCategoryView {
    return view({ matches: [...stage1, ...kobStageMatches(2, { id: '2', teamIds: snapshot }, stage2, 50), kobFinalMatch(null)], stage2Snapshot: snapshot });
  }

  it('sem mudança não há divergência', () => {
    const { qualified } = view({ matches: [...stage1Done, ...kobSlotMatches(4)] }).stages[0]!;
    const v = withSnapshot(stage1Done, qualified);
    expect(v.stages[0]!.drift).toBeNull();
    expect(v.nextAction).toBe('wait_stage');
  });

  it('placar corrigido mostra quem entraria e quem sairia; antes do 1º jogo dá para regerar', () => {
    const { qualified } = view({ matches: [...stage1Done, ...kobSlotMatches(4)] }).stages[0]!;
    const out = 'b2';
    const snapshot = qualified.map((id) => (id.startsWith('b') && id !== 'b1' ? out : id));
    const v = withSnapshot(stage1Done, snapshot);
    if (snapshot.join() === qualified.join()) fail('fixture precisa divergir');
    expect(v.stages[0]!.drift?.added.length).toBe(1);
    expect(v.stages[0]!.drift?.removed).toEqual([out]);
    expect(v.stages[1]!.started).toBeFalse();
    expect(withSnapshot(stage1Done, snapshot, ['live']).stages[1]!.started).toBeTrue();
  });

  it('desempate que o organizador confirmou não é divergência, e a tabela segue a ordem dele', () => {
    const proposed = view({ matches: [...dead, ...kobSlotMatches(4)] }).stages[0]!.qualified;
    const [first, second] = kobTieOrders(proposed, [['b1', 'b2', 'b3']])[0]!;
    expect([first, second]).toEqual(['b1', 'b2']);
    const confirmed = applyKobTieOrder(proposed, [['b3', 'b1', 'b2']]);
    const v = withSnapshot(dead, confirmed);
    expect(v.stages[0]!.drift).toBeNull();
    expect(v.stages[0]!.openTies).toEqual([]);
    expect(v.stages[0]!.qualified).toEqual(confirmed);
    expect(v.stages[0]!.tables[1]!.rows.map((r) => r.teamId)).toEqual(['b3', 'b1', 'b2', 'b4']);
    expect(v.stages[0]!.tables[1]!.rows.map((r) => r.qualifying)).toEqual([true, true, false, false]);
  });

  it('placar corrigido num grupo não desfaz o desempate confirmado no outro', () => {
    const groupA = kobStageMatches(1, A, DEAD_GROUP);
    const tiedA = [...groupA, ...kobStageMatches(1, B, FIRST_WINS, 10)];
    const proposed = view({ matches: [...tiedA, ...kobSlotMatches(4)] }).stages[0]!.qualified;
    const confirmed = applyKobTieOrder(proposed, [['a3', 'a1', 'a2']]);
    expect(withSnapshot(tiedA, confirmed).stages[0]!.drift).toBeNull();

    // O 1º jogo do Grupo B vira: b2 e b3 passam b1 e b4. O Grupo A segue empatado.
    const flippedB = kobStageMatches(1, B, [[10, 21], [21, 12], [21, 14]], 10);
    const v = withSnapshot([...groupA, ...flippedB], confirmed);
    expect([...(v.stages[0]!.drift?.added ?? [])].sort()).toEqual(['b2', 'b3']);
    expect([...(v.stages[0]!.drift?.removed ?? [])].sort()).toEqual(['b1', 'b4']);
    expect(v.stages[0]!.tables[0]!.rows.map((r) => r.teamId)).toEqual(['a3', 'a1', 'a2', 'a4']);
    expect(v.stages[0]!.tables[0]!.rows.map((r) => r.qualifying)).toEqual([true, true, false, false]);
  });

  it('classificatória reaberta não acusa divergência', () => {
    const reopened = stage1Done.map((m, i) => (i === 0 ? { ...m, status: 'scheduled' as const, winnerSide: null, sets: [] } : m));
    expect(withSnapshot(reopened, ['a2', 'a3', 'b2', 'b3']).stages[0]!.drift).toBeNull();
  });

  it('retrato que respeita o empate mas o corte por nível não alcança é divergência', () => {
    const bothDead = [...kobStageMatches(1, A, DEAD_GROUP), ...kobStageMatches(1, B, DEAD_GROUP, 10)];
    expect(withSnapshot(bothDead, ['b2', 'a3', 'a1', 'b1']).stages[0]!.drift).toBeNull();
    expect(withSnapshot(bothDead, ['a1', 'a2', 'b1', 'b2']).stages[0]!.drift).toEqual({ added: [], removed: [], reordered: true });
  });

  it('dá para rever o desempate só enquanto a fase montada não começou e se houve empate', () => {
    const roster = ['a1', 'b3', 'b1', 'a4'];
    expect(kobReviewableTie(withSnapshot(dead, roster))).toBe(2);
    expect(withSnapshot(dead, roster).stages[0]!.cut.ties).toEqual([['b1', 'b2', 'b3']]);
    expect(kobReviewableTie(withSnapshot(dead, roster, ['live']))).toBeNull();
    expect(kobReviewableTie(view({ matches: [...dead, ...kobSlotMatches(4)] }))).toBeNull();
    const { qualified } = view({ matches: [...stage1Done, ...kobSlotMatches(4)] }).stages[0]!;
    expect(kobReviewableTie(withSnapshot(stage1Done, qualified))).toBeNull();
  });

  it('grupos ou plano dos jogos diferentes dos do torneio pedem para reler o torneio', () => {
    const matches = [...stage1Done, ...kobSlotMatches(4)];
    expect(view({ matches }).staleSnapshotKey).toBeNull();
    expect(view({ matches, groups: [] }).staleSnapshotKey).not.toBeNull();
    expect(view({ matches, groups: [{ ...A, teamIds: ['a1', 'a2', 'a3', 'x'] }, B] }).staleSnapshotKey).not.toBeNull();
    expect(view({ matches, groups: [B, A] }).staleSnapshotKey).toBeNull();
    expect(view({ matches: [...stage1Done, ...kobSlotMatches(6)] }).staleSnapshotKey).not.toBeNull();
  });

  it('segunda fase já nos jogos e ausente no torneio pede para reler o torneio', () => {
    const v = view({ matches: [...stage1Done, ...kobStageMatches(2, { id: '2', teamIds: ['a1', 'b1', 'a2', 'b2'] }, [], 50)] });
    expect(v.stages[1]!.roster).toEqual(['a1', 'b1', 'a2', 'b2']);
    expect(v.staleSnapshotKey).not.toBeNull();
    expect(withSnapshot(stage1Done, ['a1', 'b1', 'a2', 'b2']).staleSnapshotKey).toBeNull();
  });
});

describe('buildKobCategoryView · final', () => {
  const qualified = view({ matches: [...stage1Done, ...kobSlotMatches(4)] }).stages[0]!.qualified;
  const roster = { id: '2', teamIds: qualified };
  const [q1, q2, q3, q4] = qualified as [string, string, string, string];
  // q1 vence as três; q2, q3 e q4 vencem uma cada, com saldos diferentes.
  const stage2Done = kobStageMatches(2, roster, FIRST_WINS, 50);
  const base = [...stage1Done, ...stage2Done];

  it('segunda fase completa pede para montar a final com as duas primeiras', () => {
    const v = view({ matches: [...base, kobFinalMatch(null)], stage2Snapshot: qualified });
    expect(v.nextAction).toBe('build_final');
    expect(v.finalists?.[0]).toBe(q1);
    expect(v.finalists?.length).toBe(2);
    expect(v.stages.at(-1)!.openTies).toEqual([]);
  });

  it('empate entre 2ª e 3ª devolve o empate da final', () => {
    const v = view({ matches: [...stage1Done, ...kobStageMatches(2, roster, ['A', 'A', 'A'], 50), kobFinalMatch(null)], stage2Snapshot: qualified });
    expect(v.stages.at(-1)!.openTies[0]).toEqual([q2, q3, q4]);
  });

  it('sem segunda fase, a final sai do grupo único', () => {
    const v = view({ qualifiers: 0, groups: [A], matches: [...kobStageMatches(1, A, FIRST_WINS), kobFinalMatch(null)] });
    expect(v.stages.length).toBe(1);
    expect(v.nextAction).toBe('build_final');
    expect(v.finalists?.[0]).toBe('a1');
    expect(v.stages[0]!.tables[0]!.cutAfter).toBe(2);
  });

  it('montada espera o jogo; decidida encerra, e quem leva o título é a finalista', () => {
    const finalists = view({ matches: [...base, kobFinalMatch(null)], stage2Snapshot: qualified }).finalists!;
    const partners = qualified.filter((id) => !finalists.includes(id)) as [string, string];
    const lineup = { A: [finalists[0], partners[0]] as [string, string], B: [finalists[1], partners[1]] as [string, string] };
    const setup = (result: KobResult) => ({ matches: [...base, kobFinalMatch(lineup, result)], stage2Snapshot: qualified, finalSnapshot: { finalists } });
    const waiting = view(setup(null));
    expect(waiting.nextAction).toBe('wait_final');
    expect(waiting.finalPartners).toEqual(partners);
    expect(waiting.stages.at(-1)!.drift).toBeNull();
    const done = view(setup([19, 21]));
    expect(done.nextAction).toBe('done');
    expect(kobChampion(done.final)).toEqual({ winner: finalists[1], partner: partners[1], runnerUp: finalists[0] });
    expect(kobChampion(waiting.final)).toBeNull();
  });

  it('finalistas gravados que a tabela não dá mais acusam divergência', () => {
    const finalists: [string, string] = [q4, q1];
    const lineup = { A: [q4, q2] as [string, string], B: [q1, q3] as [string, string] };
    const v = view({ matches: [...base, kobFinalMatch(lineup)], stage2Snapshot: qualified, finalSnapshot: { finalists } });
    expect(v.stages.at(-1)!.drift).not.toBeNull();
    expect(v.finalists?.[0]).toBe(q1);
  });
});

describe('ordem do empate', () => {
  it('troca só dentro do empate, nas vagas que ele ocupa', () => {
    const proposed = ['a1', 'c1', 'b1', 'c2'];
    const ties = [['c1', 'c2', 'c3']];
    const next = applyKobTieOrder(proposed, [['c3', 'c1', 'c2']]);
    expect(next).toEqual(['a1', 'c3', 'b1', 'c1']);
    expect(kobRespectsTies(next, proposed, ties)).toBeTrue();
    expect(kobRespectsTies(['c1', 'a1', 'b1', 'c2'], proposed, ties)).toBeFalse();
    expect(proposed).toEqual(['a1', 'c1', 'b1', 'c2']);
  });

  it('começa por quem está dentro, na ordem proposta', () => {
    expect(kobTieOrders(['c2', 'c1'], [['c3', 'c1', 'c2']])).toEqual([['c2', 'c1', 'c3']]);
  });

  it('a final só leva a ordem quando houve empate', () => {
    expect(kobFinalOrderToSend(['a', 'b'], [])).toBeUndefined();
    expect(kobFinalOrderToSend(['a', 'c'], [['b', 'c']])).toEqual(['a', 'c']);
  });
});

describe('parceira da final', () => {
  it('kobPartnerOptions tira as finalistas e a parceira da outra', () => {
    expect(kobPartnerOptions(['a', 'b', 'c', 'd', 'e'], ['a', 'b'], 'c')).toEqual(['d', 'e']);
  });

  it('lista a categoria inteira paga: impedidas aparecem com o motivo e quem escolhe não aparece', () => {
    const v = view({ matches: [...stage1Done, ...kobSlotMatches(4)] });
    const placements = kobPlacements(v);
    const ids = [...A.teamIds, ...B.teamIds, 'nova'];
    const choices = kobPartnerChoices({ categoryTeamIds: ids, finalists: ['a1', 'b1'], chooser: 1, firstPartner: 'a4', placements });
    expect(choices.some((c) => c.id === 'b1')).toBeFalse();
    expect(choices.find((c) => c.id === 'a4')!.blocked).toBe('other_partner');
    expect(choices.at(-1)).toEqual({ id: 'a1', blocked: 'other_finalist' });
    expect(choices.length).toBe(ids.length - 1);
    expect(placements.get('b1')).toEqual({ stage: 1, groupId: 'B', place: 1 });
    expect(placements.has('nova')).toBeFalse();
  });
});
