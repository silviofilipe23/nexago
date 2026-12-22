import {
  KOB_FINALIST_COUNT,
  KOB_MAX_LATER_STAGES,
  kobLaterStages,
  kobStageQualifiers,
  type KobConfig,
  type KobScoring,
  type KobStagePlan,
} from '@nexago/king-of-beach';
import { KOB_MAX_GROUP_SIZE, KOB_MIN_GROUP_SIZE } from './tournament-create.model';

/** Rei/Rainha da Praia: montar as fases entre a classificatória e a final. O organizador pensa em
 *  "quantos entram nesta fase e em quantos grupos"; o plano gravado diz quantos SAEM de cada uma.
 *  Aqui mora a conversão e o ajuste que mantém tudo jogável. Só funções puras. */

export type KobStageChain = Pick<KobConfig, 'qualifiers' | 'stages'>;

/** Uma fase como a tela a edita. */
export interface KobStageDraft {
  entrants: number;
  groupCount: number;
  scoring?: KobScoring;
}

export interface KobStageLimits {
  min: number;
  max: number;
}

const clamp = (value: number, { min, max }: KobStageLimits): number => Math.min(Math.max(value, min), max);

export function kobStageDrafts(chain: KobStageChain): KobStageDraft[] {
  return kobLaterStages(chain).map(({ groupCount, scoring }, index) => ({
    entrants: kobStageQualifiers(chain, index + 1),
    groupCount,
    ...(scoring ? { scoring } : {}),
  }));
}

/** O plano de uma fase só, em grupo único e no placar da categoria sai sem `stages`: é a forma
 *  que as categorias antigas gravaram, e quem ainda não conhece fases variáveis segue lendo. */
export function kobChainOf(drafts: readonly KobStageDraft[]): KobStageChain {
  const qualifiers = drafts[0]?.entrants ?? 0;
  const isClassic = drafts.length <= 1 && (drafts[0]?.groupCount ?? 1) === 1 && !drafts[0]?.scoring;
  if (isClassic) return { qualifiers };
  const stages = drafts.map(({ groupCount, scoring }, index): KobStagePlan => ({
    groupCount,
    qualifiers: drafts[index + 1]?.entrants ?? KOB_FINALIST_COUNT,
    ...(scoring ? { scoring } : {}),
  }));
  return { qualifiers, stages };
}

/** Com quantos grupos de 4 a 8 dá para dividir esta quantidade. */
export function kobGroupCountLimits(entrants: number): KobStageLimits {
  return { min: Math.max(1, Math.ceil(entrants / KOB_MAX_GROUP_SIZE)), max: Math.max(1, Math.floor(entrants / KOB_MIN_GROUP_SIZE)) };
}

/** Quantos podem entrar na fase `index`: menos que na anterior, e com folga para as seguintes
 *  também eliminarem alguém. */
export function kobEntrantLimits(drafts: readonly KobStageDraft[], index: number, athletes: number): KobStageLimits {
  const following = drafts.length - 1 - index;
  return { min: KOB_MIN_GROUP_SIZE + following, max: (drafts[index - 1]?.entrants ?? athletes) - 1 };
}

/** Quantas fases cabem entre a classificatória e a final com esta quantidade de atletas. */
function stageCapacity(athletes: number): number {
  return Math.min(KOB_MAX_LATER_STAGES, Math.max(0, athletes - KOB_MIN_GROUP_SIZE));
}

export function canAddKobStage(chain: KobStageChain, athletes: number): boolean {
  return kobStageDrafts(chain).length < stageCapacity(athletes);
}

/** Só um grupo na classificatória pode mandar gente direto para a final. */
export function canRemoveKobStage(chain: KobStageChain, firstGroupCount: number): boolean {
  const count = kobStageDrafts(chain).length;
  return count > 1 || (count === 1 && firstGroupCount === 1);
}

function fitDrafts(drafts: readonly KobStageDraft[], athletes: number): KobStageDraft[] {
  const kept = drafts.slice(0, stageCapacity(athletes));
  return kept.reduce<KobStageDraft[]>((fitted, draft, index) => {
    const entrants = clamp(draft.entrants, kobEntrantLimits([...fitted, ...kept.slice(index)], index, athletes));
    return [...fitted, { ...draft, entrants, groupCount: clamp(draft.groupCount, kobGroupCountLimits(entrants)) }];
  }, []);
}

/** O plano mais próximo do escolhido que ainda fecha com estes atletas e grupos. */
export function fitKobStages(chain: KobStageChain, athletes: number, firstGroupCount: number): KobStageChain {
  const drafts = kobStageDrafts(chain);
  const wanted = drafts.length === 0 && firstGroupCount > 1 ? [{ entrants: KOB_MIN_GROUP_SIZE, groupCount: 1 }] : drafts;
  return kobChainOf(fitDrafts(wanted, athletes));
}

export function patchKobStage(chain: KobStageChain, index: number, patch: Partial<KobStageDraft>, athletes: number): KobStageChain {
  const drafts = kobStageDrafts(chain).map((draft, i) => (i === index ? { ...draft, ...patch } : draft));
  return kobChainOf(fitDrafts(drafts, athletes));
}

/** A fase nova entra por último, antes da final, com metade de quem está na atual. */
export function addKobStage(chain: KobStageChain, athletes: number): KobStageChain {
  const drafts = kobStageDrafts(chain);
  const half = Math.floor((drafts.at(-1)?.entrants ?? athletes) / 2);
  return kobChainOf(fitDrafts([...drafts, { entrants: half, groupCount: 1 }], athletes));
}

export function removeKobStage(chain: KobStageChain, index: number, athletes: number): KobStageChain {
  return kobChainOf(fitDrafts(kobStageDrafts(chain).filter((_, i) => i !== index), athletes));
}

/** A config com as fases trocadas; `stages` some quando o plano novo não precisa dele. */
export function withKobStages<T extends KobStageChain>(config: T, chain: KobStageChain): T {
  const { stages: _stages, ...rest } = config;
  return { ...rest, ...chain } as T;
}

/** Tamanho dos grupos de uma fase, do maior para o menor. */
export function kobStageGroupSizes({ entrants, groupCount }: Pick<KobStageDraft, 'entrants' | 'groupCount'>): number[] {
  const base = Math.floor(entrants / groupCount);
  return Array.from({ length: groupCount }, (_, i) => (i < entrants % groupCount ? base + 1 : base));
}
