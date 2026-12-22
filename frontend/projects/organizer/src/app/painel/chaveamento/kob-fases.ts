import {
  DOUBLES_ROTATION_SIZES,
  doublesRotation,
  kobDivergence,
  kobQualifiers,
  rankKobGroup,
  tallyKobGroup,
  type KobGame,
  type KobGroupTable,
  type KobRow,
} from '@nexago/king-of-beach';
import type { KobFinalSnapshot, KobGroupRoster } from '../data/kob-category';
import type { TournamentMatch } from '../data/matches-repository';
import type { KobDraftConfig } from '../data/tournament-create.model';
import { kobIsAllowedOrder, type KobCut } from './kob-cut-order';

/** As três fases do Rei/Rainha da Praia a partir das partidas: tabelas, corte, empates e a
 *  próxima ação do organizador. Puro. Repete a leitura de `functions/src/king-of-beach-stages.ts`,
 *  que é quem decide de verdade: mudou lá, muda aqui. */

const SECOND_STAGE_GROUP_ID = '2';
const FINALIST_COUNT = 2;
const FALLBACK_NAME = 'Atleta';

export type KobDrift = ReturnType<typeof kobDivergence>;
export type KobNextAction = 'wait_stage1' | 'build_stage2' | 'wait_stage2' | 'build_final' | 'wait_final' | 'done';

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

export interface KobCategoryView {
  config: KobDraftConfig;
  stage1: KobPhaseView;
  /** `null` quando o plano não tem segunda fase. */
  stage2: KobPhaseView | null;
  /** Quem passa da classificatória, em ordem; a confirmada pelo organizador quando já houve. */
  qualified: string[];
  /** Empates na linha de corte ainda sem ordem confirmada. */
  cutTies: string[][];
  /** Elenco com que a segunda fase foi gerada; `null` antes disso. */
  stage2Qualified: string[] | null;
  stage2Drift: KobDrift;
  /** Os dois primeiros da fase decisiva; `null` enquanto ela não termina. */
  finalists: [string, string] | null;
  /** Empate que atravessa a vaga na final, ainda sem ordem confirmada. */
  finalTie: string[] | null;
  /** O corte da classificatória, com ou sem confirmação; `null` sem segunda fase. */
  stage2Cut: KobCut | null;
  /** O corte da fase decisiva: o servidor pede a ordem sempre que há empate nele. */
  finalCut: KobCut;
  finalDrift: KobDrift;
  final: TournamentMatch | null;
  /** Parceiros gravados na final, na ordem dos finalistas dela. */
  finalPartners: [string, string] | null;
  /** Não nulo quando as partidas estão à frente do torneio em memória (outra aba gerou os grupos
   *  ou uma fase). */
  staleSnapshotKey: string | null;
  nextAction: KobNextAction;
}

export interface KobCategoryInput {
  config: KobDraftConfig;
  groups: readonly KobGroupRoster[];
  /** Só as partidas desta categoria. */
  matches: readonly TournamentMatch[];
  names: ReadonlyMap<string, string>;
  stage2Snapshot: readonly string[] | null;
  finalSnapshot: Pick<KobFinalSnapshot, 'finalists'> | null;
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

function stageMatches(matches: readonly TournamentMatch[], stage: 1 | 2): TournamentMatch[] {
  return matches.filter((m) => m.kob && !m.kob.isFinal && m.kob.stage === stage).sort((a, b) => a.matchNumber - b.matchNumber);
}

/** Grupos da classificatória lidos dos jogos, para quando o torneio em memória ainda não os tem. */
export function kobGroupsFromMatches(matches: readonly TournamentMatch[]): KobGroupRoster[] {
  const games = stageMatches(matches, 1);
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

interface StageResult {
  phase: KobPhaseView;
  qualified: string[];
  cut: KobCut;
  openTies: string[][];
  drift: KobDrift;
}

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
    phase: { tables, matches: [...matches], count: countGames(matches), complete, started: matches.some(kobMatchStarted) },
    qualified,
    cut: { tables: groupTables, proposed: cut.qualified, ties },
    openTies,
    drift: complete && snapshot && !isConfirmed ? kobDivergence(snapshot, current) : null,
  };
}

const sameIds = (a: readonly string[] | null, b: readonly string[] | null): boolean => (a ?? []).join('|') === (b ?? []).join('|');

const groupsKey = (groups: readonly KobGroupRoster[]): string =>
  groups.map(({ id, teamIds }) => `${id}:${teamIds.join('|')}`).sort().join('/');

/** Os grupos (ou o tamanho da segunda fase) dos jogos não são os do torneio em memória. */
function isPlanStale(input: KobCategoryInput, games2: readonly TournamentMatch[]): boolean {
  const played = kobGroupsFromMatches(input.matches);
  if (played.length === 0) return false;
  const expectedGames = input.config.qualifiers > 0 ? rotationOf(input.config.qualifiers).length : 0;
  return groupsKey(played) !== groupsKey(input.groups) || games2.length !== expectedGames;
}

/** As partidas mandam: elas chegam ao vivo, o documento do torneio não. */
function rosterOfSecondStage(games: readonly TournamentMatch[], snapshot: readonly string[] | null): string[] | null {
  if (games.length === 0) return snapshot ? [...snapshot] : null;
  if (games.some((m) => m.kob!.isPlaceholder)) return null;
  return rosterFromGames(games);
}

