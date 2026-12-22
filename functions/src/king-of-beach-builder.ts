/**
 * Rei/Rainha da Praia: monta as partidas da categoria (classificatória, vagas
 * das fases seguintes e final). Inscrição individual; as duplas mudam a cada jogo.
 * Spec: docs/superpowers/specs/2026-12-21-rei-rainha-da-praia-design.md.
 *
 * Funções puras: os timestamps são da callable que grava.
 */

import {doublesRotation} from "./doubles-rotation";
import type {DoublesGame} from "./doubles-rotation";
import {
  KOB_MAX_GROUP,
  KOB_MAX_GROUP_COUNT,
  KOB_MIN_GROUP,
  KobBracketError,
  isKobGroupSize,
  kobDecisiveStage,
  kobGroupSizes,
  kobLaterStages,
  kobLayoutError as layoutError,
  kobPhaseProfile,
  kobScoringIssue,
  kobStagesIssue,
  resolveKobConfig,
} from "./king-of-beach-config";
import type {KobConfig, KobScoring} from "./king-of-beach-config";
import {kobFinalistLabels, kobStageLayouts} from "./king-of-beach-layout";
import type {KobStageLayout} from "./king-of-beach-layout";
import {kocSnakeDistribute} from "./koc-bracket-builders";
import {KobMatchType, MatchStatus} from "./match-status";
import type {ScoringProfile} from "./sports/scoring";

export {KOB_MAX_GROUP, KOB_MIN_GROUP, KobBracketError, kobGroupSizes, resolveKobConfig};
export type {KobConfig, KobScoring, KobStagePlan} from "./king-of-beach-config";

export const KOB_BRACKET_FORMAT = "king_of_beach";
const FINAL_GROUP_ID = "F";
const FALLBACK_ATHLETE_NAME = "Atleta";
/** Rótulo do parceiro que cada finalista ainda vai escolher. */
export const KOB_PARTNER_LABEL = "parceiro";

export interface KobGroup {
  id: string;
  teamIds: string[];
}

export interface KobCategoryDocs {
  /** O plano efetivo desta geração, não o planejado na criação. */
  config: KobConfig;
  groups: KobGroup[];
  docs: Array<Record<string, unknown>>;
}

/** Distribui a semeadura em serpentina: A, B, C, C, B, A, A… */
export function kobSerpentineGroups(
  teamIds: readonly string[],
  sizes: readonly number[],
): KobGroup[] {
  return kocSnakeDistribute([...teamIds], [...sizes]).map((roster, i) => ({
    id: String.fromCharCode("A".charCodeAt(0) + i),
    teamIds: roster,
  }));
}

/** Os grupos vêm do pedido: o tipo só vale depois daqui. */
function assertGroupShape(groups: unknown): asserts groups is readonly KobGroup[] {
  const isGroup = (raw: unknown): boolean => {
    const {id, teamIds} = (raw ?? {}) as Record<string, unknown>;
    return typeof id === "string" && Array.isArray(teamIds) &&
      teamIds.every((teamId) => typeof teamId === "string");
  };
  if (!Array.isArray(groups) || !groups.every(isGroup)) {
    throw layoutError("Os grupos chegaram incompletos. Monte os grupos novamente.");
  }
}

function assertGroupIds(groups: readonly KobGroup[]): void {
  if (groups.length < 1 || groups.length > KOB_MAX_GROUP_COUNT) {
    throw layoutError(`A categoria precisa ter de 1 a ${KOB_MAX_GROUP_COUNT} grupos (há ${groups.length}).`);
  }
  const ids = new Set(groups.map((g) => g.id));
  if (ids.size !== groups.length || ids.has("")) {
    throw layoutError("Há grupo sem identificação ou repetido. Monte os grupos novamente.");
  }
}

function assertRosters(groups: readonly KobGroup[], teamIds: readonly string[]): void {
  const wrongSize = groups.find((g) => !isKobGroupSize(g.teamIds.length));
  if (wrongSize) {
    throw layoutError(
      `O grupo ${wrongSize.id} tem ${wrongSize.teamIds.length} atletas. Cada grupo precisa ` +
        `ter de ${KOB_MIN_GROUP} a ${KOB_MAX_GROUP}.`,
      {groupId: wrongSize.id, size: wrongSize.teamIds.length},
    );
  }
  const placed = groups.flatMap((g) => g.teamIds);
  const placedSet = new Set(placed);
  if (placedSet.size !== placed.length) {
    throw layoutError("Há atleta repetido nos grupos. Monte os grupos novamente.");
  }
  const paid = new Set(teamIds);
  if (placedSet.size !== paid.size || placed.some((id) => !paid.has(id))) {
    throw layoutError(
      "As inscrições confirmadas mudaram desde a montagem dos grupos. " +
        "Recarregue a página e monte novamente.",
    );
  }
}

