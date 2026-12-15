import { ChangeDetectionStrategy, Component, computed, effect, input, signal } from '@angular/core';
import { NxPageLoadingComponent } from '../../shared/loading/nx-page-loading.component';
import type { OrganizerTournament } from '../data/tournament.model';
import { getTournament } from '../data/tournaments-repository';
import {
  REVIEWS_EMPTY_TEXT,
  aspectRows,
  collectingText,
  commentCards,
  distributionRows,
  formatRating,
  hasPublicNumbers,
  isLowRating,
  isReviewWindowOpen,
  notesLabel,
  responseRateLabel,
  responseRatePct,
  reviewAspectChips,
  reviewWindowLabel,
  reviewsCountLabel,
  reviewsEmptyState,
  type AnonymousReview,
  type CommentFilter,
  type TournamentReviewSummary,
} from '../data/tournament-reviews';
import { watchAnonymousReviews, watchTournamentReviewSummary } from '../data/tournament-reviews-repository';
import { OgCardComponent } from '../ui/card.component';
import { OgIconComponent } from '../ui/icon.component';
import { OgPageHeaderComponent } from '../ui/page-header.component';

type ReviewTournament = Pick<OrganizerTournament, 'name' | 'status' | 'endAt'>;
type View = 'loading' | 'failed' | 'notFound' | 'empty' | 'collecting' | 'full';

/** Avaliações dos atletas sobre o torneio — spec §4. Anônimas: nada aqui identifica o atleta.
 *  Resumo e comentários chegam ao vivo; os comentários só são pedidos com 3+ avaliações (a rule
 *  negaria antes disso). */
