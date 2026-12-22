import { ChangeDetectionStrategy, Component, inject, input } from '@angular/core';
import { TournamentLiveStore } from '../tournament-live.store';
import { kobJourneyComputed } from './kob-journey-source';

/** A campanha individual do atleta logado no Rei/Rainha da Praia (`kobJourneyOf`): posição na
 *  tabela, o que a fase decide, próximo jogo, folga e desfecho. Some em qualquer outro formato. */
@Component({
  selector: 'app-kob-journey-card',
  template: `
    @if (journey(); as j) {
      <section class="kj" [attr.data-tone]="j.isWin ? 'win' : null">
        <p class="kj__kicker">{{ j.kicker }}</p>
        <h2 class="kj__title">{{ j.title }}</h2>
        @if (j.standingLine) {
          <p class="kj__standing">{{ j.standingLine }}</p>
        }
        @if (j.text) {
          <p class="kj__text">{{ j.text }}</p>
        }
        @if (showNextGame() && j.nextGameLine) {
          <p class="kj__line">{{ j.nextGameLine }}</p>
        }
        @if (j.restLine) {
          <p class="kj__line">{{ j.restLine }}</p>
        }
      </section>
    }
  `,
  styleUrl: './kob-journey-card.component.scss',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class KobJourneyCardComponent {
  private readonly store = inject(TournamentLiveStore);

  readonly categoryId = input.required<string | null>();
  /** Desligado onde a tela já mostra o próximo jogo com destaque. */
  readonly showNextGame = input(true);

  protected readonly journey = kobJourneyComputed(this.store, () => this.categoryId());
}
