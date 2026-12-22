import {
  DOUBLES_ROTATION_SIZES,
  KOB_FINALIST_COUNT,
  KOB_MAX_LATER_STAGES,
  doublesRotation,
  kobDivergence,
  kobLaterStages,
  kobQualifiers,
  kobStageQualifiers,
  rankKobGroup,
  tallyKobGroup,
  type KobGame,
  type KobGroupTable,
  type KobRow,
} from '@nexago/king-of-beach';
import type { KobBuiltStage, KobFinalSnapshot, KobGroupRoster } from '../data/kob-category';
import { kobStageGroupSizes } from '../data/kob-stage-plan';
import type { TournamentMatch } from '../data/matches-repository';
import type { KobDraftConfig } from '../data/tournament-create.model';
import { kobIsAllowedOrder, type KobCut } from './kob-cut-order';

/** As fases do Rei/Rainha da Praia a partir das partidas: tabelas, corte, empates e a próxima
 *  ação do organizador. Puro. Repete a leitura de `functions/src/king-of-beach-stages.ts`,
 *  que é quem decide de verdade: mudou lá, muda aqui. */

const FALLBACK_NAME = 'Atleta';

export type KobDrift = ReturnType<typeof kobDivergence>;
export type KobNextAction = 'wait_stage' | 'build_stage' | 'build_final' | 'wait_final' | 'done';

export interface KobTableRowView extends KobRow {
  name: string;
  /** Colocação no grupo, a partir de 1. */
  place: number;
  /** Dentro do corte agora; sempre falso enquanto o grupo não tem jogo encerrado. */
  qualifying: boolean;
  /** Num empate da linha de corte que ainda precisa de confirmação. */
  tied: boolean;
}

export interface KobTableView {
  groupId: string;
  rows: KobTableRowView[];
  /** A linha de corte vem depois desta colocação; `null` = sem linha. */
  cutAfter: number | null;
  complete: boolean;
}

export interface KobGameCount {
  total: number;
  done: number;
  live: number;
}

export interface KobPhaseView {
  /** Vazio enquanto a fase são só vagas. */
  tables: KobTableView[];
  matches: TournamentMatch[];
  count: KobGameCount;
  complete: boolean;
  started: boolean;
}

/** Uma fase de grupos com o corte para a seguinte (ou para a final, na última). */
export interface KobStageView extends KobPhaseView {
  /** 1 = classificatória. */
  stage: number;
  /** Quantos jogam a fase e em quantos grupos, mesmo enquanto ela é só vaga. */
  entrants: number;
  groupCount: number;
  /** Quantos passam dela. */
  cutSize: number;
  /** Quem entrou, na ordem do corte da anterior; `null` = ainda não foi montada. */
  roster: string[] | null;
  /** Quem passa, em ordem; a confirmada pelo organizador quando já houve. */
  qualified: string[];
  /** Empates na linha de corte ainda sem ordem confirmada. */
  openTies: string[][];
  cut: KobCut;
  /** A fase seguinte (ou a final) foi montada com outra gente. */
  drift: KobDrift;
}

export interface KobCategoryView {
  config: KobDraftConfig;
  /** A classificatória e as fases do plano, em ordem. Sempre tem ao menos uma. */
  stages: KobStageView[];
  /** Os dois primeiros da fase decisiva; `null` enquanto ela não termina. */
  finalists: [string, string] | null;
  /** A melhor da fase decisiva fora da final; `null` enquanto ela não termina. */
  third: string | null;
  final: TournamentMatch | null;
  /** Parceiros gravados na final, na ordem dos finalistas dela. */
  finalPartners: [string, string] | null;
  /** Não nulo quando as partidas estão à frente do torneio em memória (outra aba gerou os grupos
   *  ou uma fase). */
  staleSnapshotKey: string | null;
  nextAction: KobNextAction;
  /** A fase de que `nextAction` fala: a que está em jogo, ou a que falta montar. */
  nextStage: number;
}

