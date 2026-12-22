/**
 * Rei/Rainha da Praia: o plano da categoria. Quantos grupos, quantos passam de cada fase e com
 * que placar cada uma se joga, tudo escolhido pelo organizador. Repete a leitura de
 * `functions/src/king-of-beach-config.ts`, que é quem recusa um plano inválido: mudou lá, muda
 * aqui. `kob-cases.json` roda contra os dois lados. Módulo puro.
 */

import { DOUBLES_ROTATION_SIZES } from './rotation';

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
  /** Quantos passam da classificatória; 0 = os 2 primeiros do grupo único vão direto à final. */
  qualifiers: number;
  pointsPerWin: number;
  /** Fases entre a classificatória e a final; ausente = uma só, de um grupo. */
  stages?: KobStagePlan[];
  firstScoring?: KobScoring;
  finalScoring?: KobScoring;
}

type KobStageChain = Pick<KobConfig, 'qualifiers' | 'stages'>;

export const KOB_FINALIST_COUNT = 2;
/** Fases de grupos depois da classificatória. */
export const KOB_MAX_LATER_STAGES = 4;

const STAGE_TITLES = ['Classificatória', 'Segunda fase', 'Terceira fase', 'Quarta fase', 'Quinta fase'];

/** Nome da fase: 1 = "Classificatória". */
export function kobStageTitle(stage: number): string {
  return STAGE_TITLES[stage - 1] ?? `${stage}ª fase`;
}

/** O mesmo nome no meio de uma frase: "classificatória". */
export function kobStageName(stage: number): string {
  return kobStageTitle(stage).toLowerCase();
}

/** As fases entre a classificatória e a final, na ordem de disputa. */
export function kobLaterStages(config: KobStageChain): readonly KobStagePlan[] {
  if (config.qualifiers === 0) return [];
  return config.stages && config.stages.length > 0 ? config.stages : [{ groupCount: 1, qualifiers: KOB_FINALIST_COUNT }];
}

/** A última fase de grupos, de onde saem os finalistas: 1 = classificatória. */
export function kobDecisiveStage(config: KobStageChain): number {
  return 1 + kobLaterStages(config).length;
}

/** Quantos passam da fase `stage` (1 = classificatória). */
export function kobStageQualifiers(config: KobStageChain, stage: number): number {
  if (stage >= kobDecisiveStage(config)) return KOB_FINALIST_COUNT;
  return stage === 1 ? config.qualifiers : kobLaterStages(config)[stage - 2]!.qualifiers;
}

/** O que impede as fases depois da classificatória, com a fase do problema; `null` = tudo certo.
 *  Cada fase tem de caber em grupos de 4 a 8 e eliminar alguém; a última deixa os 2 finalistas. */
export function kobStagesIssue(config: KobStageChain): { stage: number; message: string } | null {
  const stages = kobLaterStages(config);
  if (stages.length > KOB_MAX_LATER_STAGES) {
    return { stage: stages.length + 1, message: `São até ${KOB_MAX_LATER_STAGES} fases entre a classificatória e a final.` };
  }
  const fits = (size: number): boolean => DOUBLES_ROTATION_SIZES.includes(size);
  for (const [index, { groupCount, qualifiers }] of stages.entries()) {
    const stage = index + 2;
    const name = kobStageName(stage);
    const entrants = kobStageQualifiers(config, stage - 1);
    const isGroupCount = Number.isInteger(groupCount) && groupCount >= 1;
    if (!isGroupCount || !Number.isInteger(entrants) || !fits(Math.floor(entrants / groupCount)) || !fits(Math.ceil(entrants / groupCount))) {
      const message = groupCount === 1
        ? `A ${name} precisa ter de 4 a 8 classificados.`
        : `Na ${name}, cada grupo precisa ter de 4 a 8 atletas.`;
      return { stage, message };
    }
    const isLast = index === stages.length - 1;
    if (isLast && qualifiers !== KOB_FINALIST_COUNT) return { stage, message: `Da ${name} saem as 2 vagas da final.` };
    if (!isLast && !(Number.isInteger(qualifiers) && qualifiers < entrants)) {
      return { stage, message: `A ${name} precisa classificar menos atletas do que recebe.` };
    }
  }
  return null;
}

function recordOf(raw: unknown): Record<string, unknown> | null {
  return raw && typeof raw === 'object' && !Array.isArray(raw) ? (raw as Record<string, unknown>) : null;
}

const isNumber = (raw: unknown): raw is number => typeof raw === 'number' && Number.isFinite(raw);

function scoringFromRaw(raw: unknown): KobScoring | null {
  const data = recordOf(raw);
  const { bestOf, setTarget, decidingSetTarget } = data ?? {};
  if (!isNumber(bestOf) || !isNumber(setTarget)) return null;
  return { bestOf, setTarget, decidingSetTarget: isNumber(decidingSetTarget) ? decidingSetTarget : setTarget };
}

function stageFromRaw(raw: unknown): KobStagePlan[] {
  const data = recordOf(raw);
  const { groupCount, qualifiers } = data ?? {};
  if (!isNumber(groupCount) || !isNumber(qualifiers)) return [];
  const scoring = scoringFromRaw(data?.['scoring']);
  return [{ groupCount, qualifiers, ...(scoring ? { scoring } : {}) }];
}

/** Os campos opcionais do plano gravado; o que falta não aparece no resultado. */
export function kobPlanFromRaw(data: Record<string, unknown>): Pick<KobConfig, 'stages' | 'firstScoring' | 'finalScoring'> {
  const stages = Array.isArray(data['stages']) ? data['stages'].flatMap(stageFromRaw) : [];
  const firstScoring = scoringFromRaw(data['firstScoring']);
  const finalScoring = scoringFromRaw(data['finalScoring']);
  return {
    ...(stages.length > 0 ? { stages } : {}),
    ...(firstScoring ? { firstScoring } : {}),
    ...(finalScoring ? { finalScoring } : {}),
  };
}
