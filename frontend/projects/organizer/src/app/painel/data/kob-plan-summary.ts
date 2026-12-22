import { DOUBLES_ROTATION_SIZES, doublesRotation, gamesPerAthlete, kobDecisiveStage, kobStageName, kobStageQualifiers, kobStageTitle, type KobScoring } from '@nexago/king-of-beach';
import { kobStageDrafts, kobStageGroupSizes } from './kob-stage-plan';
import { kobWords, type KobWordGender } from './kob-words';
import type { KobDraftConfig } from './tournament-create.model';

/** Rei/Rainha da Praia: quanto a configuração da categoria custa em jogos e quem passa de fase.
 *  É a conta pelas vagas; os grupos de verdade saem dos confirmados, na tela de gerar grupos. */
export interface KobStageSummary {
  /** 2 em diante. */
  stage: number;
  title: string;
  entrants: number;
  groupCount: number;
  games: number;
  /** "4" ou, com grupos de tamanhos diferentes, "3 ou 4". */
  gamesPerAthlete: string;
  qualifierText: string;
  /** Vazio quando segue o da categoria. */
  scoringText: string;
}

export interface KobPlanSummary {
  spots: number;
  stage1Games: number;
  gamesPerAthlete: number;
  /** As fases entre a classificatória e a final; vazio quando o grupo único vai direto. */
  laterStages: KobStageSummary[];
  /** Todas as fases, com a final. */
  totalGames: number;
  qualifierText: string;
  /** Grupo em que ninguém chega a fazer dupla com todos. */
  partialRotation: boolean;
}

const FINAL_GAMES = 1;
/** Só esses tamanhos não dividem os pares em jogos de duas duplas (ver `rotation.ts`). */
const PARTIAL_ROTATION_SIZES: readonly number[] = [6, 7];

const MALE_NUMBERS = ['zero', 'um', 'dois', 'três', 'quatro', 'cinco', 'seis', 'sete', 'oito'];
const FEMALE_NUMBERS = ['zero', 'uma', 'duas', 'três', 'quatro', 'cinco', 'seis', 'sete', 'oito'];

/** Config vinda do banco pode ter tamanho sem rodízio: conta zero em vez de derrubar a tela. */
function rotationOf(size: number): { games: number; perAthlete: number } {
  if (!DOUBLES_ROTATION_SIZES.includes(size)) return { games: 0, perAthlete: 0 };
  return { games: doublesRotation(size).length, perAthlete: gamesPerAthlete(size) };
}

/** Vagas da categoria: sempre a conta dos grupos, nunca um campo à parte. */
export function kobSpots(config: Pick<KobDraftConfig, 'groupCount' | 'groupSize'>): number {
  return config.groupCount * config.groupSize;
}

/** "Passam os três 1ºs e o melhor 2º", no gênero da categoria. */
export function kobQualifierText(config: Pick<KobDraftConfig, 'groupCount' | 'qualifiers'>, gender: KobWordGender): string {
  const { groupCount, qualifiers } = config;
  const female = gender === 'female';
  const the = female ? 'a' : 'o';
  const { ordinal } = kobWords(gender);
  const word = (n: number): string => (female ? FEMALE_NUMBERS : MALE_NUMBERS)[n] ?? String(n);

  if (qualifiers === 0) return `Sem segunda fase: ${the}s ${word(2)} primeir${the}s vão direto à final`;
  if (groupCount === 1) return `Passam ${the}s ${qualifiers} primeir${the}s do grupo`;

  const full = Math.floor(qualifiers / groupCount);
  const rest = qualifiers % groupCount;
  if (rest === 0) {
    if (full === 1) return `Passa ${the} ${ordinal(1)} de cada grupo`;
    if (full === 2) return `Passam ${the} ${ordinal(1)} e ${the} ${ordinal(2)} de cada grupo`;
    return `Passam d${the} ${ordinal(1)} ${female ? 'à' : 'ao'} ${ordinal(full)} de cada grupo`;
  }
  if (full === 0) return `Passam ${the}s ${word(rest)} melhores ${ordinal(1)}s`;

  const direct = Array.from({ length: full }, (_, i) => `${the}s ${word(groupCount)} ${ordinal(i + 1)}s`);
  const extra = rest === 1 ? `${the} melhor ${ordinal(full + 1)}` : `${the}s ${word(rest)} melhores ${ordinal(full + 1)}s`;
  return `Passam ${direct.join(', ')} e ${extra}`;
}