type KobCut = Pick<KobConfig, "qualifiers" | "stages">;

function assertQualifiers(cut: KobCut, groupCount: number, athleteCount: number): void {
  const {qualifiers} = cut;
  const invalid = (message: string): KobBracketError =>
    new KobBracketError(message, "kob_invalid_qualifiers", {qualifiers, athleteCount});
  if (qualifiers === 0) {
    if (groupCount === 1) return;
    throw invalid("Só dá para pular a segunda fase quando há um grupo só.");
  }
  const issue = kobStagesIssue(cut);
  if (issue) throw invalid(issue);
  if (qualifiers >= athleteCount) {
    throw invalid(
      `Com ${athleteCount} atletas, classificar ${qualifiers} não elimina ninguém. ` +
        "Reduza os classificados.",
    );
  }
}

/** Grupos de 4 a 8 que fecham exatamente com os pagos, e cortes que cortam. */
export function assertKobLayout(
  groups: readonly KobGroup[],
  teamIds: readonly string[],
  cut: KobCut,
): void {
  assertGroupShape(groups);
  assertGroupIds(groups);
  assertRosters(groups, teamIds);
  assertQualifiers(cut, groups.length, teamIds.length);
}

function assertScoring(config: KobConfig): void {
  const issue = kobScoringIssue(config);
  if (issue) throw new KobBracketError(issue, "kob_invalid_scoring");
}

/** Chave estável de uma dupla de um jogo só. Não existe doc em `teams` para ela. */
export function kobSideKey(a: string, b: string): string {
  return a < b ? `kobside_${a}_${b}` : `kobside_${b}_${a}`;
}

/**
 * Id solo do campeão: o finalista do lado vencedor, não a chave de lado. Vazio
 * quando a final não tem vencedor válido ou finalistas gravados.
 */
export function kobChampionTeamId(match: Record<string, unknown>): string {
  const winnerId = String(match.winnerId ?? "").trim();
  if (!winnerId) return "";
  const finalists = (match.kobFinalists ?? {}) as Record<string, unknown>;
  if (winnerId === match.teamAId) return String(finalists.A ?? "").trim();
  if (winnerId === match.teamBId) return String(finalists.B ?? "").trim();
  return "";
}

const sideDescription = (side: readonly [string, string]): string => side.join(" / ");

const pickSide = (
  side: DoublesGame["sideA"],
  values: readonly string[],
): [string, string] => [values[side[0]]!, values[side[1]]!];

/**
 * Os campos próprios de cada jogo do rodízio de um grupo, na ordem de disputa.
 * `athleteIds` está em ordem de entrada no grupo (semeadura ou classificação).
 */
export function kobRoundFields(input: {
  stage: number;
  groupId: string;
  athleteIds: readonly string[];
  names: ReadonlyMap<string, string>;
}): Array<Record<string, unknown>> {
  const {stage, groupId, athleteIds, names} = input;
  const displayNames = athleteIds.map((id) => names.get(id) || FALLBACK_ATHLETE_NAME);
  return doublesRotation(athleteIds.length).map((game) => {
    const sideA = pickSide(game.sideA, athleteIds);
    const sideB = pickSide(game.sideB, athleteIds);
    return {
      round: game.round,
      kobStage: stage,
      kobGroupId: groupId,
      teamAId: kobSideKey(...sideA),
      teamBId: kobSideKey(...sideB),
      teamADescription: sideDescription(pickSide(game.sideA, displayNames)),
      teamBDescription: sideDescription(pickSide(game.sideB, displayNames)),
      kobSideA: sideA,
      kobSideB: sideB,
      kobTeamIds: [...sideA, ...sideB],
      kobSitsOut: game.sitsOut.map((i) => athleteIds[i]!),
    };
  });
}

/** Jogo cujos atletas ainda não são conhecidos: lados vazios e rótulos de quem vem. */
function plannedFields(
  slots: {A: [string, string]; B: [string, string]},
): Record<string, unknown> {
  return {
    teamAId: "",
    teamBId: "",
    teamADescription: sideDescription(slots.A),
    teamBDescription: sideDescription(slots.B),
    kobSideA: [],
    kobSideB: [],
    kobTeamIds: [],
    kobSitsOut: [],
    kobSlots: slots,
  };
}