@Component({
  selector: 'og-avaliacoes-torneio',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgPageHeaderComponent, OgCardComponent, OgIconComponent, NxPageLoadingComponent],
  styleUrl: './avaliacoes-torneio.component.scss',
  template: `
    <og-page-header title="Avaliações" [subtitle]="headerSubtitle()" />

    <div class="og-content">
      @switch (view()) {
        @case ('loading') {
          <app-nx-page-loading title="Carregando avaliações…" />
        }
        @case ('failed') {
          <p class="og-rv-empty">Não foi possível carregar as avaliações. Recarregue a página.</p>
        }
        @case ('notFound') {
          <p class="og-rv-empty">Torneio não encontrado.</p>
        }
        @case ('empty') {
          <og-card kicker="Avaliação dos atletas">
            <p class="og-rv-collecting">{{ emptyText() }}</p>
          </og-card>
        }
        @case ('collecting') {
          <og-card kicker="Avaliação dos atletas" [title]="windowLabel()">
            <p class="og-rv-collecting">{{ collecting() }}</p>
          </og-card>
        }
        @case ('full') {
          <div class="og-rv">
            <section class="og-rv-kpis" aria-label="Resumo das avaliações">
              <og-card pad="sm" class="og-rv-kpi og-rv-kpi-score">
                <div class="og-rv-score">
                  <span class="og-kpi-label">Nota geral do evento</span>
                  <div class="og-rv-score-line">
                    <span class="og-rv-average">{{ average() }}</span>
                    <span class="og-rv-star" aria-hidden="true">★</span>
                    <span class="og-rv-of">de 5,0</span>
                  </div>
                </div>
                <div class="og-rv-score-side">
                  <span class="og-rv-window" [class.open]="windowOpen()">{{ windowLabel() }}</span>
                  <span class="og-rv-received">{{ receivedLabel() }}</span>
                </div>
              </og-card>

              <og-card pad="sm" class="og-rv-kpi">
                <div class="og-rv-kpi-head">
                  <span class="og-kpi-label">Taxa de resposta</span>
                  <span class="og-rv-kpi-num">{{ responsePctLabel() }}</span>
                </div>
                <div class="og-rv-track" aria-hidden="true"><span [style.width.%]="responsePct() ?? 0"></span></div>
                <div class="og-kpi-sub">{{ responseRate() }}</div>
              </og-card>

              <og-card pad="sm" class="og-rv-kpi">
                <div class="og-rv-kpi-head">
                  <span class="og-kpi-label">Mais fraco</span>
                  <og-icon class="og-rv-kpi-icon" name="alert" [size]="20" />
                </div>
                @if (weakest(); as w) {
                  <div>
                    <div class="og-rv-weak-name">{{ w.label }}</div>
                    <div class="og-kpi-sub">{{ rating(w.average) }} de média · {{ notes(w.count) }}</div>
                  </div>
                } @else {
                  <div class="og-kpi-sub">Nenhum aspecto recebeu nota.</div>
                }
              </og-card>
            </section>

            <div class="og-rv-grid">
              <og-card kicker="Distribuição" title="Notas gerais">
                <div class="og-rv-rows">
                  @for (row of distribution(); track row.stars) {
                    <div class="og-rv-dist" [class.low]="row.stars <= 2" [class.zero]="row.count === 0">
                      <span class="og-rv-dist-stars">{{ row.stars }}<span class="og-rv-star-sm" aria-hidden="true">★</span></span>
                      <span class="og-rv-dist-count">{{ countOf(row.count) }}</span>
                      <div class="og-rv-track" aria-hidden="true"><span [style.width.%]="row.pct"></span></div>
                      <span class="og-rv-dist-pct">{{ row.pct }}%</span>
                    </div>
                  }
                </div>
              </og-card>
              <og-card kicker="Aspectos" title="Do mais fraco ao mais forte">
                <div class="og-rv-rows">
                  @for (a of aspects(); track a.key) {
                    <div class="og-rv-aspect" [class.best]="a.best">
                      <span class="og-rv-aspect-name">{{ a.label }}</span>
                      <div class="og-rv-track" aria-hidden="true"><span [style.width.%]="a.pct"></span></div>
                      <span class="og-rv-aspect-val">
                        <strong>{{ rating(a.average) }}</strong>
                        <span>· {{ notes(a.count) }}</span>
                      </span>
                    </div>
                  } @empty {
                    <p class="og-rv-empty">Nenhum aspecto recebeu nota.</p>
                  }
                </div>
              </og-card>
            </div>

            <og-card kicker="Comentários anônimos" [title]="commentsTitle()" pad="0">
              <div card-action class="og-rv-filter" role="group" aria-label="Filtrar comentários">
                <button type="button" [class.active]="filter() === 'all'" [attr.aria-pressed]="filter() === 'all'" (click)="filter.set('all')">
                  Todos
                </button>
                <button type="button" [class.active]="filter() === 'low'" [attr.aria-pressed]="filter() === 'low'" (click)="filter.set('low')">
                  {{ lowFilterLabel() }}
                </button>
              </div>
              @if (reviewsFailed()) {
                <p class="og-rv-empty og-rv-empty-pad">Não foi possível carregar os comentários.</p>
              } @else if (reviewsLoading()) {
                <p class="og-rv-empty og-rv-empty-pad">Carregando comentários…</p>
              } @else {
                @for (r of comments(); track r.id) {
                  <article class="og-rv-comment" [class.low]="isLow(r.overall)">
                    <div class="og-rv-comment-head">
                      <span class="og-rv-comment-stars" role="img" [attr.aria-label]="r.overall + ' de 5 estrelas'">
                        @for (n of starSlots; track n) {
                          <span [class.on]="n <= r.overall" aria-hidden="true">★</span>
                        }
                      </span>
                      <span class="og-rv-chips">
                        @for (chip of chips(r); track chip.text) {
                          <span class="og-rv-chip" [class.low]="chip.low">{{ chip.text }}</span>
                        }
                      </span>
                    </div>
                    <p class="og-rv-comment-text">{{ r.comment }}</p>
                  </article>
                } @empty {
                  <p class="og-rv-empty og-rv-empty-pad">
                    {{ filter() === 'low' ? 'Nenhum comentário com 1 ou 2 estrelas.' : 'Nenhum atleta escreveu comentário.' }}
                  </p>
                }
              }
            </og-card>
          </div>
        }
      }
    </div>
  `,
})
export class AvaliacoesTorneioComponent {
  readonly id = input<string>('');

  /** Relógio da tela: decide se a janela está aberta e qual estado vazio mostrar. */
  protected readonly now = signal(new Date());
  protected readonly tournamentLoading = signal(true);
  protected readonly summaryLoading = signal(true);
  protected readonly summaryFailed = signal(false);
  protected readonly tournament = signal<ReviewTournament | null>(null);
  protected readonly summary = signal<TournamentReviewSummary | null>(null);
  protected readonly reviews = signal<AnonymousReview[]>([]);
  protected readonly reviewsFailed = signal(false);
  /** Até o primeiro snapshot, lista vazia não quer dizer "ninguém comentou". */
  protected readonly reviewsLoading = signal(false);
  protected readonly filter = signal<CommentFilter>('all');

  /** A rule só libera os comentários com 3+ avaliações; abaixo disso nem se pede. */
  private readonly canReadComments = computed(() => {
    const s = this.summary();
    return s != null && hasPublicNumbers(s);
  });

  protected readonly view = computed<View>(() => {
    if (this.summaryLoading() || this.tournamentLoading()) return 'loading';
    if (this.summaryFailed()) return 'failed';
    const s = this.summary();
    if (!s) return this.tournament() ? 'empty' : 'notFound';
    return hasPublicNumbers(s) ? 'full' : 'collecting';
  });

