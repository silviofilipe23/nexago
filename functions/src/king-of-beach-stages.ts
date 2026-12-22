/**
 * Rei/Rainha da Praia: monta cada fase seguinte e a final sobre as vagas que a
 * primeira geração já criou, e compara o retrato gravado com a tabela atual.
 * Spec: docs/superpowers/specs/2026-12-21-rei-rainha-da-praia-design.md (4.2).
 *
 * Módulo puro: devolve o que gravar e o que apagar; a callable faz o I/O.
 */

import {doublesRotation} from "./doubles-rotation";
import {kobRoundFields, kobSideKey} from "./king-of-beach-builder";
import {
  KOB_FINALIST_COUNT,
  isKobGroupSize,
  kobDecisiveStage,
  kobStageName,
  kobStageQualifiers,
} from "./king-of-beach-config";
import type {KobConfig} from "./king-of-beach-config";
import {kobSeatAthletes, kobStageLayouts} from "./king-of-beach-layout";
import {
  compareAcrossGroups,
  kobDivergence,
  kobGameFromMatch,
  kobQualifiers,
  kobTiedClusters,
  rankKobGroup,
  tallyKobGroup,
} from "./king-of-beach-standings";
import type {KobDivergence, KobGame, KobGroupTable, KobRow} from "./king-of-beach-standings";
import {LIVE_MATCH_FIELDS} from "./match-live-fields";
import {
  KobMatchType,
  MatchStatus,
  isKingOfBeachMatch,
  isMatchCanceled,
  isMatchCompleted,
  isMatchInProgress,
  isMatchScheduled,
  isVacantKobMatch,
  normalizeMatchType,
} from "./match-status";

const FALLBACK_ATHLETE_NAME = "Atleta";

export class KobStageError extends Error {
  /** `details` vira campo do `HttpsError`, ao lado do `reason`. */
  constructor(
    message: string,
    readonly reason: string,
    readonly details: Record<string, unknown> = {},
  ) {
    super(message);
    this.name = "KobStageError";
  }
}

export type KobMatchDoc = {id: string; data: Record<string, unknown>};

export type KobGroupRoster = {id: string; teamIds: string[]};

/** Os grupos das fases já montadas: número da fase (2 em diante) → composição. */
export type KobBuiltStages = ReadonlyMap<number, readonly KobGroupRoster[]>;

export interface KobMatchFill {
  matchId: string;
  /** Campos a gravar por cima do doc da vaga (`update`, sem apagar agenda e quadra). */
  fields: Record<string, unknown>;
  /** Campos a remover do doc: a partida deixou de ser vaga. */
  deleteFields: readonly string[];
}

export interface KobNextStagePlan {
  /** Retrato para `categoryOps[cat].kobStage{N}`: quem passou, em ordem, e em que grupo caiu. */
  qualified: string[];
  groups: KobGroupRoster[];
  fills: KobMatchFill[];
}

export interface KobFinalPlan {
  finalists: [string, string];
  partners: [string, string];
  third: string | null;
  fill: KobMatchFill;
}

export interface KobStageDrift {
  /** Por fase montada (2 em diante). */
  stages: ReadonlyMap<number, KobDivergence | null>;
  final: KobDivergence | null;
}

const SLOT_ONLY_FIELDS: readonly string[] = ["kobSlots"];

/**
 * Em andamento, concluída, com vencedor ou com placar lançado. Vaga nunca
 * começou: a mesa grava direto no doc, e placar sem atletas é engano dela.
 */
export function kobMatchStarted(data: Record<string, unknown>): boolean {
  if (isVacantKobMatch(data)) return false;
  return (
    isMatchInProgress(data.status) ||
    isMatchCompleted(data.status) ||
    String(data.winnerId ?? "").trim() !== "" ||
    (Array.isArray(data.sets) && data.sets.length > 0)
  );
}

function hasValue(value: unknown): boolean {
  if (Array.isArray(value)) return value.length > 0;
  return value !== undefined && value !== null && value !== "";
}