export interface KobCategoryInput {
  config: KobDraftConfig;
  groups: readonly KobGroupRoster[];
  /** Só as partidas desta categoria. */
  matches: readonly TournamentMatch[];
  names: ReadonlyMap<string, string>;
  builtStages: readonly KobBuiltStage[];
  finalSnapshot: Pick<KobFinalSnapshot, 'finalists'> | null;
}

export function kobStageOf(view: Pick<KobCategoryView, 'stages'>, stage: number): KobStageView | null {
  return view.stages[stage - 1] ?? null;
}

/** A fase de onde saem os finalistas. */
export function kobDecisive(view: Pick<KobCategoryView, 'stages'>): KobStageView {
  return view.stages.at(-1)!;
}

/** A última fase já montada: é a que está aberta na tela. */
export function kobCurrentStage(view: Pick<KobCategoryView, 'stages'>): KobStageView {
  return view.stages.filter(({ roster }) => roster !== null).at(-1) ?? view.stages[0]!;
}

/** Só jogo concluído e com elenco entra na tabela. W.O. sem sets vale a vitória, sem pontos. */
export function kobGameFromMatch(match: TournamentMatch): KobGame | null {
  if (!match.kob || match.kob.isPlaceholder || match.status !== 'completed') return null;
  const sum = (side: 'a' | 'b'): number => match.sets.reduce((total, set) => total + set[side], 0);
  return {
    sideA: match.kob.sideA,
    sideB: match.kob.sideB,
    winner: match.winnerSide === 1 ? 'A' : match.winnerSide === 2 ? 'B' : null,
    pointsA: sum('a'),
    pointsB: sum('b'),
  };
}

/** Em andamento, concluída, com vencedor ou com placar lançado. Vaga sem elenco nunca começou:
 *  resíduo gravado nela por engano é limpo pelo servidor quando a fase é montada. */
export function kobMatchStarted(match: TournamentMatch): boolean {
  if (!match.kob || match.kob.isPlaceholder) return false;
  return match.status === 'in_progress' || match.status === 'completed' || match.winnerSide !== null || match.sets.length > 0;
}

/** Cada empate como o organizador vai ordenar: quem está dentro primeiro, na ordem da lista. */
export function kobTieOrders(proposed: readonly string[], ties: readonly string[][]): string[][] {
  return ties.map((tie) => [...proposed.filter((id) => tie.includes(id)), ...tie.filter((id) => !proposed.includes(id))]);
}

/** Redistribui cada empate pelas vagas que ele já ocupa; o resto da lista não se mexe. */
export function applyKobTieOrder(list: readonly string[], tieOrders: readonly string[][]): string[] {
  return tieOrders.reduce<string[]>((current, order) => {
    const slots = current.flatMap((id, index) => (order.includes(id) ? [index] : []));
    return current.map((id, index) => (slots.includes(index) ? order[slots.indexOf(index)]! : id));
  }, [...list]);
}

function rotationOf(size: number): ReturnType<typeof doublesRotation> {
  return (DOUBLES_ROTATION_SIZES as readonly number[]).includes(size) ? doublesRotation(size) : [];
}

const athletesOf = (match: TournamentMatch): string[] => [...(match.kob?.sideA ?? []), ...(match.kob?.sideB ?? []), ...(match.kob?.sitsOut ?? [])];

/** O elenco na ordem de semeadura, lido do rodízio: a posição de cada um no jogo N é fixa. */
function rosterFromGames(games: readonly TournamentMatch[]): string[] {
  const athletes = [...new Set(games.flatMap(athletesOf))];
  const positions = new Map<string, number>();
  rotationOf(athletes.length).forEach((round, index) => {
    const kob = games[index]?.kob;
    round.sideA.forEach((position, i) => positions.set(kob?.sideA[i] ?? '', position));
    round.sideB.forEach((position, i) => positions.set(kob?.sideB[i] ?? '', position));
  });
  const rankOf = (id: string): number => positions.get(id) ?? athletes.length;
  return [...athletes].sort((a, b) => rankOf(a) - rankOf(b));
}