/** "set único até 15"; vazio quando a fase segue o placar da categoria. */
export function kobScoringText(scoring: KobScoring | undefined): string {
  if (!scoring) return '';
  const { bestOf, setTarget, decidingSetTarget } = scoring;
  return bestOf === 1 ? `set único até ${setTarget}` : `melhor de ${bestOf}, sets até ${setTarget} e decisivo até ${decidingSetTarget}`;
}

/** Alguma fase com placar próprio? */
export function hasKobOwnScoring(config: KobDraftConfig): boolean {
  return Boolean(config.firstScoring ?? config.finalScoring) || kobStageDrafts(config).some(({ scoring }) => scoring);
}

function stageSummary(config: KobDraftConfig, stage: number, gender: KobWordGender): KobStageSummary {
  const { entrants, groupCount, scoring } = kobStageDrafts(config)[stage - 2]!;
  const rotations = kobStageGroupSizes({ entrants, groupCount }).map(rotationOf);
  const perAthlete = [...new Set(rotations.map((rotation) => rotation.perAthlete))].sort((a, b) => a - b);
  const isDecisive = stage === kobDecisiveStage(config);
  const { ordinal } = kobWords(gender);
  const the = gender === 'female' ? 'a' : 'o';
  const cut = kobQualifierText({ groupCount, qualifiers: kobStageQualifiers(config, stage) }, gender);
  return {
    stage,
    title: kobStageTitle(stage),
    entrants,
    groupCount,
    games: rotations.reduce((total, rotation) => total + rotation.games, 0),
    gamesPerAthlete: perAthlete.join(' ou '),
    qualifierText: isDecisive && groupCount === 1 ? `Passam ${the} ${ordinal(1)} e ${the} ${ordinal(2)}` : cut,
    scoringText: kobScoringText(scoring),
  };
}

export function kobPlanSummary(config: KobDraftConfig, gender: KobWordGender): KobPlanSummary {
  const stage1 = rotationOf(config.groupSize);
  const stage1Games = config.groupCount * stage1.games;
  const laterStages = kobStageDrafts(config).map((_, index) => stageSummary(config, index + 2, gender));
  return {
    spots: kobSpots(config),
    stage1Games,
    gamesPerAthlete: stage1.perAthlete,
    laterStages,
    totalGames: laterStages.reduce((total, { games }) => total + games, stage1Games + FINAL_GAMES),
    qualifierText: kobQualifierText(config, gender),
    partialRotation: PARTIAL_ROTATION_SIZES.includes(config.groupSize),
  };
}

/** Plano inteiro em uma linha, para a coluna lateral e os resumos. */
export function kobPlanLine(config: KobDraftConfig, gender: KobWordGender): string {
  const plan = kobPlanSummary(config, gender);
  const qualifiers = plan.qualifierText.charAt(0).toLowerCase() + plan.qualifierText.slice(1);
  return [
    `${plan.spots} vagas`,
    `${plan.stage1Games} jogos na classificatória, ${plan.gamesPerAthlete} por atleta`,
    qualifiers,
    ...plan.laterStages.map(({ stage, entrants, groupCount, games }) => {
      const groups = groupCount > 1 ? ` em ${groupCount} grupos` : '';
      return `${kobStageName(stage)} com ${entrants}${groups}, mais ${games} jogos`;
    }),
    'final',
  ].join(' · ');
}