/**
 * O que limpar ao preencher uma vaga em que a mesa lançou placar: ela volta a
 * agendada, sem nada do ao vivo. `null` = não é vaga ou está limpa. O
 * cancelamento é decisão do organizador e fica.
 */
export function kobSlotResidueReset(
  data: Record<string, unknown>,
): {status: string; deleteFields: readonly string[]} | null {
  if (!isVacantKobMatch(data)) return null;
  const keepsStatus = isMatchScheduled(data.status) || isMatchCanceled(data.status);
  if (keepsStatus && !LIVE_MATCH_FIELDS.some((field) => hasValue(data[field]))) return null;
  return {
    status: keepsStatus ? String(data.status) : MatchStatus.scheduled,
    deleteFields: LIVE_MATCH_FIELDS,
  };
}

/** Pelo tipo, nunca pelo grupo: com 6+ grupos existe um "F" na classificatória. */
function isFinalMatch({data}: KobMatchDoc): boolean {
  return normalizeMatchType(data.matchType) === normalizeMatchType(KobMatchType.final);
}

export function kobStageMatches(matches: readonly KobMatchDoc[], stage: number): KobMatchDoc[] {
  return matches
    .filter((match) =>
      isKingOfBeachMatch(match.data.matchType) && !isFinalMatch(match) && match.data.kobStage === stage)
    .sort((a, b) => Number(a.data.matchNumber) - Number(b.data.matchNumber));
}

function gamesInGroup(size: number): number | null {
  return isKobGroupSize(size) ? doublesRotation(size).length : null;
}

/**
 * As tabelas da fase. `complete` só quando todo grupo tem o rodízio inteiro
 * concluído e com vencedor: jogo faltando ou sem vencedor deixaria a ordem errada.
 */
export function kobGroupTables(
  matches: readonly KobMatchDoc[],
  stage: number,
  groups: readonly KobGroupRoster[],
  pointsPerWin: number,
): {tables: KobGroupTable[]; complete: boolean} {
  const inStage = kobStageMatches(matches, stage);
  const results = groups.map((group) => {
    const games = inStage
      .filter((match) => match.data.kobGroupId === group.id)
      .map((match) => kobGameFromMatch(match.data))
      .filter((game): game is KobGame => game !== null);
    const rows = tallyKobGroup(group.teamIds, games, pointsPerWin);
    const decided = games.filter((game) => game.winner !== null).length;
    return {
      table: {groupId: group.id, order: rankKobGroup(rows, group.teamIds), rows},
      complete: decided === gamesInGroup(group.teamIds.length),
    };
  });
  return {
    tables: results.map((result) => result.table),
    complete: results.length > 0 && results.every((result) => result.complete),
  };
}

/**
 * A ordem só difere da proposta por trocas dentro de um empate da linha de
 * corte: quem não está empatado continua exatamente na sua posição.
 */
function respectsTies(
  order: readonly string[],
  proposed: readonly string[],
  ties: readonly string[][],
): boolean {
  return (
    order.length === proposed.length &&
    new Set(order).size === order.length &&
    order.every((id, i) =>
      id === proposed[i] || ties.some((tie) => tie.includes(id) && tie.includes(proposed[i]!)))
  );
}

/** Uma colocação de um grupo. Quem a ocupa pode mudar dentro do empate do grupo. */
interface KobSeat {
  readonly table: KobGroupTable;
  readonly level: number;
}

function seatOf(teamId: string, tables: readonly KobGroupTable[]): KobSeat | null {
  const table = tables.find(({order}) => order.includes(teamId));
  return table ? {table, level: table.order.indexOf(teamId)} : null;
}

function rowAt({table, level}: KobSeat): KobRow | undefined {
  return table.rows.find((row) => row.teamId === table.order[level]);
}

function isTiedInGroup(table: KobGroupTable, a: string, b: string): boolean {
  return a === b || kobTiedClusters(table.rows).some((tie) => tie.includes(a) && tie.includes(b));
}

