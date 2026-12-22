/**
 * Rei/Rainha da Praia: monta as partidas da categoria (classificatória, vagas
 * da segunda fase e final). Inscrição individual; as duplas mudam a cada jogo.
 * Spec: docs/superpowers/specs/2026-12-21-rei-rainha-da-praia-design.md.
 *
 * Funções puras: os timestamps são da callable que grava.
 */

import {doublesRotation} from "./doubles-rotation";
import type {DoublesGame} from "./doubles-rotation";
import {kocSnakeDistribute} from "./koc-bracket-builders";
import {KobMatchType, MatchStatus} from "./match-status";
import type {ScoringProfile} from "./sports/scoring";

export const KOB_BRACKET_FORMAT = "king_of_beach";
export const KOB_MIN_GROUP = 4;
export const KOB_MAX_GROUP = 8;

const DEFAULT_POINTS_PER_WIN = 3;
const DEFAULT_GROUP_COUNT = 1;
/** Os grupos são "A".."Z". */
const MAX_GROUP_COUNT = 26;
const SECOND_STAGE_GROUP_ID = "2";
const FINAL_GROUP_ID = "F";
const FALLBACK_ATHLETE_NAME = "Atleta";
/** Rótulo do parceiro que cada finalista ainda vai escolher. */
export const KOB_PARTNER_LABEL = "parceiro";

export interface KobConfig {
  groupCount: number;
  groupSize: number;
  /** Quantos vão à segunda fase; 0 = os dois primeiros do grupo único vão direto à final. */
  qualifiers: number;
  pointsPerWin: number;
}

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

export class KobBracketError extends Error {
  /** `details` vira campo do `HttpsError`, ao lado do `reason`. */
  constructor(
    message: string,
    readonly reason: string,
    readonly details: Record<string, unknown> = {},
  ) {
    super(message);
    this.name = "KobBracketError";
  }
}

const isGroupSize = (n: number): boolean =>
  Number.isInteger(n) && n >= KOB_MIN_GROUP && n <= KOB_MAX_GROUP;

function layoutError(message: string, details: Record<string, unknown> = {}): KobBracketError {
  return new KobBracketError(message, "kob_invalid_layout", details);
}

/**
 * O pedido vence a categoria, campo a campo. Número inválido NÃO cai no padrão:
 * vira `NaN` e é recusado na validação, para não gerar uma chave que ninguém pediu.
 * A exceção é `pointsPerWin`: fração desfaria empates no arredondamento, então
 * só vale inteiro a partir de 1, e o resto cai no padrão.
 */
export function resolveKobConfig(
  bracketConfig: Record<string, unknown> | undefined,
  categoryMeta: Record<string, unknown> | undefined,
): KobConfig {
  const planned = (categoryMeta?.kobConfig ?? {}) as Record<string, unknown>;
  const pick = (key: keyof KobConfig, fallback: number): number =>
    Number(bracketConfig?.[key] ?? planned[key] ?? fallback);
  const pointsPerWin = pick("pointsPerWin", DEFAULT_POINTS_PER_WIN);
  return {
    groupCount: pick("groupCount", DEFAULT_GROUP_COUNT),
    groupSize: pick("groupSize", KOB_MIN_GROUP),
    qualifiers: pick("qualifiers", KOB_MIN_GROUP),
    pointsPerWin: Number.isInteger(pointsPerWin) && pointsPerWin >= 1 ? pointsPerWin : DEFAULT_POINTS_PER_WIN,
  };
}

/** Divisão mais parelha, maiores primeiro (13 em 3 → 5, 4, 4). */
export function kobGroupSizes(athleteCount: number, groupCount: number): number[] {
  if (!Number.isInteger(groupCount) || groupCount < 1) {
    throw layoutError("A quantidade de grupos precisa ser um número inteiro a partir de 1.");
  }
  const base = Math.floor(athleteCount / groupCount);
  const larger = athleteCount % groupCount;
  const largest = larger > 0 ? base + 1 : base;
  if (!isGroupSize(base) || !isGroupSize(largest)) {
    throw layoutError(
      `${athleteCount} atletas em ${groupCount} grupo(s) não fecha: cada grupo precisa ` +
        `ter de ${KOB_MIN_GROUP} a ${KOB_MAX_GROUP} atletas.`,
      {athleteCount, groupCount},
    );
  }
  return Array.from({length: groupCount}, (_, i) => (i < larger ? largest : base));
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
  if (groups.length < 1 || groups.length > MAX_GROUP_COUNT) {
    throw layoutError(`A categoria precisa ter de 1 a ${MAX_GROUP_COUNT} grupos (há ${groups.length}).`);
  }
  const ids = new Set(groups.map((g) => g.id));
  if (ids.size !== groups.length || ids.has("")) {
    throw layoutError("Há grupo sem identificação ou repetido. Monte os grupos novamente.");
  }
}

