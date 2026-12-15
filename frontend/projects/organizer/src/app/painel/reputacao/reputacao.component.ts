import { ChangeDetectionStrategy, Component, computed, effect, inject, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { AuthService } from '../../auth/auth.service';
import { NxPageLoadingComponent } from '../../shared/loading/nx-page-loading.component';
import {
  MIN_PUBLIC_REVIEWS,
  aspectBasisLabel,
  aspectRows,
  formatRating,
  notesLabel,
  reputationRows,
  reputationTotals,
  type OrganizerReputation,
  type TournamentReviewSummary,
} from '../data/tournament-reviews';
import { watchOrganizerReputation, watchOrganizerReviewSummaries } from '../data/tournament-reviews-repository';
import { OgCardComponent } from '../ui/card.component';
import { OgIconComponent } from '../ui/icon.component';
import { OgPageHeaderComponent } from '../ui/page-header.component';
import { OgPillComponent } from '../ui/pill.component';

/** Reputação do organizador — spec §4. Soma de `organizerReputation/{uid}` mais a tabela por
 *  torneio de `tournamentReviewSummaries where organizerId == uid`. Só os torneios de que ele
 *  é dono: a reputação é de quem organiza, não de quem ajuda. */
@Component({
  selector: 'og-reputacao',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [RouterLink, OgPageHeaderComponent, OgCardComponent, OgIconComponent, OgPillComponent, NxPageLoadingComponent],
  styleUrl: './reputacao.component.scss',
  template: `
    <og-page-header title="Reputação" subtitle="Como os atletas avaliam os seus torneios" />

    <div class="og-content og-rep">
      @if (failed()) {
        <p class="og-rep-empty">Não foi possível carregar a reputação. Recarregue a página.</p>
      } @else if (loading()) {
        <app-nx-page-loading title="Carregando reputação…" />
      } @else {
        <section class="og-rep-kpis" aria-label="Resumo da reputação">
          <og-card pad="sm" class="og-rep-kpi">
            <div class="og-rep-kpi-head">
              <span class="og-kpi-label">Média geral</span>
              <span class="og-rep-kpi-star" aria-hidden="true">★</span>
            </div>
            <div>
              <div class="og-rep-kpi-main">
                <span class="og-kpi-value">{{ average() }}</span>
                @if (hasAverage()) {
                  <span class="og-rep-kpi-of">de 5,0</span>
                }
              </div>
              <div class="og-kpi-sub">{{ averageSub() }}</div>
            </div>
          </og-card>
          <og-card pad="sm" class="og-rep-kpi">
            <div class="og-rep-kpi-head">
              <span class="og-kpi-label">Avaliações</span>
              <og-icon class="og-rep-kpi-icon green" name="review" [size]="20" />
            </div>
            <div>
              <div class="og-kpi-value">{{ reputation()?.reviewsCount ?? 0 }}</div>
              @if (eligibleSub(); as sub) {
                <div class="og-kpi-sub">{{ sub }}</div>
              }
            </div>
          </og-card>
          <og-card pad="sm" class="og-rep-kpi">
            <div class="og-rep-kpi-head">
              <span class="og-kpi-label">Torneios avaliados</span>
              <og-icon class="og-rep-kpi-icon orange" name="trophy" [size]="20" />
            </div>
            <div>
              <div class="og-kpi-value">{{ reputation()?.tournamentsRated ?? 0 }}</div>
              @if (responseSub(); as sub) {
                <div class="og-kpi-sub green">{{ sub }}</div>
              }
            </div>
          </og-card>
        </section>

        @if (aspects().length) {
          <og-card kicker="Aspectos" title="Somando todos os torneios" pad="0">
            <og-pill card-action tone="dim" class="og-rep-scale">Escala 0 a 5,0</og-pill>
            <div class="og-rep-aspects">
              @for (a of aspects(); track a.key) {
                <div class="og-rep-aspect" [class.best]="a.best">
                  <div class="og-rep-aspect-name">
                    <span class="og-rep-aspect-label">{{ a.label }}</span>
                    @if (a.weakest) {
                      <og-pill>Menor nota</og-pill>
                    } @else if (a.best) {
                      <og-pill tone="green">Destaque</og-pill>
                    }
                  </div>
                  <div class="og-rep-track" aria-hidden="true"><span [style.width.%]="a.pct"></span></div>
                  <div class="og-rep-aspect-val">
                    <strong>{{ rating(a.average) }}</strong>
                    <span>· {{ notes(a.count) }}</span>
                  </div>
                </div>
              }
            </div>
          </og-card>
        }

        <og-card kicker="Por torneio" title="Avaliações de cada evento" pad="0">
          <div class="og-rep-table">
            <div class="og-rep-head">
              <span>Torneio</span>
              <span class="c-date">Data</span>
              <span>Média</span>
              <span>Avaliações</span>
              <span class="c-resp">Resposta</span>
              <span class="c-weak">Mais fraco</span>
            </div>
            @for (row of rows(); track row.tournamentId) {
              <a class="og-rep-row" [routerLink]="['/painel/eventos', row.tournamentId, 'avaliacoes']">
                <span class="og-rep-name">
                  <span class="og-rep-title">{{ row.name }}</span>
                  <span class="og-rep-meta">{{ row.date }} · {{ row.response }} · {{ row.weakest }}</span>
                </span>
                <span class="c-date og-rep-date">{{ row.date }}</span>
                <span class="og-rep-avg-cell" [class.best]="row.best">
                  <span class="og-rep-avg">{{ row.average }}</span>
                  @if (row.average !== '—') {
                    <span class="og-rep-avg-star" aria-hidden="true">★</span>
                  }
                </span>
                <span>{{ row.reviews }}</span>
                <span class="c-resp og-rep-mute">{{ row.response }}</span>
                <span class="c-weak">
                  @if (row.weakest !== '—') {
                    <span class="og-rep-weak-chip">{{ row.weakest }}</span>
                  } @else {
                    —
                  }
                </span>
              </a>
            } @empty {
              <p class="og-rep-empty og-rep-empty-pad">Nenhum torneio seu passou pela avaliação dos atletas ainda.</p>
            }
          </div>
        </og-card>
      }
    </div>
  `,
})
export class ReputacaoComponent {
  private readonly auth = inject(AuthService);

  protected readonly rating = formatRating;
  protected readonly notes = notesLabel;
  protected readonly reputationReady = signal(false);
  protected readonly summariesReady = signal(false);
  protected readonly failed = signal(false);
  protected readonly reputation = signal<OrganizerReputation | null>(null);
  protected readonly summaries = signal<TournamentReviewSummary[]>([]);

  protected readonly loading = computed(() => !this.reputationReady() || !this.summariesReady());
  protected readonly hasAverage = computed(() => {
    const r = this.reputation();
    return r != null && r.reviewsCount >= MIN_PUBLIC_REVIEWS && r.average != null;
  });
  protected readonly average = computed(() => {
    const r = this.reputation();
    return this.hasAverage() && r?.average != null ? formatRating(r.average) : '—';
  });
  protected readonly averageSub = computed(() =>
    this.hasAverage()
      ? aspectBasisLabel(this.reputation()?.aspects ?? null)
      : `As notas aparecem a partir de ${MIN_PUBLIC_REVIEWS} avaliações.`,
  );
  private readonly totals = computed(() => reputationTotals(this.summaries()));
  protected readonly eligibleSub = computed(() => {
    const n = this.totals().eligible;
    return n > 0 ? `De ${n} ${n === 1 ? 'atleta participante' : 'atletas participantes'}` : '';
  });
  protected readonly responseSub = computed(() => {
    const pct = this.totals().responsePct;
    return pct != null ? `${pct}% de taxa média de resposta` : '';
  });
  protected readonly aspects = computed(() => (this.hasAverage() ? aspectRows(this.reputation()?.aspects ?? null) : []));
  protected readonly rows = computed(() => reputationRows(this.summaries()));

  constructor() {
    effect((onCleanup) => {
      const uid = this.auth.user()?.uid ?? '';
      // O `painel` já exige login; sem usuário (só nos specs) não há o que ouvir.
      if (!uid) return;
      this.reputationReady.set(false);
      this.summariesReady.set(false);
      this.failed.set(false);
      const fail = () => this.failed.set(true);
      const stopReputation = watchOrganizerReputation(
        uid,
        (r) => {
          this.reputation.set(r);
          this.reputationReady.set(true);
        },
        fail,
      );
      const stopSummaries = watchOrganizerReviewSummaries(
        uid,
        (list) => {
          this.summaries.set(list);
          this.summariesReady.set(true);
        },
        fail,
      );
      onCleanup(() => {
        stopReputation();
        stopSummaries();
      });
    });
  }
}
