import { ChangeDetectionStrategy, Component, computed, input, signal } from '@angular/core';
import { TournamentCard } from './tournament-card';
import { SearchInput, Chip } from '../../shared/hub/filter-controls';
import { StatusBadge } from '../../shared/hub/status-badge';
import { CoverStage } from './cover-stage';
import { tournamentCoverOrDefault } from '@nexago/tournament-covers';
import { sportLabel, STATUS_META } from '../../../lib/format';
import { isActiveStatus } from '../../../lib/firestore/tournament-status';
import type { TournamentListingStatus, TournamentSummary } from '../../../lib/firestore/types';

const STATUS_ORDER: TournamentListingStatus[] = ['live', 'open', 'almost_full', 'closed', 'ended'];

function unique(values: (string | null)[]): string[] {
  return [...new Set(values.filter((v): v is string => Boolean(v)))];
}

/**
 * Índice de torneios com filtros client-side
 * sobre a lista já carregada (somente leitura, sem novas consultas). Opções derivadas do
 * próprio dataset para não exibir filtros vazios. Busca por nome/local; filtros por esporte,
 * status e estado. Contagem de resultados é anunciada via aria-live. No desktop, à direita, um
 * palco WebGL preso (`CoverStage`) mostra a capa da linha sob o ponteiro ou o foco e troca de
 * uma para outra com o corte de ruído; o cabeçalho da página entra por `ng-content`.
 */
@Component({
  selector: 'app-tournament-browser',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [TournamentCard, SearchInput, Chip, StatusBadge, CoverStage],
  host: { class: 'block' },
  template: `
    <div class="lg:grid lg:grid-cols-12 lg:gap-14">
      <div class="min-w-0 lg:col-span-7">
        <ng-content />

        <!-- Busca e filtros -->
        <div class="mt-10 flex flex-col gap-5 [&_input]:h-12 [&_input]:border-text-dim [&_input]:text-base">
          <app-search-input
            [value]="query()"
            (valueChange)="query.set($event)"
            placeholder="Buscar por nome, arena ou cidade"
            label="Buscar torneios"
          />

          @if (sports().length > 1) {
            <fieldset class="flex flex-wrap items-center gap-2">
              <legend class="mb-2 text-sm text-text-mute">Esporte</legend>
              <app-chip [active]="sport() === null" (pressed)="sport.set(null)">Todos</app-chip>
              @for (s of sports(); track s) {
                <app-chip [active]="sport() === s" (pressed)="sport.set(s)">{{ sportLabel(s) }}</app-chip>
              }
            </fieldset>
          }

          @if (statuses().length > 1) {
            <fieldset class="flex flex-wrap items-center gap-2">
              <legend class="mb-2 text-sm text-text-mute">Status</legend>
              <app-chip [active]="status() === null" (pressed)="status.set(null)">Todos</app-chip>
              @for (s of statuses(); track s) {
                <app-chip [active]="status() === s" (pressed)="status.set(s)">{{ statusMeta[s].label }}</app-chip>
              }
            </fieldset>
          }

          @if (states().length > 1) {
            <div class="flex flex-col gap-2">
              <label class="text-sm text-text-mute" for="filter-state">Estado</label>
              <select
                id="filter-state"
                (change)="state.set($any($event.target).value || null)"
                class="h-11 w-fit cursor-pointer rounded-pill border border-text-dim bg-surface-0 px-4 text-sm font-600 text-fg focus-visible:border-brand/50 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-brand/40"
              >
                <option value="" [selected]="state() === null">Todos os estados</option>
                @for (uf of states(); track uf) {
                  <option [value]="uf" [selected]="uf === state()">{{ uf }}</option>
                }
              </select>
            </div>
          }
        </div>

        <!-- Contagem + limpar -->
        <div class="mt-10 flex min-h-11 items-center justify-between gap-4 border-b border-line-strong pb-4">
          <p class="text-base text-text-mute" aria-live="polite">{{ countLabel() }}</p>
          @if (hasActiveFilters()) {
            <button
              type="button"
              (click)="clearAll()"
              class="inline-flex min-h-11 items-center gap-1.5 rounded-pill px-3 text-sm font-600 text-text-mute transition-colors hover:text-brand focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-brand/40"
            >
              <svg class="size-4" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
                <path d="M18 6 6 18" /><path d="m6 6 12 12" />
              </svg>
              Limpar filtros
            </button>
          }
        </div>

        <!-- Resultados: ativos no índice principal, encerrados na seção abaixo -->
        @if (filtered().length > 0) {
          @if (active().length > 0) {
            <ul class="mt-2 flex flex-col">
              @for (t of active(); track t.id) {
                <li>
                  <app-tournament-card [t]="t" [active]="t.id === stageTournament()?.id" (activate)="activeId.set(t.id)" />
                </li>
              }
            </ul>
          } @else {
            <p class="mt-6 text-base text-text-mute">
              Nenhum torneio aberto ou em andamento no momento — veja os que já aconteceram abaixo.
            </p>
          }

          @if (ended().length > 0) {
            <section class="mt-20">
              <h2 class="tn-section nx-title text-fg">Já aconteceram</h2>
              <p class="mt-3 text-base text-text-mute">
                {{ ended().length === 1 ? '1 torneio encerrado' : ended().length + ' torneios encerrados' }}
              </p>
              <ul class="mt-6 flex flex-col border-t border-line-strong">
                @for (t of ended(); track t.id) {
                  <li>
                    <app-tournament-card [t]="t" [active]="t.id === stageTournament()?.id" (activate)="activeId.set(t.id)" />
                  </li>
                }
              </ul>
            </section>
          }
        } @else {
          <div class="mt-12">
            <p class="nx-title text-3xl text-fg">Nenhum torneio encontrado</p>
            <p class="mt-3 max-w-sm text-base text-text-mute">
              Tente ajustar a busca ou os filtros para ver mais resultados.
            </p>
            <button
              type="button"
              (click)="clearAll()"
              class="mt-6 inline-flex min-h-11 items-center gap-1.5 rounded-pill border border-line-strong bg-surface-0 px-5 text-sm font-600 text-fg transition-colors hover:border-brand/40 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-brand/40"
            >
              Limpar filtros
            </button>
          </div>
        }
      </div>

      <!-- Palco: a capa da linha ativa, trocada pelo corte WebGL. Só no desktop. -->
      <aside aria-hidden="true" class="hidden lg:col-span-5 lg:block">
        <div class="nx-night sticky top-24 h-[calc(100svh-8rem)] min-h-[30rem] overflow-clip rounded-5 border border-line">
          <app-cover-stage [src]="stageCover()" />
          <div class="pointer-events-none absolute inset-x-0 bottom-0 h-1/2 bg-gradient-to-t from-bg/90 to-transparent"></div>
          @if (stageTournament(); as t) {
            <div class="pointer-events-none absolute inset-x-0 bottom-0 p-8">
              <app-status-badge [status]="t.listingStatus" />
              <p class="nx-title mt-4 text-4xl text-fg">{{ t.name }}</p>
            </div>
          }
        </div>
      </aside>
    </div>
  `,
})
export class TournamentBrowser {
  readonly tournaments = input.required<TournamentSummary[]>();

