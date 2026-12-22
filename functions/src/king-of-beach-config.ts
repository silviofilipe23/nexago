/**
 * Rei/Rainha da Praia: o plano da categoria. Quantos grupos, quantos passam de
 * cada fase e com que placar cada uma se joga, tudo escolhido pelo organizador.
 * Módulo puro. Regra: docs/business-rules/king-of-beach.md.
 */

import {DOUBLES_ROTATION_SIZES} from "./doubles-rotation";
import type {ScoringProfile} from "./sports/scoring";

export const KOB_MIN_GROUP = 4;
export const KOB_MAX_GROUP = 8;
/** Os grupos são "A".."Z". */
export const KOB_MAX_GROUP_COUNT = 26;
/** Fases de grupos depois da classificatória. */
export const KOB_MAX_LATER_STAGES = 4;
export const KOB_FINALIST_COUNT = 2;
const KOB_MIN_SET_TARGET = 5;
const KOB_MAX_SET_TARGET = 50;

const DEFAULT_POINTS_PER_WIN = 3;
const DEFAULT_GROUP_COUNT = 1;

/** Placar próprio de uma fase; ausente = o placar da categoria. */
export interface KobScoring {
  bestOf: number;
  setTarget: number;
  /** Alvo do set de desempate; só conta em melhor de 3. */
  decidingSetTarget: number;
}

/** Uma fase de grupos depois da classificatória. */
export interface KobStagePlan {
  groupCount: number;
  /** Quantos passam desta fase; na última são os 2 finalistas. */
  qualifiers: number;
  scoring?: KobScoring;
}