function stageMatches(matches: readonly TournamentMatch[], stage: number): TournamentMatch[] {
  return matches.filter((m) => m.kob && !m.kob.isFinal && m.kob.stage === stage).sort((a, b) => a.matchNumber - b.matchNumber);
}

/** Grupos de uma fase lidos dos jogos: são eles que chegam ao vivo. */
export function kobGroupsFromMatches(matches: readonly TournamentMatch[], stage = 1): KobGroupRoster[] {
  const games = stageMatches(matches, stage);
  const ids = [...new Set(games.map((m) => m.kob!.groupId))].sort();
  return ids.map((id) => ({ id, teamIds: rosterFromGames(games.filter((m) => m.kob!.groupId === id)) }));
}

function countGames(matches: readonly TournamentMatch[]): KobGameCount {
  const started = matches.filter(kobMatchStarted);
  return {
    total: matches.length,
    done: started.filter((m) => m.status === 'completed').length,
    live: started.filter((m) => m.status === 'in_progress').length,
  };
}

interface StageInput {
  matches: readonly TournamentMatch[];
  groups: readonly KobGroupRoster[];
  /** Quantos passam desta fase. */
  count: number;
  pointsPerWin: number;
  names: ReadonlyMap<string, string>;
  /** Ordem com que a fase seguinte foi montada. */
  snapshot: readonly string[] | null;
}

type StageResult = Pick<KobStageView, keyof KobPhaseView | 'qualified' | 'cut' | 'openTies' | 'drift'>;

function groupTable(group: KobGroupRoster, matches: readonly TournamentMatch[], pointsPerWin: number): { table: KobGroupTable; decided: number } {
  const games = matches
    .filter((m) => m.kob?.groupId === group.id)
    .map(kobGameFromMatch)
    .filter((game): game is KobGame => game !== null);
  const rows = tallyKobGroup(group.teamIds, games, pointsPerWin);
  return {
    table: { groupId: group.id, order: rankKobGroup(rows, group.teamIds), rows },
    decided: games.filter((game) => game.winner !== null).length,
  };
}

/** Retrato que a tabela não dá mais: onde o empate do corte continua, vale a ordem que o
 *  organizador já confirmou. Sem isto, mudar um grupo acusava troca também no grupo que não mudou.
 *  `null` quando essa ordem não é possível com as tabelas de agora. */
function keepConfirmedTies(snapshot: readonly string[], tables: readonly KobGroupTable[], cut: ReturnType<typeof kobQualifiers>): string[] | null {
  if (cut.cutTies.length === 0) return null;
  const order = applyKobTieOrder(cut.qualified, kobTieOrders(snapshot, cut.cutTies));
  return kobIsAllowedOrder(order, tables, cut) ? order : null;
}

function resolveStage({ matches, groups, count, pointsPerWin, names, snapshot }: StageInput): StageResult {
  const results = groups.map((group) => {
    const { table, decided } = groupTable(group, matches, pointsPerWin);
    const expected = rotationOf(group.teamIds.length).length;
    return { table, decided, complete: expected > 0 && decided === expected };
  });
  const complete = results.length > 0 && results.every((result) => result.complete);
  const groupTables = results.map((result) => result.table);
  const cut = kobQualifiers(groupTables, count);
  const ties = complete ? cut.cutTies : [];
  const isConfirmed = complete && snapshot !== null && kobIsAllowedOrder(snapshot, groupTables, cut);
  const kept = complete && snapshot !== null && !isConfirmed ? keepConfirmedTies(snapshot, groupTables, cut) : null;
  const current = kept ?? cut.qualified;
  const qualified = isConfirmed ? [...snapshot] : current;
  const tieOrders = isConfirmed ? kobTieOrders(snapshot, ties) : kept ? kobTieOrders(kept, ties) : [];
  const openTies = isConfirmed ? [] : ties;
  const directPerGroup = groups.length > 0 ? Math.floor(count / groups.length) : 0;

  const tables = results.map(({ table, decided, complete: groupComplete }): KobTableView => {
    const order = applyKobTieOrder(table.order, tieOrders.map((tie) => tie.filter((id) => table.order.includes(id))));
    const rows = order.map((id, index): KobTableRowView => ({
      ...table.rows.find((row) => row.teamId === id)!,
      name: names.get(id)?.trim() || FALLBACK_NAME,
      place: index + 1,
      qualifying: decided > 0 && qualified.includes(id),
      tied: openTies.some((tie) => tie.includes(id)),
    }));
    const passing = decided > 0 ? rows.filter((row) => row.qualifying).length : directPerGroup;
    return { groupId: table.groupId, rows, complete: groupComplete, cutAfter: passing > 0 && passing < rows.length ? passing : null };
  });

  return {
    tables,
    matches: [...matches],
    count: countGames(matches),
    complete,
    started: matches.some(kobMatchStarted),
    qualified,
    cut: { tables: groupTables, proposed: cut.qualified, ties },
    openTies,
    drift: complete && snapshot && !isConfirmed ? kobDivergence(snapshot, current) : null,
  };
}

