import { ChangeDetectionStrategy, Component, DestroyRef, computed, inject, signal } from '@angular/core';
import { NgTemplateOutlet } from '@angular/common';
import { Title } from '@angular/platform-browser';
import { TournamentBrowser } from './tournament-browser';
import { getPublicTournaments } from '../../../lib/firestore/tournaments';
import { toSlugId } from '../../../lib/slug';
import type { TournamentSummary } from '../../../lib/firestore/types';

/**
 * Porta de `TorneiosPage` (site Next.js) — listagem pública de torneios. Diferente do source
 * (Server Component com ISR `revalidate = 300`), este app é CSR-only: busca `getPublicTournaments`
 * no `constructor`, sempre no navegador do visitante — mesmo padrão de `TorneiosDestaqueSection`
 * (home). O JSON-LD `ItemList` do source vira um `<script>` montado imperativamente e anexado a
 * `document.head` (Angular não permite `<script>` estático no template), removido no destroy.
 */
@Component({
  selector: 'app-torneios-page',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [NgTemplateOutlet, TournamentBrowser],
  template: `
    <main class="mx-auto max-w-7xl px-5 pb-28 pt-28 sm:px-8 sm:pt-32">
      <ng-template #intro>
        <header>
          <h1 class="tn-index-title nx-title text-fg">Torneios na areia</h1>
          <p class="mt-6 max-w-xl text-lg text-text-mute sm:text-xl">
            Etapas de beach tennis e vôlei de praia abertas para inscrição. Acompanhe chaves,
            resultados e ranking em tempo real.
          </p>
        </header>
      </ng-template>

      @if (loading()) {
        <ng-container *ngTemplateOutlet="intro" />
        <ul class="mt-12 flex flex-col gap-3 lg:w-7/12">
          @for (i of skeletonSlots; track i) {
            <li class="h-28 animate-pulse rounded-4 bg-surface-1"></li>
          }
        </ul>
      } @else if (tournaments().length === 0) {
        <ng-container *ngTemplateOutlet="intro" />
        <div class="mt-16 max-w-xl border-t border-line-strong pt-10">
          <p class="nx-title text-3xl text-fg">Nenhum torneio público no momento</p>
          <p class="mt-3 max-w-sm text-base text-text-mute">
            Assim que novas etapas forem publicadas, elas aparecem aqui. Baixe o app para ser
            avisado.
          </p>
        </div>
      } @else {
        <app-tournament-browser [tournaments]="tournaments()">
          <ng-container *ngTemplateOutlet="intro" />
        </app-tournament-browser>
      }
    </main>
  `,
})
export class TorneiosPage {
  protected readonly tournaments = signal<TournamentSummary[]>([]);
  protected readonly loading = signal(true);
  protected readonly skeletonSlots = [0, 1, 2, 3];

  private readonly itemListJsonLd = computed(() => ({
    '@context': 'https://schema.org',
    '@type': 'ItemList',
    name: 'Torneios nexaGO',
    itemListElement: this.tournaments().map((t, i) => ({
      '@type': 'ListItem',
      position: i + 1,
      url: `https://nexago.com.br/torneios/${toSlugId(t.name, t.id)}`,
      name: t.name,
    })),
  }));

  constructor() {
    inject(Title).setTitle('Torneios de beach tennis e vôlei de praia · nexaGO');
    const destroyRef = inject(DestroyRef);

    getPublicTournaments().then((tournaments) => {
      this.tournaments.set(tournaments);
      this.loading.set(false);

      if (tournaments.length > 0) {
        const script = document.createElement('script');
        script.type = 'application/ld+json';
        script.text = JSON.stringify(this.itemListJsonLd());
        document.head.appendChild(script);
        destroyRef.onDestroy(() => script.remove());
      }
    });
  }
}
