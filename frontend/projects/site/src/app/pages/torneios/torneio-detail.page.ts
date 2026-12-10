import {
  ChangeDetectionStrategy,
  Component,
  DestroyRef,
  computed,
  effect,
  inject,
  input,
  signal,
} from '@angular/core';
import { NgTemplateOutlet } from '@angular/common';
import { RouterLink } from '@angular/router';
import { Title } from '@angular/platform-browser';
import { TournamentHero } from './tournament-hero';
import { RevealDirective } from '../../shared/reveal.directive';
import { ButtonDirective } from '../../shared/ui/button.directive';
import { FollowButtonComponent } from './follow-button';
import { TournamentReviewAspects } from './tournament-review-aspects';
import { getOrganizerName, getOrganizerReputation, getPublicReviewSummary } from '../../../lib/firestore/tournament-reviews';
import { organizerLine, reviewBadgeLabel, type OrganizerReputation, type PublicReviewSummary } from '../../../lib/tournament-reviews';
import { liveUrlFor } from '../../../lib/tournament-live-link';
import { getTournamentById } from '../../../lib/firestore/tournaments';
import { sportLabel, genderLabel, formatCents } from '../../../lib/format';
import { extractId, toSlugId } from '../../../lib/slug';
import type { TournamentDetail, TournamentListingStatus } from '../../../lib/firestore/types';

/** O bloco de ação no pé da página fala a verdade do status — nada de "Inscreva-se" em torneio
 *  cancelado ou que já aconteceu. */
const CTA_COPY: Record<TournamentListingStatus, { title: string; description: string }> = {
  open: {
    title: 'Quer jogar essa etapa?',
    description: 'Inscreva-se pelo site ou pelo app e acompanhe ao vivo.',
  },
  almost_full: {
    title: 'Últimas vagas nessa etapa',
    description: 'As vagas estão acabando — garanta a sua pelo site ou pelo app.',
  },
  closed: {
    title: 'Inscrições encerradas',
    description:
      'As chaves já estão fechadas. Acompanhe os jogos ao vivo aqui pelo navegador ou no app.',
  },
  live: {
    title: 'Acontecendo agora',
    description: 'Acompanhe as chaves e os resultados ao vivo aqui pelo navegador ou no app.',
  },
  ended: {
    title: 'Esse torneio já aconteceu',
    description: 'Veja as etapas com inscrições abertas e não perca a próxima.',
  },
  cancelled: {
    title: 'Esse torneio foi cancelado',
    description: 'O organizador cancelou essa etapa. Veja outros torneios abertos na areia.',
  },
};

/**
 * Porta de `TorneioDetailPage` (site Next.js) — página do torneio individual. Diferente do
 * source (Server Component com `generateStaticParams`/`generateMetadata`/redirect canônico
 * server-side), este app é CSR-only: busca `getTournamentById` no `constructor` a partir do
 * `id` de rota (já vinculado via `withComponentInputBinding`), sem redirect de slug — a URL
 * "slug-id" e a URL "id puro" simplesmente renderizam o mesmo conteúdo (`extractId` aceita
 * as duas). Não encontrado / rascunho / não público cai num estado de erro simples, sem
 * 404 em nível de rota (não há SSR pra emitir status HTTP mesmo). O JSON-LD `SportsEvent`
 * do source vira um `<script>` montado imperativamente (mesmo padrão de `torneios.page.ts`).
 */