function lineupOf(final: TournamentMatch | null): { finalists: [string, string]; partners: [string, string] } | null {
  const kob = final?.kob;
  if (!kob || kob.isPlaceholder || !kob.finalists) return null;
  const { A, B } = kob.finalists;
  const partnerOf = (side: readonly string[], finalist: string): string => side.find((id) => id !== finalist) ?? '';
  return { finalists: [A, B], partners: [partnerOf(kob.sideA, A), partnerOf(kob.sideB, B)] };
}

function nextActionOf(view: Pick<KobCategoryView, 'stage1' | 'stage2' | 'stage2Qualified' | 'final'>, isFinalBuilt: boolean): KobNextAction {
  if (isFinalBuilt) return kobChampion(view.final) ? 'done' : 'wait_final';
  if (!view.stage1.complete && !view.stage2?.started) return 'wait_stage1';
  if (!view.stage2) return 'build_final';
  if (!view.stage2Qualified) return 'build_stage2';
  return view.stage2.complete ? 'build_final' : 'wait_stage2';
}

function pairOf(ids: readonly string[]): [string, string] | null {
  return ids.length === FINALIST_COUNT ? [ids[0]!, ids[1]!] : null;
}

export function buildKobCategoryView(input: KobCategoryInput): KobCategoryView {
  const { config, matches, names } = input;
  const hasSecondStage = config.qualifiers > 0;
  const final = matches.find((m) => m.kob?.isFinal) ?? null;
  const lineup = lineupOf(final);
  const finalistsSnapshot = lineup?.finalists ?? null;
  const groups = input.groups.length > 0 ? input.groups : kobGroupsFromMatches(matches);
  const games2 = stageMatches(matches, 2);
  const stage2Qualified = hasSecondStage ? rosterOfSecondStage(games2, input.stage2Snapshot) : null;
  const shared = { pointsPerWin: config.pointsPerWin, names };

  const first = resolveStage({
    ...shared,
    matches: stageMatches(matches, 1),
    groups,
    count: hasSecondStage ? config.qualifiers : FINALIST_COUNT,
    snapshot: hasSecondStage ? stage2Qualified : finalistsSnapshot,
  });
  const second = hasSecondStage
    ? resolveStage({
        ...shared,
        matches: games2,
        groups: stage2Qualified ? [{ id: SECOND_STAGE_GROUP_ID, teamIds: stage2Qualified }] : [],
        count: FINALIST_COUNT,
        snapshot: finalistsSnapshot,
      })
    : null;
  const decisive = second ?? first;

  const isStale = isPlanStale(input, games2) || !sameIds(stage2Qualified, hasSecondStage ? input.stage2Snapshot : null) || !sameIds(finalistsSnapshot, input.finalSnapshot?.finalists ?? null);
  const base = { stage1: first.phase, stage2: second?.phase ?? null, stage2Qualified, final };
  return {
    ...base,
    config,
    qualified: hasSecondStage ? first.qualified : [],
    cutTies: hasSecondStage ? first.openTies : [],
    stage2Drift: hasSecondStage ? first.drift : null,
    finalists: decisive.phase.complete ? pairOf(decisive.qualified) : null,
    finalTie: decisive.openTies[0] ?? null,
    stage2Cut: hasSecondStage ? first.cut : null,
    finalCut: decisive.cut,
    finalDrift: decisive.drift,
    finalPartners: lineup?.partners ?? null,
    staleSnapshotKey: isStale ? [(stage2Qualified ?? []).join('|'), (finalistsSnapshot ?? []).join('|'), groupsKey(kobGroupsFromMatches(matches)), games2.length].join('#') : null,
    nextAction: nextActionOf(base, lineup !== null),
  };
}

/** A fase montada com um empate resolvido que ainda dá para rever: até ela começar, e só se a
 *  tabela continua permitindo o que foi confirmado (fora disso, o aviso de mudança cuida). */
export function kobReviewableTie(view: KobCategoryView): 'stage2' | 'final' | null {
  if (view.finalPartners && view.final) {
    return view.finalCut.ties.length > 0 && !view.finalDrift && !kobMatchStarted(view.final) ? 'final' : null;
  }
  const isStage2Waiting = view.stage2Qualified !== null && !view.stage2?.started;
  return isStage2Waiting && !view.stage2Drift && (view.stage2Cut?.ties.length ?? 0) > 0 ? 'stage2' : null;
}

/** Nenhum jogo da categoria começou: ainda dá para refazer os grupos sem perder resultado. */
export function kobCanRedoGroups(view: KobCategoryView): boolean {
  return !view.stage1.started && !view.stage2?.started && !(view.final && kobMatchStarted(view.final));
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
  stage: 1 | 2;
  groupId: string;
  place: number;
}

/** Onde cada atleta parou: a última fase que jogou. */
export function kobPlacements(view: Pick<KobCategoryView, 'stage1' | 'stage2'>): Map<string, KobPlacement> {
  const entries = (phase: KobPhaseView | null, stage: 1 | 2): [string, KobPlacement][] =>
    (phase?.tables ?? []).flatMap((table) => table.rows.map((row): [string, KobPlacement] => [row.teamId, { stage, groupId: table.groupId, place: row.place }]));
  return new Map([...entries(view.stage1, 1), ...entries(view.stage2, 2)]);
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
    if (!placement) return 10_000;
    return placement.stage === 2 ? placement.place : 1_000 + placement.place;
  };
  return categoryTeamIds
    .filter((id) => id !== finalists[chooser])
    .map((id): KobPartnerChoice => ({ id, blocked: allowed.has(id) ? null : finalists.includes(id) ? 'other_finalist' : 'other_partner' }))
    .sort((a, b) => rankOf(a.id) - rankOf(b.id));
}