  protected readonly query = signal('');
  protected readonly sport = signal<string | null>(null);
  protected readonly status = signal<TournamentListingStatus | null>(null);
  protected readonly state = signal<string | null>(null);

  protected readonly sportLabel = sportLabel;
  protected readonly statusMeta = STATUS_META;

  protected readonly sports = computed(() => unique(this.tournaments().map((t) => t.sport)));
  protected readonly statuses = computed(() => {
    const present = new Set(this.tournaments().map((t) => t.listingStatus));
    return STATUS_ORDER.filter((s) => present.has(s));
  });
  protected readonly states = computed(() => unique(this.tournaments().map((t) => t.state)).sort());

  protected readonly filtered = computed(() => {
    const q = this.query().trim().toLowerCase();
    const sport = this.sport();
    const status = this.status();
    const state = this.state();
    return this.tournaments().filter((t) => {
      if (sport && t.sport !== sport) return false;
      if (status && t.listingStatus !== status) return false;
      if (state && t.state !== state) return false;
      if (q) {
        const haystack = [t.name, t.city, t.locationName, t.state].filter(Boolean).join(' ').toLowerCase();
        if (!haystack.includes(q)) return false;
      }
      return true;
    });
  });

  // A lista já chega ordenada (ativos por data crescente, encerrados decrescente) — aqui só
  // separa em duas seções, preservando essa ordem.
  protected readonly active = computed(() => this.filtered().filter((t) => isActiveStatus(t.listingStatus)));
  protected readonly ended = computed(() => this.filtered().filter((t) => !isActiveStatus(t.listingStatus)));

  /** Linha sob o ponteiro ou o foco; sem nenhuma, a primeira da lista filtrada. */
  protected readonly activeId = signal<string | null>(null);
  protected readonly stageTournament = computed(() => {
    const list = this.filtered();
    return list.find((t) => t.id === this.activeId()) ?? (list.length > 0 ? list[0] : null);
  });
  protected readonly stageCover = computed(() => {
    const t = this.stageTournament();
    return t ? tournamentCoverOrDefault(t.coverUrl, t.sport) : null;
  });

  protected readonly hasActiveFilters = computed(
    () => Boolean(this.query()) || this.sport() !== null || this.status() !== null || this.state() !== null,
  );

  protected readonly countLabel = computed(() => {
    const total = this.tournaments().length;
    const shown = this.filtered().length;
    const noun = total === 1 ? 'torneio' : 'torneios';
    return shown === total ? `${total} ${noun}` : `${shown} de ${total} ${noun}`;
  });

  protected clearAll(): void {
    this.query.set('');
    this.sport.set(null);
    this.status.set(null);
    this.state.set(null);
  }
}
