import { ChangeDetectionStrategy, Component, computed, input } from '@angular/core';
import { RouterLink } from '@angular/router';
import { StatusBadge } from '../../shared/hub/status-badge';
import { CoverStage } from './cover-stage';
import { sportLabel, formatDate } from '../../../lib/format';
import { tournamentCoverOrDefault } from '@nexago/tournament-covers';
import type { TournamentDetail } from '../../../lib/firestore/types';

/**
 * Herói da página do torneio: a primeira tela inteira é a capa, num palco WebGL
 * (`CoverStage`): ela entra queimando por um corte de ruído, ondula como areia sob o cursor e
 * escorre na rolagem. Sem capa enviada, a arte do esporte; sem arte, areia nas cores da marca.
 *
 * O nome do torneio é o título, na voz de transmissão da home (`.nx-title`). As ações da
 * primeira tela (inscrição, ao vivo, seguir) vêm da página por projeção (`ng-content`), que
 * é quem sabe o status. O trecho é sempre noturno (`nx-night`), em qualquer tema, porque fica
 * sobre a foto.
 *
 * Altura MÍNIMA, não fixa: o link e o texto ficam no fluxo e o herói cresce quando o conteúdo
 * não cabe (título longo, selo da avaliação, linha do organizador), sem subir por cima do
 * "Todos os torneios" num telefone baixo.
 */
@Component({
  selector: 'app-tournament-hero',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [RouterLink, StatusBadge, CoverStage],
  host: { class: 'nx-night relative isolate flex w-full flex-col min-h-[max(34rem,100svh)]' },
  template: `
    <app-cover-stage [src]="cover()" [scrollLinked]="true" class="-z-10" />
    <div aria-hidden="true" class="pointer-events-none absolute inset-0 -z-10 bg-gradient-to-t from-bg via-bg/50 to-bg/0"></div>
    <div aria-hidden="true" class="pointer-events-none absolute inset-x-0 top-0 -z-10 h-48 bg-gradient-to-b from-bg/80 to-transparent"></div>

    <div class="mx-auto w-full max-w-6xl px-5 pt-24 sm:px-8 sm:pt-28">
      <a
        routerLink="/torneios"
        class="inline-flex min-h-11 items-center gap-2 rounded-pill bg-glass px-4 text-sm font-600 text-fg backdrop-blur-md transition-colors hover:text-brand focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-brand focus-visible:ring-offset-2 focus-visible:ring-offset-bg"
      >
        <svg class="size-4" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
          <path d="m12 19-7-7 7-7" /><path d="M19 12H5" />
        </svg>
        Todos os torneios
      </a>
    </div>

    <div class="tn-rise mx-auto mt-auto w-full max-w-6xl px-5 pb-10 pt-16 sm:px-8 sm:pb-14">
      <div class="flex flex-wrap items-center gap-x-4 gap-y-2 text-sm text-text-mute">
        <span class="font-600 text-fg">{{ sportLabel(t().sport) }}</span>
        <app-status-badge [status]="t().listingStatus" />
        @if (t().leagueStageName; as stageName) {
          <span>{{ stageName }}</span>
        }
        @if (reviewBadge(); as badge) {
          <span class="inline-flex items-center rounded-pill border border-pending/30 bg-pending/10 px-2.5 py-1 text-xs font-600 text-pending">{{ badge }}</span>
        }
      </div>

      <h1 class="tn-name nx-title mt-5 max-w-[14ch] text-fg">{{ t().name }}</h1>

      <dl class="mt-6 flex flex-wrap gap-x-8 gap-y-3 text-base text-text-mute">
        @if (place(); as place) {
          <div class="flex items-center gap-2">
            <dt class="sr-only">Local</dt>
            <svg class="size-4 text-brand" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
              <path d="M20 10c0 4.993-5.539 10.193-7.399 11.799a1 1 0 0 1-1.202 0C9.539 20.193 4 14.993 4 10a8 8 0 0 1 16 0" />
              <circle cx="12" cy="10" r="3" />
            </svg>
            <dd>{{ place }}</dd>
          </div>
        }
        @if (t().dateLabel || t().startAt) {
          <div class="flex items-center gap-2">
            <dt class="sr-only">Data</dt>
            <svg class="size-4 text-brand" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
              <rect width="18" height="18" x="3" y="4" rx="2" ry="2" />
              <path d="M16 2v4M8 2v4M3 10h18" />
            </svg>
            <dd>{{ t().dateLabel ?? formatDate(t().startAt) }}</dd>
          </div>
        }
        <div class="flex items-center gap-2">
          <dt class="sr-only">Inscritos</dt>
          <svg class="size-4 text-brand" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
            <path d="M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2" /><circle cx="9" cy="7" r="4" />
            <path d="M22 21v-2a4 4 0 0 0-3-3.87" /><path d="M16 3.13a4 4 0 0 1 0 7.75" />
          </svg>
          <dd>{{ t().enrolledCount }} inscritos</dd>
        </div>
        @if (organizerLine(); as line) {
          <div class="flex items-center gap-2">
            <dt class="sr-only">Organizador</dt>
            <svg class="size-4 text-brand" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
              <path d="M19 21v-2a4 4 0 0 0-4-4H9a4 4 0 0 0-4 4v2" /><circle cx="12" cy="7" r="4" />
            </svg>
            <dd>{{ line }}</dd>
          </div>
        }
      </dl>

      <div class="mt-8 flex flex-col gap-3 sm:flex-row sm:flex-wrap sm:items-center">
        <ng-content />
      </div>
    </div>
  `,
})
export class TournamentHero {
  readonly t = input.required<TournamentDetail>();
  /** Selo "★ 4,6 · 23 avaliações" (spec §5) — `null` abaixo de 3 avaliações ou sem leitura. */
  readonly reviewBadge = input<string | null>(null);
  /** "Organizado por {nome}", com a nota do organizador quando ele tem 3+ avaliações. */
  readonly organizerLine = input<string | null>(null);

  protected readonly sportLabel = sportLabel;
  protected readonly formatDate = formatDate;

  /** Capa enviada, senão a arte do esporte; `null` vira areia no palco. */
  protected readonly cover = computed(() =>
    tournamentCoverOrDefault(this.t().coverUrl, this.t().sport),
  );
  protected readonly place = computed(() => {
    const t = this.t();
    return [t.locationName, t.city, t.state].filter(Boolean).join(', ');
  });
}
