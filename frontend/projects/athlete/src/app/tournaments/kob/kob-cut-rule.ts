import { kobStageName, kobWords, type KobStageView, type KobWordGender } from '@nexago/king-of-beach';

/**
 * Rei/Rainha da Praia: quem passa de uma fase, em frase, e o que a colocação do atleta já garante.
 * A regra é a do servidor: entram todos os 1ºs, depois os 2ºs, e assim por diante até fechar o corte;
 * na faixa que não cabe inteira passam as melhores campanhas. Puro.
 */

type CutStage = Pick<KobStageView<unknown>, 'stage' | 'cutSize' | 'groupCount'>;

function isPlural(count: number): boolean {
  return count > 1;
}

/** "As 2 primeiras de cada grupo e a melhor 3ª passam para a segunda fase." */
export function kobCutRuleText(gender: KobWordGender, { stage, cutSize, groupCount }: CutStage, isDecisive: boolean): string {
  const words = kobWords(gender);
  const isFemale = gender === 'female';
  const the = (count: number): string => (isFemale ? (isPlural(count) ? 'As' : 'A') : isPlural(count) ? 'Os' : 'O');
  const first = isFemale ? 'primeiras' : 'primeiros';
  const outcome = (count: number): string => {
    if (isDecisive) return isPlural(count) ? 'vão à final' : 'vai à final';
    return `${isPlural(count) ? 'passam' : 'passa'} para a ${kobStageName(stage + 1)}`;
  };
  if (groupCount <= 1) return `${the(cutSize)} ${cutSize} ${first} ${outcome(cutSize)}.`;

  const perGroup = Math.floor(cutSize / groupCount);
  const extra = cutSize - perGroup * groupCount;
  const best = `${the(extra).toLowerCase()} ${isPlural(extra) ? `${extra} melhores ${words.ordinal(perGroup + 1)}s` : `melhor ${words.ordinal(perGroup + 1)}`}`;
  if (perGroup === 0) {
    const placed = `${isFemale ? 'colocada' : 'colocado'}${isPlural(extra) ? 's' : ''}`;
    return `${best.charAt(0).toUpperCase()}${best.slice(1)} ${placed} entre os grupos ${outcome(extra)}.`;
  }
  const direct = perGroup === 1 ? `${the(1)} ${words.ordinal(1)} de cada grupo` : `${the(perGroup)} ${perGroup} ${first} de cada grupo`;
  return extra > 0 ? `${direct} e ${best} ${outcome(2)}.` : `${direct} ${outcome(perGroup)}.`;
}

export type KobCutChance = 'in' | 'open' | 'out';

/** O que a colocação `place` num grupo JÁ encerrado garante enquanto os outros grupos jogam. */
export function kobCutChanceOf(groupSizes: readonly number[], cutSize: number, place: number): KobCutChance {
  const athletesUpTo = (position: number): number => groupSizes.reduce((total, size) => total + Math.min(size, position), 0);
  if (athletesUpTo(place) <= cutSize) return 'in';
  return athletesUpTo(place - 1) < cutSize ? 'open' : 'out';
}
