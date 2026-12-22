import { computed, type Signal } from '@angular/core';
import { nextMatchOf } from '../tournament-live.selectors';
import type { TournamentLiveStore } from '../tournament-live.store';
import { kobGenderOf, kobPhasesOf } from './kob-category';
import { kobJourneyOf, type KobJourneyView } from './kob-journey';

/** `kobJourneyOf` ligada ao store ao vivo. `null` fora do formato ou sem grupo para o atleta. */
export function kobJourneyComputed(store: TournamentLiveStore, categoryId: () => string | null): Signal<KobJourneyView | null> {
  return computed(() => {
    const id = categoryId();
    const category = id ? store.categoryById(id) : null;
    if (!id || !category) return null;
    const matches = store.matchesOfCategory(id);
    const phases = kobPhasesOf(category, matches);
    if (!phases) return null;
    const myAthleteIds = store.myTeamIds();
    return kobJourneyOf(
      {
        gender: kobGenderOf(category),
        myAthleteIds,
        athleteNameOf: (soloTeamId) => store.athleteNameOf(soloTeamId),
        sideNameOf: (m, side) => store.matchSideOf(m, side).name,
      },
      phases,
      nextMatchOf(matches, myAthleteIds),
    );
  });
}