/**
 * A colocação que `teamId` precisa ter no próprio grupo para sair na posição de
 * `proposedId`: a do mesmo nível, empatada com a dele entre os grupos e ao
 * alcance do atleta pelo empate do grupo. `null` = não há.
 */
function seatForPosition(
  teamId: string,
  proposedId: string,
  tables: readonly KobGroupTable[],
): KobSeat | null {
  const target = seatOf(proposedId, tables);
  const own = seatOf(teamId, tables);
  if (!target || !own) return null;
  const seat: KobSeat = {table: own.table, level: target.level};
  const holder = seat.table.order[seat.level];
  if (holder === undefined || !isTiedInGroup(seat.table, teamId, holder)) return null;
  if (seat.table.groupId === target.table.groupId) return seat;
  const [row, targetRow] = [rowAt(seat), rowAt(target)];
  return row && targetRow && compareAcrossGroups(row, targetRow) === 0 ? seat : null;
}

/**
 * Existe uma ordenação dos empatados de cada grupo que, passada pelo corte por
 * nível, dá esta lista. Os empatados de um grupo têm números idênticos, então
 * trocá-los não move as colocações: basta cada atleta caber numa colocação da
 * sua posição, sem duas pessoas na mesma. Sem isso, o empate encadeado deixaria
 * passar dois do mesmo grupo no lugar do 1º de outro.
 */
function isReachable(
  order: readonly string[],
  proposed: readonly string[],
  tables: readonly KobGroupTable[],
): boolean {
  const seats = order.map((id, i) => seatForPosition(id, proposed[i]!, tables));
  const taken = new Set(seats.map((seat) => seat && seat.table.order[seat.level]));
  return !taken.has(null) && taken.size === order.length;
}

/** O que o organizador pode confirmar, e o que um retrato pode ser sem divergir. */
function isAllowedOrder(
  order: readonly string[],
  tables: readonly KobGroupTable[],
  {qualified, cutTies}: {qualified: readonly string[]; cutTies: readonly string[][]},
): boolean {
  return respectsTies(order, qualified, cutTies) && isReachable(order, qualified, tables);
}

/** Quem passa: a proposta da tabela, ou a ordem que o organizador confirmou no empate. */
function resolveCut(
  tables: readonly KobGroupTable[],
  count: number,
  confirmedOrder: readonly string[] | undefined,
): string[] {
  const cut = kobQualifiers(tables, count);
  const {qualified: proposed, cutTies: ties} = cut;
  if (!confirmedOrder && ties.length === 0) return proposed;
  if (confirmedOrder && isAllowedOrder(confirmedOrder, tables, cut)) return [...confirmedOrder];
  const message = ties.length > 0
    ? "Há empate na última vaga. Confirme a ordem dos atletas empatados para continuar."
    : "A classificação mudou desde a confirmação. Confira a ordem e tente de novo.";
  throw new KobStageError(message, "kob_cut_tie", {ties, proposed});
}

function assertNotStarted(matches: readonly KobMatchDoc[], message: string): void {
  if (matches.some((match) => kobMatchStarted(match.data))) {
    throw new KobStageError(message, "kob_next_stage_started");
  }
}

/** As tabelas de uma fase, pela composição em que ela foi montada. */
function tablesOfStage(
  stage: number,
  {config, groups, builtStages, matches}: {
    config: KobConfig;
    groups: readonly KobGroupRoster[];
    builtStages: KobBuiltStages;
    matches: readonly KobMatchDoc[];
  },
): {rosters: readonly KobGroupRoster[]; tables: KobGroupTable[]; complete: boolean} {
  const rosters = stage === 1 ? groups : builtStages.get(stage) ?? [];
  return {rosters, ...kobGroupTables(matches, stage, rosters, config.pointsPerWin)};
}

