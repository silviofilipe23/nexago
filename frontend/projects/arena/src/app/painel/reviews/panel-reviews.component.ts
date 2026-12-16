import { ChangeDetectionStrategy, Component, DestroyRef, computed, effect, inject, signal } from '@angular/core';
import { AuthService } from '../../auth/auth.service';
import { resolveAthleteProfile, type AthleteProfileSummary } from '../bookings/bookings-repository';
import { ArenaAccessService } from '../data/arena-access.service';
import { ArenaContextService } from '../data/arena-context.service';
import { arenaFirestore } from '../data/firestore';
import { HomeKpiCardComponent } from '../home/home-kpi-card.component';
import { pluralize } from '../home/home.model';
import { IconComponent } from '../ui/icon.component';
import { PageHeaderComponent } from '../ui/page-header.component';
import { PanelShellComponent } from '../ui/panel-shell.component';
import { computeReviewMetrics, formatRating, ratingTone, type ArenaReview } from './arena-review.model';
import { ReviewCardComponent } from './review-card.component';
import { replyToReview, updateReviewReply, watchReviewsForArena } from './reviews-repository';

type ReviewFilter = 'todas' | 'pendentes' | 'respondidas' | 'negativas';

const FILTERS: { key: ReviewFilter; label: string }[] = [
  { key: 'pendentes', label: 'Pendentes' },
  { key: 'respondidas', label: 'Respondidas' },
  { key: 'negativas', label: 'Negativas (≤2★)' },
  { key: 'todas', label: 'Todas' },
];

const EMPTY_TEXT: Record<ReviewFilter, string> = {
  pendentes: 'Tudo respondido. Novas avaliações aparecem aqui.',
  respondidas: 'Nenhuma avaliação respondida ainda.',
  negativas: 'Nenhuma avaliação com nota 1 ou 2.',
  todas: 'Quando os atletas avaliarem a arena, as avaliações aparecem aqui.',
};

/** Tela Avaliações: reputação real de `arena_reviews` (nota, comentário e opções marcadas por
 *  reserva concluída), com resposta do gestor — espelha `ArenaReviewsManagementPage` (Flutter).
 *  Layout (dez/2026): KPIs do Início, cada avaliação em card com estrelas, status, destaques
 *  em chips e resposta inline. */
