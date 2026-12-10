import { ChangeDetectionStrategy, Component, computed, input, output } from '@angular/core';
import { RouterLink } from '@angular/router';
import { StatusBadge } from '../../shared/hub/status-badge';
import { sportLabel } from '../../../lib/format';
import { toSlugId } from '../../../lib/slug';
import { tournamentCoverOrDefault } from '@nexago/tournament-covers';
import type { TournamentSummary } from '../../../lib/firestore/types';

/**
 * Linha do índice de `/torneios`. No desktop a capa não fica na linha: passar o ponteiro ou o
 * foco emite `activate` e o palco WebGL ao lado (`TournamentBrowser`) troca para ela. No
 * celular e no tablet cada linha leva a própria foto, já que o palco não aparece.
 */
@Component({
  selector: 'app-tournament-card',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [RouterLink, StatusBadge],
  host: { class: 'contents' },
  template: `
    <a
      [routerLink]="['/torneios', slug()]"
      (mouseenter)="activate.emit()"
      (focus)="activate.emit()"
      [attr.data-active]="active()"
      class="tn-row group grid grid-cols-[6rem_minmax(0,1fr)] items-center gap-x-5 gap-y-3 rounded-4 border border-transparent px-3 py-5 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-brand focus-visible:ring-offset-2 focus-visible:ring-offset-bg sm:grid-cols-[8rem_minmax(0,1fr)_auto] sm:px-4 lg:grid-cols-[minmax(0,1fr)_auto] lg:py-7"
    >
      <div class="relative aspect-[4/5] overflow-hidden rounded-3 bg-surface-2 lg:hidden">
        @if (cover(); as cover) {
          <img [src]="cover" alt="" loading="lazy" class="size-full object-cover" />
        } @else {
          <div aria-hidden="true" class="tn-stage-sand size-full"></div>
        }
      </div>

      <div class="min-w-0">
        <div class="flex flex-wrap items-center gap-x-3 gap-y-2 text-sm text-text-mute">
          <app-status-badge [status]="t().listingStatus" />
          @if (t().liveMatchesNow > 0) {
            <span class="font-600 text-live">{{ t().liveMatchesNow }} ao vivo</span>
          }
          <span>{{ sportLabel(t().sport) }}</span>
        </div>
        <h3 class="tn-row-name nx-title mt-3 text-fg">{{ t().name }}</h3>
        <dl class="mt-3 flex flex-wrap gap-x-5 gap-y-1 text-base text-text-mute">
          <div>
            <dt class="sr-only">Local</dt>
            <dd>{{ place() }}</dd>
          </div>
          @if (t().dateLabel; as dateLabel) {
            <div>
              <dt class="sr-only">Data</dt>
              <dd class="font-600 text-fg">{{ dateLabel }}</dd>
            </div>
          }
          @if (t().categoriesCount > 0) {
            <div>
              <dt class="sr-only">Categorias</dt>
              <dd>{{ t().categoriesCount }} {{ t().categoriesCount === 1 ? 'categoria' : 'categorias' }}</dd>
            </div>
          }
          <div>
            <dt class="sr-only">Inscritos</dt>
            <dd>{{ t().enrolledCount }} inscritos</dd>
          </div>
          @if (t().leagueStageName; as stageName) {
            <div>
              <dt class="sr-only">Etapa</dt>
              <dd>{{ stageName }}</dd>
            </div>
          }
        </dl>
      </div>

      <svg class="tn-row-arrow col-start-2 size-6 text-brand sm:col-start-auto" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
        <path d="M5 12h14" /><path d="m12 5 7 7-7 7" />
      </svg>
    </a>
  `,
})
export class TournamentCard {
  readonly t = input.required<TournamentSummary>();
  /** Linha em destaque: a capa dela está no palco ao lado (desktop). */
  readonly active = input(false);
  /** Ponteiro ou foco entrou na linha: o palco troca para a capa dela. */
  readonly activate = output<void>();

  protected readonly sportLabel = sportLabel;
  protected readonly slug = computed(() => toSlugId(this.t().name, this.t().id));

  /** Capa enviada, senão a arte do esporte; `null` vira areia. */
  protected readonly cover = computed(() =>
    tournamentCoverOrDefault(this.t().coverUrl, this.t().sport),
  );
  protected readonly place = computed(() => {
    const t = this.t();
    return [t.locationName, t.city].filter(Boolean).join(', ') || 'Local a definir';
  });
}