const sameIds = (a: readonly string[] | null, b: readonly string[] | null): boolean => (a ?? []).join('|') === (b ?? []).join('|');

const groupsKey = (groups: readonly KobGroupRoster[]): string =>
  groups.map(({ id, teamIds }) => `${id}:${teamIds.join('|')}`).sort().join('/');

/** Uma fase do plano com o que os jogos dizem dela. */
interface PlannedStage {
  stage: number;
  entrants: number;
  groupCount: number;
  games: TournamentMatch[];
  groups: KobGroupRoster[];
  roster: string[] | null;
  /** Vários grupos lidos só dos jogos não dizem em que ordem cada uma passou. */
  isOrderKnown: boolean;
  /** Os jogos não são os do plano ou do retrato que estão em memória. */
  isStale: boolean;
}

function firstStage({ config, groups, matches }: KobCategoryInput): PlannedStage {
  const played = kobGroupsFromMatches(matches);
  const own = groups.length > 0 ? [...groups] : played;
  const roster = own.flatMap(({ teamIds }) => teamIds);
  return {
    stage: 1,
    entrants: roster.length,
    groupCount: own.length || config.groupCount,
    games: stageMatches(matches, 1),
    groups: own,
    roster,
    isOrderKnown: true,
    isStale: played.length > 0 && groupsKey(played) !== groupsKey(groups),
  };
}

/** As partidas mandam: elas chegam ao vivo, o documento do torneio não. A ordem do corte só o
 *  retrato tem; sem um que bata com os jogos, vale a dos grupos até o torneio ser relido. */
function laterStage({ config, matches, builtStages }: KobCategoryInput, stage: number): PlannedStage {
  const { groupCount } = kobLaterStages(config)[stage - 2]!;
  const entrants = kobStageQualifiers(config, stage - 1);
  const games = stageMatches(matches, stage);
  const built = builtStages.find((snapshot) => snapshot.stage === stage) ?? null;
  const isBuilt = games.length > 0 ? !games.some((m) => m.kob!.isPlaceholder) : built !== null;
  const played = isBuilt && games.length > 0 ? kobGroupsFromMatches(matches, stage) : [];
  const isSnapshotCurrent = built !== null && (played.length === 0 || groupsKey(played) === groupsKey(built.groups));
  const groups = !isBuilt ? [] : isSnapshotCurrent ? built.groups : played;
  const expectedGames = kobStageGroupSizes({ entrants, groupCount }).reduce((total, size) => total + rotationOf(size).length, 0);
  return {
    stage,
    entrants,
    groupCount,
    games,
    groups,
    roster: !isBuilt ? null : isSnapshotCurrent ? [...built.qualified] : played.flatMap(({ teamIds }) => teamIds),
    isOrderKnown: isSnapshotCurrent || groupCount === 1,
    isStale: matches.length > 0 && (games.length !== expectedGames || (isBuilt ? !isSnapshotCurrent : built !== null)),
  };
}