@Component({
  selector: 'ar-panel-reviews',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [PanelShellComponent, PageHeaderComponent, HomeKpiCardComponent, ReviewCardComponent, IconComponent],
  template: `
    <ar-panel-shell>
      <ar-page-header size="lg" title="Avaliações" [subtitle]="headerSubtitle()">
        @if (metrics().totalReviews > 0) {
          <span class="header-pill" [class]="'tone-' + averageTone()">
            <ar-icon name="star" [size]="13" [filled]="true" />
            Nota média {{ formatRating(metrics().averageRating) }}
          </span>
        }
      </ar-page-header>

      <div class="body">
        <div class="content">
          @if (arenaNotFound()) {
            <p class="state-text">Nenhuma arena vinculada à sua conta ainda. Fale com o suporte para concluir o cadastro.</p>
          } @else if (arenaLoading() || loading()) {
            <p class="state-text">Carregando avaliações…</p>
          } @else {
            <section class="kpi-row" aria-label="Indicadores de reputação">
              <ar-home-kpi-card
                label="Nota média"
                icon="star"
                iconTone="orange"
                [iconFilled]="true"
                [value]="metrics().totalReviews > 0 ? formatRating(metrics().averageRating) : '—'"
                valueSuffix="/ 5"
              />
              <ar-home-kpi-card
                label="Avaliações"
                icon="message"
                [value]="'' + metrics().totalReviews"
                [noteSuffix]="withComment() + ' com comentário'"
              />
              <ar-home-kpi-card
                label="Respondidas"
                icon="check-circle"
                iconTone="green"
                [value]="repliedPercentLabel()"
                [noteSuffix]="metrics().repliedReviews + ' de ' + metrics().totalReviews"
              />
              <ar-home-kpi-card
                label="Negativas pendentes"
                icon="alert-triangle"
                [iconTone]="metrics().negativePendingCount > 0 ? 'red' : 'muted'"
                [valueTone]="metrics().negativePendingCount > 0 ? 'red' : 'muted'"
                [value]="'' + metrics().negativePendingCount"
                [note]="metrics().negativePendingCount > 0 ? 'responda primeiro' : ''"
                noteTone="red"
                [noteSuffix]="metrics().negativePendingCount > 0 ? '' : 'nada pendente'"
              />
            </section>

            <section class="list-card" aria-label="Lista de avaliações">
              <div class="list-head">
                <div class="list-titles">
                  <span class="kicker">{{ listKicker() }}</span>
                  <h2>Avaliações dos atletas</h2>
                </div>
                <div class="filter-tabs" role="tablist" aria-label="Filtrar avaliações">
                  @for (f of filters; track f.key) {
                    <button
                      type="button"
                      role="tab"
                      class="filter-tab"
                      [class.active]="filter() === f.key"
                      [attr.aria-selected]="filter() === f.key"
                      (click)="filter.set(f.key)"
                    >
                      {{ f.label }}
                    </button>
                  }
                </div>
              </div>

              @if (filteredReviews().length === 0) {
                <div class="empty">
                  <div class="empty-icon"><ar-icon name="star" [size]="20" /></div>
                  <p class="empty-title">Nenhuma avaliação neste filtro</p>
                  <p class="empty-sub">{{ emptyText[filter()] }}</p>
                </div>
              } @else {
                <div class="review-list">
                  @for (r of filteredReviews(); track r.id) {
                    <ar-review-card
                      [review]="r"
                      [athleteName]="athleteName(r.userId)"
                      [photoUrl]="athletePhoto(r.userId)"
                      [readOnly]="readOnly()"
                      [editing]="replyingId() === r.id"
                      [draft]="replyDraft()"
                      [sending]="sendingReply()"
                      [error]="replyingId() === r.id ? replyError() : null"
                      (startReply)="startReply(r, $event)"
                      (cancel)="cancelReply()"
                      (draftChange)="replyDraft.set($event)"
                      (send)="sendReply(r)"
                    />
                  }
                </div>
              }
            </section>
          }
        </div>
      </div>
    </ar-panel-shell>
  `,
  styles: `
    @use 'breakpoints' as ar;

    .header-pill {
      display: inline-flex;
      align-items: center;
      gap: 6px;
      padding: 6px 12px;
      border-radius: var(--nx-r-pill);
      border: 1px solid transparent;
      font-size: 12px;
      font-weight: 600;
      line-height: 16px;
      font-variant-numeric: tabular-nums;
      white-space: nowrap;
    }

    .header-pill ar-icon {
      display: inline-flex;
    }

    .header-pill.tone-green {
      background: rgba(43, 209, 126, 0.12);
      border-color: rgba(43, 209, 126, 0.3);
      color: var(--nx-win);
    }

    .header-pill.tone-yellow {
      background: rgba(244, 197, 67, 0.12);
      border-color: rgba(244, 197, 67, 0.3);
      color: var(--nx-pending);
    }

    .header-pill.tone-red {
      background: rgba(255, 59, 48, 0.12);
      border-color: rgba(255, 59, 48, 0.3);
      color: var(--nx-live);
    }

    .body {
      flex: 1;
      min-height: 0;
      overflow: auto;
    }

    .content {
      padding: 24px;
      box-sizing: border-box;
      display: flex;
      flex-direction: column;
      gap: 24px;
    }

    .state-text {
      margin: 0;
      font-size: 13.5px;
      color: var(--nx-text-mute);
    }

    .kpi-row {
      display: grid;
      grid-template-columns: repeat(4, minmax(0, 1fr));
      gap: 16px;
      align-items: stretch;
    }

    .list-card {
      background: var(--nx-surface-0);
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-4);
      overflow: hidden;
    }

    .list-head {
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      justify-content: space-between;
      gap: 12px 16px;
      padding: 16px 24px;
      border-bottom: 1px solid var(--nx-line);
    }

    .list-titles {
      display: flex;
      flex-direction: column;
      gap: 4px;
      min-width: 0;
    }

    .kicker {
      font-family: var(--nx-font-mono);
      font-size: 11px;
      font-weight: 600;
      line-height: 14px;
      letter-spacing: 0.1em;
      text-transform: uppercase;
      font-variant-numeric: tabular-nums;
      color: var(--nx-text-dim);
    }

    h2 {
      margin: 0;
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 18px;
      line-height: 24px;
      color: var(--nx-text);
    }

    .filter-tabs {
      display: inline-flex;
      flex-wrap: wrap;
      align-items: center;
      gap: 4px;
      padding: 4px;
      border-radius: var(--nx-r-pill);
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line);
    }

    .filter-tab {
      padding: 4px 14px;
      min-height: 28px;
      border: none;
      border-radius: var(--nx-r-pill);
      background: transparent;
      font-family: var(--nx-font-display);
      font-size: 12px;
      font-weight: 600;
      color: var(--nx-text-mute);
      cursor: pointer;
      white-space: nowrap;
      transition:
        background var(--nx-d-fast) var(--nx-ease-out),
        color var(--nx-d-fast) var(--nx-ease-out);
    }

    .filter-tab:hover {
      color: var(--nx-text);
    }

    .filter-tab.active {
      background: var(--nx-orange-500);
      color: var(--nx-text-on-orange);
    }

    .filter-tab:focus-visible {
      outline: 2px solid var(--nx-orange-500);
      outline-offset: 2px;
    }

    .review-list {
      display: flex;
      flex-direction: column;
      gap: 16px;
      padding: 24px;
    }

    .empty {
      display: flex;
      flex-direction: column;
      align-items: center;
      gap: 8px;
      padding: 32px 24px;
      text-align: center;
    }

    .empty-icon {
      width: 44px;
      height: 44px;
      display: grid;
      place-items: center;
      border-radius: 50%;
      background: var(--nx-surface-1);
      color: var(--nx-text-dim);
    }

    .empty-title {
      margin: 0;
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 15px;
      color: var(--nx-text);
    }

    .empty-sub {
      margin: 0;
      font-size: 13px;
      color: var(--nx-text-dim);
    }

    @include ar.below(lg) {
      .kpi-row {
        grid-template-columns: repeat(2, minmax(0, 1fr));
      }
    }

    @include ar.below(sm) {
      .content {
        padding: 16px var(--ar-pad-page-x) 24px;
        gap: 16px;
      }

      .kpi-row {
        gap: 10px;
      }

      .list-head {
        padding: 14px var(--ar-pad-page-x);
      }

      /* 4 abas em 343px: grade 2x2 em vez de 3 + 1 quebrado. */
      .filter-tabs {
        width: 100%;
        box-sizing: border-box;
        display: grid;
        grid-template-columns: repeat(2, minmax(0, 1fr));
        border-radius: var(--nx-r-3);
      }

      .filter-tab {
        flex: 1;
        min-height: 36px;
        padding: 4px 8px;
      }

      .review-list {
        padding: 12px;
        gap: 12px;
      }
    }
  `,
})
export class PanelReviewsComponent {
  private readonly auth = inject(AuthService);
  private readonly arenaContext = inject(ArenaContextService);
  private readonly access = inject(ArenaAccessService);

