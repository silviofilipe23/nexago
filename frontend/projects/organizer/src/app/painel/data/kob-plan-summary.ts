import { DOUBLES_ROTATION_SIZES, doublesRotation, gamesPerAthlete } from '@nexago/king-of-beach';
import { kobWords, type KobWordGender } from './kob-words';
import type { KobDraftConfig } from './tournament-create.model';

/** Rei/Rainha da Praia: quanto a configuração da categoria custa em jogos e quem passa de fase.
 *  É a conta pelas vagas; os grupos de verdade saem dos confirmados, na tela de gerar grupos. */
export interface KobPlanSummary {
  spots: number;
  stage1Games: number;
  gamesPerAthlete: number;
  /** 0 sem segunda fase. */
  stage2Games: number;
  stage2GamesPerAthlete: number;
  /** Classificatória + segunda fase + final. */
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
export function kobQualifierText(config: KobDraftConfig, gender: KobWordGender): string {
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

export function kobPlanSummary(config: KobDraftConfig, gender: KobWordGender): KobPlanSummary {
  const stage1 = rotationOf(config.groupSize);
  const stage2 = rotationOf(config.qualifiers);
  const stage1Games = config.groupCount * stage1.games;
  return {
    spots: kobSpots(config),
    stage1Games,
    gamesPerAthlete: stage1.perAthlete,
    stage2Games: stage2.games,
    stage2GamesPerAthlete: stage2.perAthlete,
    totalGames: stage1Games + stage2.games + FINAL_GAMES,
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
    ...(config.qualifiers > 0 ? [`segunda fase com ${config.qualifiers}, mais ${plan.stage2Games} jogos`] : []),
    'final',
  ].join(' · ');
}