/** Por rodada, intercalando os grupos (A1, B1, A2, B2…). */
function interleaveGroups(byGroup: ReadonlyArray<Array<Record<string, unknown>>>): Array<Record<string, unknown>> {
  const lastRound = Math.max(...byGroup.flat().map((game) => Number(game.round)));
  return Array.from({length: lastRound}, (_, i) => i + 1).flatMap((round) =>
    byGroup.flatMap((games) => games.filter((game) => game.round === round)));
}

function firstStageFields(
  groups: readonly KobGroup[],
  names: ReadonlyMap<string, string>,
): Array<Record<string, unknown>> {
  return interleaveGroups(groups.map((g) =>
    kobRoundFields({stage: 1, groupId: g.id, athleteIds: g.teamIds, names})));
}

/**
 * Os jogos de uma fase ainda sem atletas, na ordem de disputa. Serve à geração e
 * a quem desfaz uma fase já montada.
 */
export function kobStageSlotFields({stage, groups}: KobStageLayout): Array<Record<string, unknown>> {
  return interleaveGroups(groups.map(({id, seats}) => {
    const labels = seats.map((seat) => seat.label);
    return doublesRotation(seats.length).map((game) => ({
      round: game.round,
      kobStage: stage,
      kobGroupId: id,
      ...plannedFields({A: pickSide(game.sideA, labels), B: pickSide(game.sideB, labels)}),
    }));
  }));
}

/** A final ainda sem finalistas: serve à geração e a quem desfaz uma final já montada. */
export function kobFinalSlotFields(config: KobCut): Record<string, unknown> {
  const [first, second] = kobFinalistLabels(kobDecisiveStage(config));
  return {
    round: 1,
    kobStage: null,
    kobGroupId: FINAL_GROUP_ID,
    ...plannedFields({A: [first!, KOB_PARTNER_LABEL], B: [second!, KOB_PARTNER_LABEL]}),
  };
}

/** A prévia do organizador manda; sem ela, serpentina da semeadura. */
function resolveGroups(
  teamIds: readonly string[],
  groupsPreview: ReadonlyArray<KobGroup>,
  groupCount: number,
): KobGroup[] {
  assertGroupShape(groupsPreview);
  if (groupsPreview.length === 0) {
    return kobSerpentineGroups(teamIds, kobGroupSizes(teamIds.length, groupCount));
  }
  return groupsPreview.map((g) => ({
    id: g.id.trim(),
    teamIds: g.teamIds.map((id) => id.trim()),
  }));
}

/** Todas as partidas da categoria, da classificatória à final. */
export function buildKobCategoryDocs(input: {
  teamIds: string[];
  names: ReadonlyMap<string, string>;
  groupsPreview: ReadonlyArray<KobGroup>;
  bracketConfig: Record<string, unknown> | undefined;
  categoryMeta: Record<string, unknown> | undefined;
  tournamentId: string;
  categoryId: string;
  bestOf: number;
  scoringProfile: ScoringProfile;
}): KobCategoryDocs {
  const requested = resolveKobConfig(input.bracketConfig, input.categoryMeta);
  const groups = resolveGroups(input.teamIds, input.groupsPreview, requested.groupCount);
  assertKobLayout(groups, input.teamIds, requested);
  assertScoring(requested);

  const config: KobConfig = {
    ...requested,
    groupCount: groups.length,
    groupSize: Math.max(...groups.map((g) => g.teamIds.length)),
  };
  const round = (fields: Record<string, unknown>): Record<string, unknown> =>
    ({matchType: KobMatchType.round, ...fields});
  const phases: Array<{scoring: KobScoring | undefined; games: Array<Record<string, unknown>>}> = [
    {scoring: config.firstScoring, games: firstStageFields(groups, input.names).map(round)},
    ...kobStageLayouts(config, groups.map((g) => g.id)).map((layout, i) => ({
      scoring: kobLaterStages(config)[i]!.scoring,
      games: kobStageSlotFields(layout).map(round),
    })),
    {scoring: config.finalScoring, games: [{matchType: KobMatchType.final, ...kobFinalSlotFields(config)}]},
  ];
  const docs = phases
    .flatMap(({scoring, games}) => {
      const scoringProfile = kobPhaseProfile(input.scoringProfile, scoring);
      const bestOf = scoringProfile === input.scoringProfile ? input.bestOf : scoringProfile.bestOf;
      return games.map((fields) => ({bestOf, scoringProfile, ...fields}));
    })
    .map((fields, i) => ({
      tournamentId: input.tournamentId,
      categoryId: input.categoryId,
      status: MatchStatus.scheduled,
      resultA: "",
      resultB: "",
      // Fora de `poolId`/`isGroupMatch`: a tabela de grupos comum é por equipe.
      isGroupMatch: false,
      poolId: "",
      matchNumber: i + 1,
      ...fields,
    }));
  return {config, groups, docs};
}