  /** Cargo com leitura mas sem escrita em `comunidade` (recepção e financeiro): responder
   *  ou editar resposta fica indisponível — a lista de avaliações segue visível. */
  protected readonly readOnly = computed(() => !this.access.canWrite('comunidade'));

  protected readonly filters = FILTERS;
  protected readonly emptyText = EMPTY_TEXT;
  protected readonly formatRating = formatRating;
  protected readonly pluralize = pluralize;

  protected readonly arenaLoading = computed(() => this.arenaContext.loading());
  protected readonly arenaNotFound = computed(() => this.arenaContext.notFound());

  protected readonly loading = signal(true);
  protected readonly reviews = signal<ArenaReview[]>([]);
  protected readonly athletes = signal<Record<string, AthleteProfileSummary>>({});
  protected readonly filter = signal<ReviewFilter>('pendentes');

  protected readonly replyingId = signal<string | null>(null);
  protected readonly replyDraft = signal('');
  protected readonly replyError = signal<string | null>(null);
  protected readonly sendingReply = signal(false);

  private unsubscribeReviews: (() => void) | null = null;

  protected readonly metrics = computed(() => computeReviewMetrics(this.reviews()));
  protected readonly averageTone = computed(() => ratingTone(this.metrics().averageRating));
  protected readonly withComment = computed(() => this.reviews().filter((r) => r.comment || r.tags.length > 0).length);
  protected readonly repliedPercentLabel = computed(() =>
    this.metrics().totalReviews > 0 ? `${Math.round(this.metrics().repliedPercent)}%` : '—',
  );