/** Preenche as vagas de uma fase. Chamar de novo, antes do primeiro jogo, é regerar. */
export function planNextStage(input: {
  config: KobConfig;
  /** A fase a montar: 2 em diante. */
  stage: number;
  /** Os grupos da classificatória. */
  groups: readonly KobGroupRoster[];
  builtStages: KobBuiltStages;
  matches: readonly KobMatchDoc[];
  names: ReadonlyMap<string, string>;
  confirmedOrder?: readonly string[];
}): KobNextStagePlan {
  const {config, stage, groups, matches, names, confirmedOrder} = input;
  const layout = kobStageLayouts(config, groups.map((group) => group.id))
    .find((candidate) => candidate.stage === stage);
  if (!layout) {
    throw new KobStageError(
      stage === 2
        ? "Esta categoria não tem segunda fase: os dois primeiros do grupo vão direto à final."
        : `Esta categoria não tem ${kobStageName(stage)}.`,
      "kob_no_second_stage",
    );
  }
  const name = kobStageName(stage);
  const slots = kobStageMatches(matches, stage);
  assertNotStarted(slots, `A ${name} já começou e não pode mais ser gerada de novo.`);

  const {rosters, tables, complete} = tablesOfStage(stage - 1, input);
  if (!complete) {
    throw new KobStageError(
      `Encerre todos os jogos da ${kobStageName(stage - 1)} antes de gerar a ${name}.`,
      "kob_stage_incomplete",
    );
  }
  const qualified = resolveCut(tables, kobStageQualifiers(config, stage - 1), confirmedOrder);
  const stageGroups = kobSeatAthletes(
    layout.groups,
    qualified,
    rosters.map((roster) => roster.id),
    (teamId) => rosters.find((roster) => roster.teamIds.includes(teamId))?.id,
  );
  const fills = stageGroups.flatMap(({id, teamIds}) => {
    const games = kobRoundFields({stage, groupId: id, athleteIds: teamIds, names});
    const groupSlots = slots.filter((slot) => slot.data.kobGroupId === id);
    if (games.length !== groupSlots.length) {
      throw new KobStageError(
        `Os jogos da ${name} não batem com o número de classificados. Gere a chave novamente.`,
        "kob_invalid_layout",
        {expected: games.length, found: groupSlots.length},
      );
    }
    return games.map((fields, i) => ({
      matchId: groupSlots[i]!.id,
      fields,
      deleteFields: SLOT_ONLY_FIELDS,
    }));
  });
  return {qualified, groups: stageGroups, fills};
}

/**
 * Montar `stage` de novo desfaz tudo o que vem depois dela. Se alguma dessas
 * fases já começou, a operação é recusada.
 */
export function assertLaterStagesOpen(
  config: KobConfig,
  stage: number,
  matches: readonly KobMatchDoc[],
): void {
  const rebuilt = `A ${kobStageName(stage)} não pode mais ser gerada de novo.`;
  for (let later = stage + 1; later <= kobDecisiveStage(config); later += 1) {
    assertNotStarted(
      kobStageMatches(matches, later), `A ${kobStageName(later)} já começou. ${rebuilt}`);
  }
  assertNotStarted(matches.filter(isFinalMatch), `A final já começou. ${rebuilt}`);
}

function assertPartners(
  partners: readonly [string, string],
  finalists: readonly [string, string],
  categoryTeamIds: readonly string[],
): void {
  const invalid = (message: string): KobStageError =>
    new KobStageError(message, "kob_invalid_partner");
  if (partners.some((id) => finalists.includes(id))) {
    throw invalid("Um finalista não pode ser escolhido como parceiro.");
  }
  if (partners[0] === partners[1]) {
    throw invalid("Os dois finalistas não podem escolher o mesmo parceiro.");
  }
  if (partners.some((id) => !categoryTeamIds.includes(id))) {
    throw invalid("O parceiro precisa ser um atleta inscrito nesta categoria.");
  }
}