export interface KobConfig {
  groupCount: number;
  groupSize: number;
  /** Quantos passam da classificatória; 0 = os dois primeiros do grupo único vão direto à final. */
  qualifiers: number;
  pointsPerWin: number;
  /** Fases entre a classificatória e a final; ausente = uma só, de um grupo. */
  stages?: KobStagePlan[];
  firstScoring?: KobScoring;
  finalScoring?: KobScoring;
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

type Data = Record<string, unknown>;

export const isKobGroupSize = (n: number): boolean => DOUBLES_ROTATION_SIZES.includes(n);

export function kobLayoutError(message: string, details: Data = {}): KobBracketError {
  return new KobBracketError(message, "kob_invalid_layout", details);
}

/** Objeto presente vira placar, mesmo inválido (`NaN`): quem recusa é a validação. */
function scoringFrom(raw: unknown): KobScoring | undefined {
  if (raw === undefined || raw === null) return undefined;
  const {bestOf, setTarget, decidingSetTarget} = raw as Data;
  return {
    bestOf: Number(bestOf),
    setTarget: Number(setTarget),
    decidingSetTarget: Number(decidingSetTarget ?? setTarget),
  };
}

function stageFrom(raw: unknown): KobStagePlan {
  const {groupCount, qualifiers, scoring: rawScoring} = (raw ?? {}) as Data;
  const scoring = scoringFrom(rawScoring);
  return {
    groupCount: Number(groupCount ?? NaN),
    qualifiers: Number(qualifiers ?? NaN),
    ...(scoring ? {scoring} : {}),
  };
}

/**
 * O pedido vence a categoria, campo a campo. Número inválido NÃO cai no padrão:
 * vira `NaN` e é recusado na validação, para não gerar uma chave que ninguém pediu.
 * A exceção é `pointsPerWin`: fração desfaria empates no arredondamento, então
 * só vale inteiro a partir de 1, e o resto cai no padrão.
 */
export function resolveKobConfig(
  bracketConfig: Data | undefined,
  categoryMeta: Data | undefined,
): KobConfig {
  const planned = (categoryMeta?.kobConfig ?? {}) as Data;
  const raw = (key: keyof KobConfig): unknown => bracketConfig?.[key] ?? planned[key];
  const pick = (key: keyof KobConfig, fallback: number): number => Number(raw(key) ?? fallback);
  const pointsPerWin = pick("pointsPerWin", DEFAULT_POINTS_PER_WIN);
  const stages = raw("stages");
  const firstScoring = scoringFrom(raw("firstScoring"));
  const finalScoring = scoringFrom(raw("finalScoring"));
  return {
    groupCount: pick("groupCount", DEFAULT_GROUP_COUNT),
    groupSize: pick("groupSize", KOB_MIN_GROUP),
    qualifiers: pick("qualifiers", KOB_MIN_GROUP),
    pointsPerWin: Number.isInteger(pointsPerWin) && pointsPerWin >= 1 ? pointsPerWin : DEFAULT_POINTS_PER_WIN,
    ...(Array.isArray(stages) && stages.length > 0 ? {stages: stages.map(stageFrom)} : {}),
    ...(firstScoring ? {firstScoring} : {}),
    ...(finalScoring ? {finalScoring} : {}),
  };
}

/** As fases entre a classificatória e a final, na ordem de disputa. */
export function kobLaterStages(config: Pick<KobConfig, "qualifiers" | "stages">): KobStagePlan[] {
  if (config.qualifiers === 0) return [];
  return config.stages && config.stages.length > 0
    ? config.stages
    : [{groupCount: 1, qualifiers: KOB_FINALIST_COUNT}];
}

/** A última fase de grupos, de onde saem os finalistas: 1 = classificatória. */
export function kobDecisiveStage(config: Pick<KobConfig, "qualifiers" | "stages">): number {
  return 1 + kobLaterStages(config).length;
}

/** Quantos passam da fase `stage` (1 = classificatória). */
export function kobStageQualifiers(config: KobConfig, stage: number): number {
  if (stage === kobDecisiveStage(config)) return KOB_FINALIST_COUNT;
  return stage === 1 ? config.qualifiers : kobLaterStages(config)[stage - 2]!.qualifiers;
}

const STAGE_NAMES = ["classificatória", "segunda fase", "terceira fase", "quarta fase", "quinta fase"];

/** Nome da fase no meio de uma frase: 1 = "classificatória". */
export function kobStageName(stage: number): string {
  return STAGE_NAMES[stage - 1] ?? `${stage}ª fase`;
}

/** Divisão mais parelha, maiores primeiro (13 em 3 → 5, 4, 4). */
export function kobGroupSizes(athleteCount: number, groupCount: number): number[] {
  if (!Number.isInteger(groupCount) || groupCount < 1) {
    throw kobLayoutError("A quantidade de grupos precisa ser um número inteiro a partir de 1.");
  }
  const base = Math.floor(athleteCount / groupCount);
  const larger = athleteCount % groupCount;
  const largest = larger > 0 ? base + 1 : base;
  if (!isKobGroupSize(base) || !isKobGroupSize(largest)) {
    throw kobLayoutError(
      `${athleteCount} atletas em ${groupCount} grupo(s) não fecha: cada grupo precisa ` +
        `ter de ${KOB_MIN_GROUP} a ${KOB_MAX_GROUP} atletas.`,
      {athleteCount, groupCount},
    );
  }
  return Array.from({length: groupCount}, (_, i) => (i < larger ? largest : base));
}

/**
 * O que impede as fases depois da classificatória, ou `null`. Cada fase tem de
 * caber em grupos de 4 a 8 e eliminar alguém; a última deixa os 2 finalistas.
 */
export function kobStagesIssue(config: Pick<KobConfig, "qualifiers" | "stages">): string | null {
  const stages = kobLaterStages(config);
  if (stages.length > KOB_MAX_LATER_STAGES) {
    return `A categoria aceita até ${KOB_MAX_LATER_STAGES} fases entre a classificatória e a final.`;
  }
  const issues = stages.map(({groupCount, qualifiers}, i): string | null => {
    const name = kobStageName(i + 2);
    const entrants = i === 0 ? config.qualifiers : stages[i - 1]!.qualifiers;
    const isGroupCount = Number.isInteger(groupCount) && groupCount >= 1 && groupCount <= KOB_MAX_GROUP_COUNT;
    const fits = isGroupCount && Number.isInteger(entrants) &&
      isKobGroupSize(Math.floor(entrants / groupCount)) && isKobGroupSize(Math.ceil(entrants / groupCount));
    if (!fits) {
      return groupCount === 1
        ? `A ${name} precisa ter de ${KOB_MIN_GROUP} a ${KOB_MAX_GROUP} classificados.`
        : `Os classificados para a ${name} não cabem nos grupos dela: cada grupo precisa ` +
          `ter de ${KOB_MIN_GROUP} a ${KOB_MAX_GROUP} atletas.`;
    }
    if (i === stages.length - 1) {
      return qualifiers === KOB_FINALIST_COUNT
        ? null
        : `A ${name} é a última antes da final e precisa classificar ${KOB_FINALIST_COUNT} atletas.`;
    }
    return Number.isInteger(qualifiers) && qualifiers < entrants
      ? null
      : `A ${name} precisa classificar menos atletas do que recebe.`;
  });
  return issues.find((issue) => issue !== null) ?? null;
}

function isValidScoring({bestOf, setTarget, decidingSetTarget}: KobScoring): boolean {
  const isTarget = (n: number): boolean =>
    Number.isInteger(n) && n >= KOB_MIN_SET_TARGET && n <= KOB_MAX_SET_TARGET;
  return (bestOf === 1 || bestOf === 3) && isTarget(setTarget) && isTarget(decidingSetTarget) &&
    decidingSetTarget <= setTarget;
}

/** Placar de fase fora do que a mesa aceita, ou `null`. */
export function kobScoringIssue(config: KobConfig): string | null {
  const all = [config.firstScoring, ...kobLaterStages(config).map((stage) => stage.scoring), config.finalScoring];
  return all.every((scoring) => !scoring || isValidScoring(scoring))
    ? null
    : `O placar de cada fase precisa ser em 1 set ou melhor de 3, com sets de ${KOB_MIN_SET_TARGET} a ` +
      `${KOB_MAX_SET_TARGET} pontos e desempate até o mesmo alvo.`;
}

/** O perfil que as partidas da fase levam. Esporte de games não tem alvo de pontos: fica o da categoria. */
export function kobPhaseProfile(base: ScoringProfile, scoring: KobScoring | undefined): ScoringProfile {
  if (!scoring || base.kind !== "sets_points") return base;
  const {bestOf, setTarget, decidingSetTarget} = scoring;
  const isCapReachable = base.pointCap === null || base.pointCap >= setTarget;
  return {...base, bestOf, setTarget, decidingSetTarget, pointCap: isCapReachable ? base.pointCap : null};
}

/** Campo de `categoryOps[cat]` com o retrato da fase: quem entrou nela e em que grupo. */
export const kobStageField = (stage: number): string => `kobStage${stage}`;

/** Os campos de retrato de `fromStage` em diante, exista a fase ou não. */
export function kobStageFieldsFrom(fromStage: number): string[] {
  return Array.from({length: KOB_MAX_LATER_STAGES + 1}, (_, i) => i + 1)
    .filter((stage) => stage >= Math.max(2, fromStage))
    .map(kobStageField);
}