  protected readonly filteredReviews = computed(() => {
    const list = this.reviews();
    switch (this.filter()) {
      case 'pendentes':
        return list.filter((r) => r.reply == null);
      case 'respondidas':
        return list.filter((r) => r.reply != null);
      case 'negativas':
        return list.filter((r) => r.rating <= 2);
      default:
        return list;
    }
  });

  protected readonly listKicker = computed(() => pluralize(this.filteredReviews().length, 'registro', 'registros'));
  protected readonly headerSubtitle = computed(() => `${this.arenaContext.arenaName() ?? 'Arena'} · reputação e resposta a avaliações`);

  constructor() {
    inject(DestroyRef).onDestroy(() => this.unsubscribeReviews?.());
    effect(() => {
      const arenaId = this.arenaContext.arenaId();
      this.unsubscribeReviews?.();
      this.unsubscribeReviews = null;
      if (!arenaId) return;

      this.loading.set(true);
      const db = arenaFirestore();
      this.unsubscribeReviews = watchReviewsForArena(db, arenaId, (list) => {
        this.reviews.set(list);
        this.loading.set(false);
        this.resolveMissingAthletes(list);
      });
    });
  }

  private resolveMissingAthletes(list: ArenaReview[]): void {
    const known = this.athletes();
    const missing = new Set(list.map((r) => r.userId).filter((id) => id && !(id in known)));
    if (missing.size === 0) return;
    const db = arenaFirestore();
    for (const userId of missing) {
      void resolveAthleteProfile(db, userId).then((profile) => {
        this.athletes.update((current) => ({ ...current, [userId]: profile }));
      });
    }
  }

  protected athleteName(userId: string): string {
    return this.athletes()[userId]?.name ?? 'Carregando…';
  }

  protected athletePhoto(userId: string): string | null {
    return this.athletes()[userId]?.photoUrl ?? null;
  }

  protected startReply(review: ArenaReview, isEdit: boolean): void {
    if (this.readOnly()) return;
    this.replyingId.set(review.id);
    this.replyDraft.set(isEdit ? (review.reply?.message ?? '') : '');
    this.replyError.set(null);
  }

  protected cancelReply(): void {
    this.replyingId.set(null);
    this.replyDraft.set('');
    this.replyError.set(null);
  }

  protected async sendReply(review: ArenaReview): Promise<void> {
    const arenaId = this.arenaContext.arenaId();
    const uid = this.auth.user()?.uid;
    if (!arenaId || !uid || this.readOnly() || this.sendingReply()) return;

    this.sendingReply.set(true);
    this.replyError.set(null);
    try {
      const db = arenaFirestore();
      if (review.reply) {
        await updateReviewReply(db, review.id, arenaId, uid, this.replyDraft());
      } else {
        await replyToReview(db, review.id, arenaId, uid, this.replyDraft());
      }
      this.cancelReply();
    } catch (err) {
      this.replyError.set(err instanceof Error ? err.message : 'Não foi possível enviar a resposta.');
    } finally {
      this.sendingReply.set(false);
    }
  }
}