function assertRosters(groups: readonly KobGroup[], teamIds: readonly string[]): void {
  const wrongSize = groups.find((g) => !isGroupSize(g.teamIds.length));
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

function assertQualifiers(qualifiers: number, groupCount: number, athleteCount: number): void {
  const invalid = (message: string): KobBracketError =>
    new KobBracketError(message, "kob_invalid_qualifiers", {qualifiers, athleteCount});
  if (qualifiers === 0) {
    if (groupCount === 1) return;
    throw invalid("Só dá para pular a segunda fase quando há um grupo só.");
  }
  if (!isGroupSize(qualifiers)) {
    throw invalid(
      `A segunda fase precisa ter de ${KOB_MIN_GROUP} a ${KOB_MAX_GROUP} classificados.`,
    );
  }
  if (qualifiers >= athleteCount) {
    throw invalid(
      `Com ${athleteCount} atletas, classificar ${qualifiers} não elimina ninguém. ` +
        "Reduza os classificados.",
    );
  }
}

/** Grupos de 4 a 8 que fecham exatamente com os pagos, e um corte que corta. */
export function assertKobLayout(
  groups: readonly KobGroup[],
  teamIds: readonly string[],
  qualifiers: number,
): void {
  assertGroupShape(groups);
  assertGroupIds(groups);
  assertRosters(groups, teamIds);
  assertQualifiers(qualifiers, groups.length, teamIds.length);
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
  stage: 1 | 2;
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

/** Fase 1 por rodada, intercalando os grupos (A1, B1, A2, B2…). */
function firstStageFields(
  groups: readonly KobGroup[],
  names: ReadonlyMap<string, string>,
): Array<Record<string, unknown>> {
  const byGroup = groups.map((g) =>
    kobRoundFields({stage: 1, groupId: g.id, athleteIds: g.teamIds, names}));
  const lastRound = Math.max(...byGroup.flat().map((game) => Number(game.round)));
  return Array.from({length: lastRound}, (_, i) => i + 1).flatMap((round) =>
    byGroup.flatMap((games) => games.filter((game) => game.round === round)));
}

function secondStageFields(qualifiers: number): Array<Record<string, unknown>> {
  if (qualifiers === 0) return [];
  const labels = Array.from({length: qualifiers}, (_, i) => `${i + 1}º classificado`);
  return doublesRotation(qualifiers).map((game) => ({
    round: game.round,
    kobStage: 2,
    kobGroupId: SECOND_STAGE_GROUP_ID,
    ...plannedFields({A: pickSide(game.sideA, labels), B: pickSide(game.sideB, labels)}),
  }));
}

/** A final ainda sem finalistas: serve à geração e a quem desfaz uma final já montada. */
export function kobFinalSlotFields(qualifiers: number): Record<string, unknown> {
  const origin = qualifiers === 0 ? "do grupo" : "da 2ª fase";
  return {
    round: 1,
    kobStage: null,
    kobGroupId: FINAL_GROUP_ID,
    ...plannedFields({
      A: [`1º ${origin}`, KOB_PARTNER_LABEL],
      B: [`2º ${origin}`, KOB_PARTNER_LABEL],
    }),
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
  assertKobLayout(groups, input.teamIds, requested.qualifiers);

  const config: KobConfig = {
    ...requested,
    groupCount: groups.length,
    groupSize: Math.max(...groups.map((g) => g.teamIds.length)),
  };
  const games = [
    ...firstStageFields(groups, input.names),
    ...secondStageFields(config.qualifiers),
  ].map((fields) => ({matchType: KobMatchType.round, ...fields}));

  const docs = [...games, {matchType: KobMatchType.final, ...kobFinalSlotFields(config.qualifiers)}]
    .map((fields, i) => ({
      tournamentId: input.tournamentId,
      categoryId: input.categoryId,
      status: MatchStatus.scheduled,
      bestOf: input.bestOf,
      scoringProfile: input.scoringProfile,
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