function finalFill(
  matchId: string,
  finalists: readonly [string, string],
  partners: readonly [string, string],
  names: ReadonlyMap<string, string>,
): KobMatchFill {
  const nameOf = (id: string): string => names.get(id) || FALLBACK_ATHLETE_NAME;
  const describe = (side: readonly string[]): string => side.map(nameOf).join(" / ");
  const sideA: [string, string] = [finalists[0], partners[0]];
  const sideB: [string, string] = [finalists[1], partners[1]];
  return {
    matchId,
    fields: {
      teamAId: kobSideKey(...sideA),
      teamBId: kobSideKey(...sideB),
      teamADescription: describe(sideA),
      teamBDescription: describe(sideB),
      kobSideA: sideA,
      kobSideB: sideB,
      kobTeamIds: [...sideA, ...sideB],
      kobSitsOut: [],
      kobFinalists: {A: finalists[0], B: finalists[1]},
    },
    deleteFields: SLOT_ONLY_FIELDS,
  };
}

/** Todos os atletas da fase, na ordem do corte. */
const rankAll = (tables: readonly KobGroupTable[]): string[] =>
  kobQualifiers(tables, tables.reduce((total, table) => total + table.order.length, 0)).qualified;

/** Preenche a final. `partners` segue a ordem dos finalistas: [do 1º, do 2º]. */
export function planFinal(input: {
  config: KobConfig;
  groups: readonly KobGroupRoster[];
  builtStages: KobBuiltStages;
  matches: readonly KobMatchDoc[];
  names: ReadonlyMap<string, string>;
  categoryTeamIds: readonly string[];
  partners: readonly [string, string];
  confirmedOrder?: readonly [string, string];
}): KobFinalPlan {
  const {config, matches, names, partners} = input;
  const final = matches.find(isFinalMatch);
  if (!final) {
    throw new KobStageError("A partida da final não existe. Gere a chave novamente.", "kob_invalid_layout");
  }
  assertNotStarted([final], "A final já começou e não pode mais ser montada de novo.");

  const {tables, complete} = tablesOfStage(kobDecisiveStage(config), input);
  if (!complete) {
    throw new KobStageError(
      "Encerre todos os jogos da fase anterior antes de montar a final.",
      "kob_stage_incomplete",
    );
  }
  const [first, second] = resolveCut(tables, KOB_FINALIST_COUNT, input.confirmedOrder);
  const finalists: [string, string] = [first!, second!];
  assertPartners(partners, finalists, input.categoryTeamIds);
  return {
    finalists,
    partners: [partners[0], partners[1]],
    // Num empate resolvido pelo organizador, o 3º é o melhor dos que ficaram.
    third: rankAll(tables).find((id) => !finalists.includes(id)) ?? null,
    fill: finalFill(final.id, finalists, partners, names),
  };
}

/** Um empate que o organizador resolveu não é divergência: a tabela continua permitindo o retrato. */
function driftFrom(
  snapshot: readonly string[],
  tables: readonly KobGroupTable[],
  count: number,
): KobDivergence | null {
  const cut = kobQualifiers(tables, count);
  return isAllowedOrder(snapshot, tables, cut) ? null : kobDivergence(snapshot, cut.qualified);
}

/**
 * Diferença entre o retrato gravado de cada fase e a tabela atual da anterior.
 * Fase não montada ou com jogo reaberto devolve `null`: não há o que comparar.
 */
export function kobStageDrift(input: {
  config: KobConfig;
  groups: readonly KobGroupRoster[];
  matches: readonly KobMatchDoc[];
  /** Quem entrou em cada fase montada, na ordem gravada: fase (2 em diante) → atletas. */
  qualifiedByStage: ReadonlyMap<number, readonly string[]>;
  builtStages: KobBuiltStages;
  finalists: readonly [string, string] | null;
}): KobStageDrift {
  const {config, qualifiedByStage, finalists} = input;
  const stages = [...qualifiedByStage].map(([stage, snapshot]): [number, KobDivergence | null] => {
    const previous = tablesOfStage(stage - 1, input);
    const count = kobStageQualifiers(config, stage - 1);
    return [stage, previous.complete ? driftFrom(snapshot, previous.tables, count) : null];
  });
  const decisive = tablesOfStage(kobDecisiveStage(config), input);
  return {
    stages: new Map(stages),
    final: finalists && decisive.complete
      ? driftFrom(finalists, decisive.tables, KOB_FINALIST_COUNT)
      : null,
  };
}