@Component({
  selector: 'app-torneio-detail-page',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [
    NgTemplateOutlet,
    RouterLink,
    TournamentHero,
    RevealDirective,
    ButtonDirective,
    FollowButtonComponent,
    TournamentReviewAspects,
  ],
  template: `
    <main>
      @if (loading()) {
        <div class="min-h-[max(34rem,100svh)] animate-pulse bg-surface-1"></div>
      } @else if (tournament(); as t) {
        <app-tournament-hero [t]="t" [reviewBadge]="reviewBadge()" [organizerLine]="organizerText()">
          <ng-container *ngTemplateOutlet="primaryAction; context: { $implicit: t }" />
          <app-follow-button [id]="t.id" />
        </app-tournament-hero>

        @if (t.description; as description) {
          <section class="mx-auto max-w-6xl px-5 pt-20 sm:px-8 sm:pt-28">
            <div nxReveal class="grid gap-6 lg:grid-cols-12">
              <h2 class="tn-section nx-title text-fg lg:col-span-4">A etapa</h2>
              <p class="whitespace-pre-line text-xl leading-relaxed text-fg sm:text-2xl lg:col-span-8">
                {{ description }}
              </p>
            </div>
          </section>
        }

        @if (t.categories.length > 0) {
          <section class="mx-auto max-w-6xl px-5 pt-20 sm:px-8 sm:pt-28">
            <div nxReveal class="flex flex-wrap items-end justify-between gap-4">
              <h2 class="tn-section nx-title text-fg">Categorias</h2>
              <p class="text-base text-text-mute">
                {{ t.categories.length }} {{ t.categories.length === 1 ? 'categoria' : 'categorias' }}
              </p>
            </div>
            <ul class="mt-10 border-t border-line-strong">
              @for (c of t.categories; track $index) {
                <li nxReveal [nxRevealDelay]="$index * 60" class="grid grid-cols-[minmax(0,1fr)_auto] items-center gap-x-6 gap-y-1 border-b border-line-strong py-6 sm:py-8">
                  <p class="nx-title text-2xl text-fg sm:text-3xl">
                    {{ c.categoryName ?? (c.level ?? 'Categoria') + ' ' + genderLabel(c.genderType).toLowerCase() }}
                  </p>
                  @if (c.entryFeeCents !== undefined) {
                    <p class="nx-score row-span-2 text-right text-4xl text-brand sm:text-6xl">{{ formatCents(c.entryFeeCents) }}</p>
                  }
                  @if (c.spotsTotal !== undefined) {
                    <p class="text-base text-text-mute">{{ c.spotsTotal }} vagas</p>
                  }
                </li>
              }
            </ul>
          </section>
        }

        <app-tournament-review-aspects [summary]="reviewSummary()" />

        <section class="mt-20 border-y border-line bg-surface-0 sm:mt-28">
          <div nxReveal class="mx-auto grid max-w-6xl gap-8 px-5 py-20 sm:px-8 sm:py-28 lg:grid-cols-12 lg:items-end">
            <div class="lg:col-span-7">
              <p class="tn-section nx-title text-fg">{{ ctaFor(t.listingStatus).title }}</p>
              <p class="mt-4 max-w-xl text-lg text-text-mute">{{ ctaFor(t.listingStatus).description }}</p>
            </div>
            <div class="flex flex-col gap-3 sm:flex-row lg:col-span-5 lg:justify-end">
              <ng-container *ngTemplateOutlet="primaryAction; context: { $implicit: t }" />
              <a nxButton="secondary" routerLink="/baixar" class="w-full whitespace-nowrap sm:w-auto">Baixar o app</a>
            </div>
          </div>
        </section>

        <ng-template #primaryAction let-t>
          @if (acceptsRegistration(t.listingStatus)) {
            <a
              nxButton="primary"
              [href]="'https://atleta.nexago.com.br/torneios/' + t.id + '/inscricao'"
              target="_blank"
              rel="noopener noreferrer"
              class="w-full whitespace-nowrap sm:w-auto"
            >
              Inscreva-se
            </a>
          } @else if (liveUrlFor(t.listingStatus, t.id); as liveUrl) {
            <a
              nxButton="primary"
              [href]="liveUrl"
              target="_blank"
              rel="noopener noreferrer"
              class="w-full whitespace-nowrap sm:w-auto"
            >
              Acompanhar ao vivo
            </a>
          } @else {
            <a nxButton="primary" routerLink="/torneios" class="w-full whitespace-nowrap sm:w-auto">Ver torneios abertos</a>
          }
        </ng-template>
      } @else {
        <div class="mx-auto max-w-2xl px-5 pb-24 pt-32 text-center sm:px-6">
          <p class="tn-section nx-title text-fg">Torneio não encontrado</p>
          <p class="mx-auto mt-4 max-w-sm text-base text-text-mute">
            Esse torneio não existe, foi removido ou ainda não está publicado.
          </p>
          <a nxButton="primary" routerLink="/torneios" class="mt-8 inline-flex">Ver todos os torneios</a>
        </div>
      }
    </main>
  `,
})
export class TorneioDetailPage {
  readonly id = input.required<string>();

