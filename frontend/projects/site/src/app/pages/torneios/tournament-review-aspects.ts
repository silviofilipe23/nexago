import { ChangeDetectionStrategy, Component, computed, input } from '@angular/core';
import { publicAspectRows, reviewTurnoutLabel, type PublicReviewSummary } from '../../../lib/tournament-reviews';

/** "Como os atletas avaliaram" (spec §5): média de cada aspecto com nota. Some abaixo de 3
 *  avaliações e quando nenhum aspecto foi avaliado. */
@Component({
  selector: 'app-tournament-review-aspects',
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    @if (rows().length) {
      <section class="mx-auto max-w-6xl px-5 pt-20 sm:px-8 sm:pt-28">
        <div class="grid gap-10 lg:grid-cols-12">
          <div class="lg:col-span-4">
            <h2 class="tn-section nx-title text-fg">Como os atletas avaliaram</h2>
            @if (turnout(); as turnout) {
              <p data-turnout class="mt-4 text-base text-text-mute">{{ turnout }}</p>
            }
          </div>
          <ul class="flex flex-col gap-7 lg:col-span-8">
            @for (row of rows(); track row.key) {
              <li>
                <div class="flex items-baseline justify-between gap-4">
                  <span data-label class="text-lg font-600 text-fg">{{ row.label }}</span>
                  <span data-value class="nx-score text-3xl text-fg">{{ row.value }}</span>
                </div>
                <div class="mt-3 h-1.5 overflow-hidden rounded-pill bg-surface-2">
                  <span data-bar class="block h-full rounded-pill bg-brand" [style.width.%]="row.pct"></span>
                </div>
              </li>
            }
          </ul>
        </div>
      </section>
    }
  `,
})
export class TournamentReviewAspects {
  readonly summary = input<PublicReviewSummary | null>(null);
  protected readonly rows = computed(() => publicAspectRows(this.summary()));
  protected readonly turnout = computed(() => reviewTurnoutLabel(this.summary()));
}
