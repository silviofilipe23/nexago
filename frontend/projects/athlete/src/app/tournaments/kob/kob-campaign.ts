import type { KobMatchState } from '@nexago/king-of-beach';
import type { TournamentMatch } from '../../data/matches-repository';
import type { TournamentCategoryOffer } from '../../data/tournaments-repository';
import { matchIsCompleted } from '../../data/matches-repository';
import type { CampaignPlacement } from '../campaign/campaign-share';
import { outcomeOf, sideOf, type MatchSideFields } from '../tournament-live.selectors';
import { kingOfBeachFormatLabelOf, kobGenderOf, kobPhasesOf } from './kob-category';

/**
 * A colocação do atleta no Rei/Rainha da Praia, para o card de campanha e a home. O título é de um
 * atleta só: o finalista do lado que venceu. Para o parceiro escolhido a final vale como vitória, e
 * nunca como título. Pura.
 */
export interface KobCampaign {
  /** "Rainha da Praia". */
  formatLabel: string;
  /** "RAINHA": o título do card de quem venceu. */
  championTitle: string;
  /** Quem ficou em 3º; `null` enquanto não se sabe. */
  third: string | null;
}

/** `null` fora do formato. Sem as partidas da categoria (a home só tem as do atleta), o 3º lugar sai
 *  do retrato que o servidor grava ao montar a final. */
export function kobCampaignOf(
  category: Pick<TournamentCategoryOffer, 'kob' | 'genderType'> | null | undefined,
  categoryMatches: readonly TournamentMatch[] | null = null,
): KobCampaign | null {
  if (!category?.kob) return null;
  const podium = categoryMatches ? kobPhasesOf(category, categoryMatches)?.podium : null;
  const gender = kobGenderOf(category);
  return {
    formatLabel: kingOfBeachFormatLabelOf(category.genderType),
    championTitle: gender === 'female' ? 'RAINHA' : gender === 'male' ? 'REI' : 'CAMPEÃO',
    third: podium?.third ?? category.kob.final?.third ?? null,
  };
}

type PlacementFields = Pick<TournamentMatch, 'status' | 'winnerId'> & MatchSideFields;

/** O finalista de um lado da final; o outro atleta do lado é o parceiro que ele escolheu. */
function isFinalistOf(kob: KobMatchState, side: 'A' | 'B', myTeamIds: ReadonlySet<string>): boolean {
  return kob.finalists !== null && myTeamIds.has(kob.finalists[side]);
}

/** `matches` são as da categoria, ou só as do atleta. */
export function kobPlacementOf(matches: readonly PlacementFields[], myTeamIds: ReadonlySet<string>, third: string | null): CampaignPlacement {
  const final = matches.find((m) => m.kob?.isFinal);
  // Final em aberto: ninguém tem colocação ainda, nem o 3º.
  if (final && !matchIsCompleted(final)) return 'none';
  const side = final ? sideOf(final, myTeamIds) : null;
  if (final?.kob && side && isFinalistOf(final.kob, side, myTeamIds)) {
    const outcome = outcomeOf(final, myTeamIds);
    return outcome === 'win' ? 'champion' : outcome === 'loss' ? 'runner-up' : 'none';
  }
  return third !== null && myTeamIds.has(third) ? 'third' : 'none';
}