  protected readonly tournament = signal<TournamentDetail | null>(null);
  protected readonly loading = signal(true);
  /** Avaliação pública (spec §5). Uma leitura por visita — o firestore-lite não tem listener. */
  protected readonly reviewSummary = signal<PublicReviewSummary | null>(null);
  protected readonly organizerReputation = signal<OrganizerReputation | null>(null);
  protected readonly organizerName = signal<string | null>(null);
  protected readonly reviewBadge = computed(() => reviewBadgeLabel(this.reviewSummary()));
  protected readonly organizerText = computed(() => organizerLine(this.organizerName(), this.organizerReputation()));

  protected readonly sportLabel = sportLabel;
  protected readonly genderLabel = genderLabel;
  protected readonly formatCents = formatCents;
  protected readonly liveUrlFor = liveUrlFor;

  protected acceptsRegistration(status: TournamentListingStatus): boolean {
    return status === 'open' || status === 'almost_full';
  }

  protected ctaFor(status: TournamentListingStatus): { title: string; description: string } {
    return CTA_COPY[status];
  }

  private readonly titleService = inject(Title);
  private readonly destroyRef = inject(DestroyRef);

  constructor() {
    effect((onCleanup) => {
      const id = this.id();
      this.loading.set(true);
      this.tournament.set(null);
      this.reviewSummary.set(null);
      this.organizerReputation.set(null);
      this.organizerName.set(null);

      let cancelled = false;
      onCleanup(() => {
        cancelled = true;
      });

      getTournamentById(extractId(id)).then((t) => {
        if (cancelled) return;
        this.tournament.set(t);
        this.loading.set(false);

        if (t) {
          this.titleService.setTitle(`${t.name} · nexaGO`);
          this.appendJsonLd(t);
          // Leituras extras não seguram a página: chegam depois e só acrescentam o selo, a
          // seção e a linha do organizador. `cancelled` descarta o que chegar após trocar de torneio.
          void getPublicReviewSummary(t.id).then((summary) => {
            if (!cancelled) this.reviewSummary.set(summary);
          });
          const managerId = t.managerId;
          if (managerId) {
            void Promise.all([getOrganizerName(managerId), getOrganizerReputation(managerId)]).then(([name, reputation]) => {
              if (cancelled) return;
              this.organizerName.set(name);
              this.organizerReputation.set(reputation);
            });
          }
        } else {
          this.titleService.setTitle('Torneio não encontrado · nexaGO');
        }
      });
    });
  }

  private appendJsonLd(t: TournamentDetail): void {
    const slug = toSlugId(t.name, t.id);
    const place = [t.locationName, t.city, t.state].filter(Boolean).join(', ');
    // O Google lê isto: torneio cancelado precisa sair como cancelado, não como agendado.
    const eventStatus =
      t.listingStatus === 'cancelled'
        ? 'https://schema.org/EventCancelled'
        : 'https://schema.org/EventScheduled';

    const jsonLd = {
      '@context': 'https://schema.org',
      '@type': 'SportsEvent',
      name: t.name,
      description: t.description ?? undefined,
      sport: sportLabel(t.sport),
      startDate: t.startAt?.toISOString(),
      endDate: t.endAt?.toISOString(),
      eventStatus,
      url: `https://nexago.com.br/torneios/${slug}`,
      location: place
        ? {
            '@type': 'Place',
            name: t.locationName ?? t.city ?? place,
            address: [t.locationAddress, t.city, t.state].filter(Boolean).join(', ') || place,
          }
        : undefined,
      organizer: { '@type': 'Organization', name: 'nexaGO', url: 'https://nexago.com.br' },
    };

    const script = document.createElement('script');
    script.type = 'application/ld+json';
    script.text = JSON.stringify(jsonLd);
    document.head.appendChild(script);
    this.destroyRef.onDestroy(() => script.remove());
  }
}
