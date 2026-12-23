import { ChangeDetectionStrategy, Component, DestroyRef, computed, inject, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { kobGenderOf, kobPhasesOf } from '../kob/kob-category';
import { kobStandingsScreenOf, type KobStandingsScreenView, type KobStandingsStageView } from '../kob/kob-standings-screen';
import { TournamentLiveStore } from '../tournament-live.store';
import { parentCategoryId } from './category-route';

/**
 * Sub-visão "Tabela" do Rei/Rainha da Praia: a pontuação individual para acompanhar ao vivo, sem
 * os jogos no meio. Cada grupo com os pontos de cada rodada e, com mais de um grupo, a disputa
 * pela vaga na fase inteira. Todo o texto e toda a conta vêm de `kobStandingsScreenOf`.
 */
@Component({
  selector: 'app-category-standings',
  imports: [RouterLink],
  templateUrl: './category-standings.component.html',
  styleUrl: './category-standings.component.scss',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class CategoryStandingsComponent {
  protected readonly store = inject(TournamentLiveStore);
  protected readonly categoryId = parentCategoryId();

  /** A fase escolhida; `null` acompanha a que está valendo. */
  private readonly pickedStage = signal<number | null>(null);

  constructor() {
    // Placar lançado na mesa muda a tabela na hora, sem recarregar.
    inject(DestroyRef).onDestroy(this.store.acquireLive());
  }

  protected readonly screen = computed<KobStandingsScreenView | null>(() => {
    const category = this.store.categoryById(this.categoryId());
    const phases = kobPhasesOf(category, this.store.matchesOfCategory(this.categoryId()));
    if (!category || !phases) return null;
    return kobStandingsScreenOf(
      {
        gender: kobGenderOf(category),
        myAthleteIds: this.store.myTeamIds(),
        athleteNameOf: (soloTeamId) => this.store.athleteNameOf(soloTeamId),
        athletePlayerOf: (soloTeamId) => this.store.athletePlayerOf(soloTeamId),
        sideNameOf: (m, side) => this.store.matchSideOf(m, side).name,
      },
      phases,
    );
  });

  protected readonly stage = computed<KobStandingsStageView | null>(() => {
    const screen = this.screen();
    const number = this.pickedStage() ?? screen?.currentStage;
    return screen?.stages.find((entry) => entry.stage === number) ?? null;
  });

  protected pickStage(stage: number): void {
    this.pickedStage.set(stage);
  }
}