  protected readonly headerSubtitle = computed(() => this.tournament()?.name ?? this.summary()?.tournamentName ?? '');
  protected readonly emptyText = computed(() => {
    const t = this.tournament();
    return t ? REVIEWS_EMPTY_TEXT[reviewsEmptyState(t, this.now())] : '';
  });
  protected readonly collecting = computed(() => {
    const s = this.summary();
    return s ? collectingText(s) : '';
  });
  protected readonly windowOpen = computed(() => {
    const s = this.summary();
    return s != null && isReviewWindowOpen(s, this.now());
  });
  protected readonly windowLabel = computed(() => {
    const s = this.summary();
    return s ? reviewWindowLabel(s, this.now()) : '';
  });
  protected readonly average = computed(() => {
    const s = this.summary();
    return s?.average != null ? formatRating(s.average) : '—';
  });
  protected readonly receivedLabel = computed(() => {
    const n = this.summary()?.count ?? 0;
    return n === 1 ? '1 avaliação recebida' : `${n} avaliações recebidas`;
  });
  protected readonly responsePct = computed(() => {
    const s = this.summary();
    return s ? responseRatePct(s.count, s.eligibleCount) : null;
  });
  protected readonly responsePctLabel = computed(() => {
    const pct = this.responsePct();
    return pct == null ? '—' : `${pct}%`;
  });
  protected readonly responseRate = computed(() => {
    const s = this.summary();
    return s ? responseRateLabel(s) : '';
  });
  protected readonly distribution = computed(() => distributionRows(this.summary()?.distribution ?? null));
  protected readonly aspects = computed(() => aspectRows(this.summary()?.aspects ?? null));
  protected readonly weakest = computed(() => this.aspects()[0] ?? null);
  protected readonly comments = computed(() => commentCards(this.reviews(), this.filter()));
  /** Conta o que está na tela: com o filtro ligado, só os de 1–2★. */
  protected readonly commentsTitle = computed(() => {
    if (this.reviewsLoading()) return '';
    const n = this.comments().length;
    return n === 1 ? '1 comentário' : `${n} comentários`;
  });
  protected readonly lowFilterLabel = computed(() => {
    if (this.reviewsLoading() || this.reviewsFailed()) return 'Só 1–2★';
    return `Só 1–2★ (${commentCards(this.reviews(), 'low').length})`;
  });

  protected readonly starSlots = [1, 2, 3, 4, 5] as const;
  protected readonly countOf = reviewsCountLabel;
  protected readonly rating = formatRating;
  protected readonly notes = notesLabel;
  protected readonly isLow = isLowRating;
  protected readonly chips = reviewAspectChips;

  constructor() {
    effect((onCleanup) => {
      const tid = this.id();
      this.tournament.set(null);
      this.summary.set(null);
      this.summaryFailed.set(false);
      this.filter.set('all');
      this.now.set(new Date());
      if (!tid) {
        this.tournamentLoading.set(false);
        this.summaryLoading.set(false);
        return;
      }
      this.tournamentLoading.set(true);
      this.summaryLoading.set(true);
      let active = true;
      getTournament(tid)
        .then((t) => {
          if (active) this.tournament.set(t ? { name: t.name, status: t.status, endAt: t.endAt } : null);
        })
        // Sem o torneio a tela ainda mostra o resumo; sem os dois, "Torneio não encontrado".
        .catch(() => undefined)
        .finally(() => {
          if (active) this.tournamentLoading.set(false);
        });
      const stop = watchTournamentReviewSummary(
        tid,
        (s) => {
          this.summary.set(s);
          this.summaryFailed.set(false);
          this.summaryLoading.set(false);
        },
        () => {
          this.summaryFailed.set(true);
          this.summaryLoading.set(false);
        },
      );
      onCleanup(() => {
        active = false;
        stop();
      });
    });

    // Limpa no `onCleanup`, não no começo: trocar de torneio ou cair abaixo de 3 desmonta o
    // listener e zera a lista; sem listener aberto, nada é tocado.
    effect((onCleanup) => {
      const tid = this.id();
      if (!tid || !this.canReadComments()) return;
      this.reviewsLoading.set(true);
      const stop = watchAnonymousReviews(
        tid,
        (list) => {
          this.reviews.set(list);
          this.reviewsFailed.set(false);
          this.reviewsLoading.set(false);
        },
        () => {
          this.reviewsFailed.set(true);
          this.reviewsLoading.set(false);
        },
      );
      onCleanup(() => {
        stop();
        this.reviews.set([]);
        this.reviewsFailed.set(false);
        this.reviewsLoading.set(false);
      });
    });
  }
}