function lineupOf(final: TournamentMatch | null): { finalists: [string, string]; partners: [string, string] } | null {
  const kob = final?.kob;
  if (!kob || kob.isPlaceholder || !kob.finalists) return null;
  const { A, B } = kob.finalists;
  const partnerOf = (side: readonly string[], finalist: string): string => side.find((id) => id !== finalist) ?? '';
  return { finalists: [A, B], partners: [partnerOf(kob.sideA, A), partnerOf(kob.sideB, B)] };
}

/** A primeira fase que ainda pede algo: acabar, ou montar a seguinte. */
function nextStepOf(stages: readonly KobStageView[], final: TournamentMatch | null): Pick<KobCategoryView, 'nextAction' | 'nextStage'> {
  const last = stages.length;
  if (lineupOf(final)) return { nextAction: kobChampion(final) ? 'done' : 'wait_final', nextStage: last };
  for (const [index, stage] of stages.entries()) {
    const next = stages[index + 1];
    if (!stage.complete && !next?.started) return { nextAction: 'wait_stage', nextStage: stage.stage };
    if (next && !next.roster) return { nextAction: 'build_stage', nextStage: next.stage };
  }
  return { nextAction: 'build_final', nextStage: last };
}

function pairOf(ids: readonly string[]): [string, string] | null {
  return ids.length === KOB_FINALIST_COUNT ? [ids[0]!, ids[1]!] : null;
}

/** A melhor da fase fora da final, na mesma ordem do corte. */
function thirdOf({ cut }: KobStageView, finalists: readonly string[] | null): string | null {
  const everyone = cut.tables.reduce((total, { order }) => total + order.length, 0);
  return finalists ? (kobQualifiers(cut.tables, everyone).qualified.find((id) => !finalists.includes(id)) ?? null) : null;
}

export function buildKobCategoryView(input: KobCategoryInput): KobCategoryView {
  const { config, matches, names } = input;
  const final = matches.find((m) => m.kob?.isFinal) ?? null;
  const lineup = lineupOf(final);
  const planned = [firstStage(input), ...kobLaterStages(config).map((_, index) => laterStage(input, index + 2))];
  const stages = planned.map(({ stage, entrants, groupCount, games, groups, roster }, index): KobStageView => {
    const cutSize = kobStageQualifiers(config, stage);
    const next = planned[index + 1];
    const snapshot = next ? next.roster : (lineup?.finalists ?? null);
    const result = resolveStage({ matches: games, groups, count: cutSize, pointsPerWin: config.pointsPerWin, names, snapshot });
    const isOnlyReordered = result.drift !== null && result.drift.added.length + result.drift.removed.length === 0;
    const drift = next && !next.isOrderKnown && isOnlyReordered ? null : result.drift;
    return { stage, entrants, groupCount, cutSize, roster, ...result, drift };
  });
  const decisive = stages.at(-1)!;
  const finalists = decisive.complete ? pairOf(decisive.qualified) : null;
  const isBeyondPlan = matches.some((m) => (m.kob?.stage ?? 0) > planned.length);
  const isStale = isBeyondPlan || planned.some((stage) => stage.isStale) || !sameIds(lineup?.finalists ?? null, input.finalSnapshot?.finalists ?? null);
  const staleKey = [...planned.map((stage) => `${groupsKey(kobGroupsFromMatches(matches, stage.stage))}#${stage.games.length}`), (lineup?.finalists ?? []).join('|')];
  return {
    config,
    stages,
    finalists,
    third: thirdOf(decisive, finalists),
    final,
    finalPartners: lineup?.partners ?? null,
    staleSnapshotKey: isStale ? staleKey.join('#') : null,
    ...nextStepOf(stages, final),
  };
}

/** A fase montada com um empate resolvido que ainda dá para rever: até ela começar, e só se a
 *  tabela continua permitindo o que foi confirmado (fora disso, o aviso de mudança cuida). */
export function kobReviewableTie(view: KobCategoryView): number | 'final' | null {
  const hasSettledTie = (source: KobStageView): boolean => source.cut.ties.length > 0 && !source.drift;
  if (view.finalPartners && view.final) {
    return hasSettledTie(kobDecisive(view)) && !kobMatchStarted(view.final) ? 'final' : null;
  }
  const current = kobCurrentStage(view);
  const source = kobStageOf(view, current.stage - 1);
  return source && !current.started && hasSettledTie(source) ? current.stage : null;
}

/** Nenhum jogo da categoria começou: ainda dá para refazer os grupos sem perder resultado. */
export function kobCanRedoGroups(view: KobCategoryView): boolean {
  return !view.stages.some((stage) => stage.started) && !(view.final && kobMatchStarted(view.final));
}

/** Quem leva o título é a finalista do lado vencedor, nunca a parceira. */
export function kobChampion(final: TournamentMatch | null): { winner: string; partner: string; runnerUp: string } | null {
  const lineup = lineupOf(final);
  if (!final || !lineup || final.status !== 'completed' || final.winnerSide === null) return null;
  const won = final.winnerSide === 1 ? 0 : 1;
  return { winner: lineup.finalists[won], partner: lineup.partners[won], runnerUp: lineup.finalists[won === 0 ? 1 : 0] };
}

/** Quem ficou na mesma colocação em cada grupo, da melhor média por jogo para a pior. */
export function kobLevelRanking(tables: readonly KobTableView[], place: number): string[] {
  const level = tables.flatMap((table) => {
    const row = table.rows.find((candidate) => candidate.place === place);
    return row ? [{ groupId: table.groupId, order: [row.teamId], rows: [row] }] : [];
  });
  return kobQualifiers(level, level.length).qualified;
}

/** A ordem confirmada só vai ao servidor quando existe empate a resolver. */
export function kobFinalOrderToSend(finalists: readonly [string, string], ties: readonly string[][]): [string, string] | undefined {
  return ties.length > 0 ? [finalists[0], finalists[1]] : undefined;
}

export interface KobPlacement {
  stage: number;
  groupId: string;
  place: number;
}

/** Onde cada atleta parou: a última fase que jogou. */
export function kobPlacements(view: Pick<KobCategoryView, 'stages'>): Map<string, KobPlacement> {
  return new Map(
    view.stages.flatMap(({ stage, tables }) =>
      tables.flatMap(({ groupId, rows }) => rows.map((row): [string, KobPlacement] => [row.teamId, { stage, groupId, place: row.place }])),
    ),
  );
}

/** Quem ainda pode ser escolhido: nem finalista, nem a dupla da outra. */
export function kobPartnerOptions(categoryTeamIds: readonly string[], finalists: readonly [string, string], otherPartner: string | null): string[] {
  return categoryTeamIds.filter((id) => !finalists.includes(id) && id !== otherPartner);
}

export interface KobPartnerChoice {
  id: string;
  blocked: 'other_finalist' | 'other_partner' | null;
}

/** A lista do diálogo: a categoria inteira menos quem escolhe, por onde cada uma parou. */
export function kobPartnerChoices(input: {
  categoryTeamIds: readonly string[];
  finalists: readonly [string, string];
  /** 0 = 1º finalista, 1 = 2º. */
  chooser: 0 | 1;
  firstPartner: string | null;
  placements: ReadonlyMap<string, KobPlacement>;
}): KobPartnerChoice[] {
  const { categoryTeamIds, finalists, chooser, firstPartner, placements } = input;
  const otherPartner = chooser === 1 ? firstPartner : null;
  const allowed = new Set(kobPartnerOptions(categoryTeamIds, finalists, otherPartner));
  const rankOf = (id: string): number => {
    if (finalists.includes(id)) return Number.MAX_SAFE_INTEGER;
    const placement = placements.get(id);
    if (!placement) return Number.MAX_SAFE_INTEGER - 1;
    // Quem foi mais longe aparece primeiro; na mesma fase, pela colocação.
    return (KOB_MAX_LATER_STAGES + 1 - placement.stage) * 1_000 + placement.place;
  };
  return categoryTeamIds
    .filter((id) => id !== finalists[chooser])
    .map((id): KobPartnerChoice => ({ id, blocked: allowed.has(id) ? null : finalists.includes(id) ? 'other_finalist' : 'other_partner' }))
    .sort((a, b) => rankOf(a.id) - rankOf(b.id));
}
