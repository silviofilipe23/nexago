import { ChangeDetectionStrategy, Component, DestroyRef, computed, effect, inject, signal } from '@angular/core';
import type { Unsubscribe } from 'firebase/firestore';
import { environment } from '../../../environments/environment';
import { AuthService } from '../../auth/auth.service';
import { ArenaAccessService } from '../data/arena-access.service';
import { ArenaContextService } from '../data/arena-context.service';
import { arenaFirestore } from '../data/firestore';
import { bookingIsActive, dateKeyOf, type ArenaBooking } from '../bookings/arena-booking.model';
import { resolveAthleteLabel, watchBookingsForArenaInRange } from '../bookings/bookings-repository';
import { recentBookingsRange } from '../bookings/bookings-window';
import { fetchCourtsList } from '../courts/courts-repository';
import { computeReviewMetrics, formatRating, formatRelativeDate, type ArenaReview } from '../reviews/arena-review.model';
import { watchReviewsForArena } from '../reviews/reviews-repository';
import type { ArenaTournament } from '../tournaments/tournament.model';
import { fetchArenaTournaments } from '../tournaments/tournaments-repository';
import { IconComponent } from '../ui/icon.component';
import { initialsOf } from '../ui/initials';
import { PageHeaderComponent } from '../ui/page-header.component';
import { PanelShellComponent } from '../ui/panel-shell.component';
import { HomeKpiCardComponent, type HomeKpiTone } from './home-kpi-card.component';
import { HomePerformanceCardComponent, type HomeChartTab } from './home-performance-card.component';
import { HomeReservationsCardComponent } from './home-reservations-card.component';
import { HomeSideCardsComponent } from './home-side-cards.component';
import {
  countActiveForDay,
  dateKeyDaysAgo,
  formatBRL,
  greetingFor,
  pluralize,
  reservationStatusOf,
  sumAmountForDay,
  weekdayShortLabel,
  type ReservationRow,
  type ReviewRow,
} from './home.model';

const TOURNAMENTS_PREVIEW = 3;
const REVIEWS_PREVIEW = 3;

/** Tela Início do painel: KPIs, gráfico, reservas do dia, torneios e avaliações — tudo real,
 *  derivado de `arenaBookings`/`arena_reviews`/`tournaments` (já reais em outras telas). Sem
 *  "Ocupação" (chart tab + KPI + card "Ocupação por quadra" do protótipo): calcular % de
 *  ocupação de verdade exige saber o horário de funcionamento/slots totais por quadra, que ainda
 *  não temos modelado em lugar nenhum — deixado de fora até isso existir, não é fabricação.
 *  Layout (dez/2026): grade 8 + 4 na largura toda do painel, KPIs com valor grande e ícone colorido. */
@Component({
  selector: 'ar-panel-home',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [
    PanelShellComponent,
    PageHeaderComponent,
    IconComponent,
    HomeKpiCardComponent,
    HomePerformanceCardComponent,
    HomeReservationsCardComponent,
    HomeSideCardsComponent,
  ],
  template: `
    <ar-panel-shell>
      <ar-page-header size="lg" [title]="greetingTitle()" [subtitle]="subtitleLabel()">
        <div class="header-actions">
          <div class="search-box">
            <ar-icon name="search" [size]="16" />
            <span>Buscar...</span>
            <kbd>⌘K</kbd>
          </div>
          <button type="button" class="bell-btn" aria-label="Notificações">
            <ar-icon name="bell" [size]="18" />
          </button>
          <div class="avatar" aria-hidden="true">{{ initials() }}</div>
        </div>
      </ar-page-header>

      <div class="body">
        <div class="content">
          @if (arenaNotFound()) {
            <p class="state-text">Nenhuma arena vinculada à sua conta ainda.</p>
          } @else if (arenaLoading() || loading()) {
            <p class="state-text">Carregando…</p>
          } @else {
            <section class="kpi-row" aria-label="Indicadores do dia">
              @if (showsRevenue()) {
                <ar-home-kpi-card
                  label="Faturamento hoje"
                  icon="cash"
                  iconTone="green"
                  [value]="formatBRL(faturamentoHoje())"
                  [note]="faturamentoDeltaLabel()"
                  [noteTone]="faturamentoDeltaTone()"
                  [noteSuffix]="faturamentoDeltaLabel() ? 'vs semana anterior' : 'Sem base na semana anterior'"
                />
              }
              <ar-home-kpi-card
                label="Reservas hoje"
                icon="calendar"
                iconTone="orange"
                [value]="'' + todaysRentals().length"
                [note]="pendingTodayCount() + (pendingTodayCount() === 1 ? ' pendente' : ' pendentes')"
                [noteTone]="pendingTodayCount() > 0 ? 'orange' : 'muted'"
              />
              <ar-home-kpi-card
                label="Torneios ativos"
                icon="trophy"
                [value]="'' + activeTournaments().length"
                [noteSuffix]="pluralize(activeTournamentsEnrolled(), 'inscrito', 'inscritos')"
              />
              <ar-home-kpi-card
                label="Avaliação média"
                icon="star"
                iconTone="orange"
                [iconFilled]="true"
                [value]="averageRatingLabel()"
                [noteSuffix]="reviewMetrics().totalReviews > 0 ? pluralize(reviewMetrics().totalReviews, 'avaliação', 'avaliações') : 'Nenhuma avaliação ainda'"
              />
            </section>

            <div class="main-grid">
              <div class="col-left">
                <ar-home-performance-card
                  [tabs]="chartTabs()"
                  [active]="chartTab()"
                  [values]="activeChartData()"
                  [labels]="chartDays()"
                  (tabChange)="chartTab.set($event)"
                />
                <ar-home-reservations-card [rows]="reservationRows()" [count]="todaysRentals().length" />
              </div>

              <ar-home-side-cards
                class="col-right"
                [tournaments]="activeTournamentsPreview()"
                [reviews]="reviewRows()"
                [reviewCount]="reviewMetrics().totalReviews"
                [averageLabel]="averageRatingLabel()"
              />
            </div>
          }
        </div>
      </div>
    </ar-panel-shell>
  `,
  styles: `
    @use 'breakpoints' as ar;

    .header-actions {
      display: flex;
      align-items: center;
      gap: 12px;
    }

    .search-box {
      width: 256px;
      height: 44px;
      box-sizing: border-box;
      padding: 0 12px;
      display: flex;
      align-items: center;
      gap: 8px;
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-2);
      color: var(--nx-text-dim);
    }

    .search-box span {
      flex: 1;
      font-size: 14px;
    }

    kbd {
      flex: none;
      padding: 2px 6px;
      background: var(--nx-surface-0);
      border: 1px solid var(--nx-line);
      border-radius: 6px;
      font-family: var(--nx-font-mono);
      font-size: 11px;
      font-weight: 600;
      color: var(--nx-text-dim);
    }

    .bell-btn {
      width: 44px;
      height: 44px;
      display: grid;
      place-items: center;
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-2);
      color: var(--nx-text);
      cursor: pointer;
      transition: background var(--nx-d-fast) ease-out;
    }

    .bell-btn:hover {
      background: var(--nx-surface-2);
    }

    .avatar {
      width: 44px;
      height: 44px;
      flex: none;
      box-sizing: border-box;
      border-radius: 50%;
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-orange-500);
      display: grid;
      place-items: center;
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 12px;
      color: var(--nx-orange-400);
    }

    /* Topbar do shell já traz nome + avatar; ⌘K não existe no touch. */
    @include ar.below(md) {
      .header-actions {
        width: 100%;
        justify-content: flex-end;
      }

      .search-box,
      .avatar {
        display: none;
      }
    }

    .body {
      flex: 1;
      min-height: 0;
      overflow: auto;
    }

    /* Largura toda da área do painel, igual à tela Reservas. */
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
      /* 4 colunas iguais, ou 3 quando o papel não vê faturamento. */
      display: grid;
      grid-auto-flow: column;
      grid-auto-columns: minmax(0, 1fr);
      gap: 16px;
    }

    .main-grid {
      display: grid;
      grid-template-columns: minmax(0, 8fr) minmax(0, 4fr);
      gap: 24px;
      align-items: start;
    }

    .col-left {
      display: flex;
      flex-direction: column;
      gap: 24px;
      min-width: 0;
    }

    /* Abaixo de lg o shell rola a página inteira (topbar no lugar da sidebar). */
    @include ar.below(lg) {
      .body {
        flex: none;
        overflow: visible;
      }

      .main-grid {
        grid-template-columns: minmax(0, 1fr);
      }
    }

    @include ar.below(md) {
      .kpi-row {
        grid-auto-flow: row;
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

      .col-left {
        gap: 16px;
      }
    }
  `,
})
export class PanelHomeComponent {
  private readonly auth = inject(AuthService);
  private readonly arenaContext = inject(ArenaContextService);
  private readonly access = inject(ArenaAccessService);
  private readonly destroyRef = inject(DestroyRef);

  private unsubscribeBookings: Unsubscribe | null = null;
  private unsubscribeReviews: Unsubscribe | null = null;

  protected readonly showsRevenue = computed(() => this.access.canRead('financeiro'));
  protected readonly chartTabs = computed<HomeChartTab[]>(() =>
    this.showsRevenue() ? ['Faturamento', 'Reservas'] : ['Reservas'],
  );
  protected readonly chartTab = signal<HomeChartTab>('Faturamento');

  protected readonly formatBRL = formatBRL;
  protected readonly pluralize = pluralize;

  protected readonly arenaLoading = computed(() => this.arenaContext.loading());
  protected readonly arenaNotFound = computed(() => this.arenaContext.notFound());

  protected readonly loading = signal(true);
  protected readonly bookings = signal<ArenaBooking[]>([]);
  protected readonly reviews = signal<ArenaReview[]>([]);
  protected readonly tournaments = signal<ArenaTournament[]>([]);
  protected readonly courtSportById = signal<Map<string, string>>(new Map());
  protected readonly athleteNames = signal<Map<string, string>>(new Map());

  private readonly todayKey = computed(() => dateKeyOf(new Date()));
  private readonly last7DateKeys = computed(() => Array.from({ length: 7 }, (_, i) => dateKeyDaysAgo(6 - i)));

  protected readonly chartDays = computed(() => this.last7DateKeys().map(weekdayShortLabel));
  private readonly revenueByDay = computed(() => this.last7DateKeys().map((key) => sumAmountForDay(this.bookings(), key)));
  private readonly countByDay = computed(() => this.last7DateKeys().map((key) => countActiveForDay(this.bookings(), key)));
  protected readonly activeChartData = computed(() => (this.chartTab() === 'Faturamento' ? this.revenueByDay() : this.countByDay()));

  protected readonly todaysBookings = computed(() => this.bookings().filter((b) => b.dateKey === this.todayKey() && bookingIsActive(b)));
  /** Aula ocupa a quadra mas não é aluguel — fica na lista do dia, fora da contagem de reservas. */
  protected readonly todaysRentals = computed(() => this.todaysBookings().filter((b) => b.classSessionId == null));
  protected readonly pendingTodayCount = computed(() => this.todaysRentals().filter((b) => b.attendanceStatus === 'pending').length);

  protected readonly reservationRows = computed<ReservationRow[]>(() => {
    const names = this.athleteNames();
    const courts = this.courtSportById();
    return this.todaysBookings()
      .slice()
      .sort((a, b) => a.startTime.localeCompare(b.startTime))
      .map((b) => ({
        id: b.id,
        time: b.startTime,
        court: b.courtName,
        client: b.customerName ?? names.get(b.athleteId) ?? 'Cliente',
        // Esporte escolhido na reserva; reserva sem (antiga, manual, aula) mostra o da quadra.
        sport: b.sportLabel ?? courts.get(b.courtId) ?? 'Esporte',
        status: reservationStatusOf(b),
      }));
  });

  protected readonly faturamentoHoje = computed(() => sumAmountForDay(this.bookings(), this.todayKey()));
  private readonly faturamentoSemanaAnterior = computed(() => sumAmountForDay(this.bookings(), dateKeyDaysAgo(7)));
  private readonly faturamentoDeltaPct = computed(() => {
    const prev = this.faturamentoSemanaAnterior();
    if (prev <= 0) return null;
    return Math.round(((this.faturamentoHoje() - prev) / prev) * 100);
  });
  protected readonly faturamentoDeltaLabel = computed(() => {
    const pct = this.faturamentoDeltaPct();
    if (pct == null) return '';
    return pct >= 0 ? `↑ +${pct}%` : `↓ ${pct}%`;
  });
  protected readonly faturamentoDeltaTone = computed<HomeKpiTone>(() => ((this.faturamentoDeltaPct() ?? 0) >= 0 ? 'green' : 'red'));

  protected readonly activeTournaments = computed(() => this.tournaments().filter((t) => t.status !== 'concluido'));
  protected readonly activeTournamentsPreview = computed(() => this.activeTournaments().slice(0, TOURNAMENTS_PREVIEW));
  protected readonly activeTournamentsEnrolled = computed(() => this.activeTournaments().reduce((sum, t) => sum + t.enrolledCount, 0));

  protected readonly reviewMetrics = computed(() => computeReviewMetrics(this.reviews()));
  protected readonly averageRatingLabel = computed(() =>
    this.reviewMetrics().totalReviews > 0 ? formatRating(this.reviewMetrics().averageRating) : '—',
  );
  protected readonly reviewRows = computed<ReviewRow[]>(() => {
    const names = this.athleteNames();
    return this.reviews()
      .slice(0, REVIEWS_PREVIEW)
      .map((r) => {
        const name = names.get(r.userId) ?? 'Cliente';
        return {
          id: r.id,
          initials: initialsOf(name),
          name,
          rating: r.rating,
          text: r.comment ?? 'Sem comentário.',
          date: formatRelativeDate(r.createdAt),
        };
      });
  });

  protected readonly greetingTitle = computed(() => {
    const source = this.auth.displayName() || this.auth.user()?.email || '';
    const firstName = source.split(/[\s@.]/)[0] || '';
    const greeting = greetingFor(new Date().getHours());
    return firstName ? `${greeting}, ${firstName}.` : `${greeting}.`;
  });

  protected readonly subtitleLabel = computed(() => {
    const arenaName = this.arenaContext.arenaName() ?? 'Arena';
    const now = new Date();
    const weekday = new Intl.DateTimeFormat('pt-BR', { weekday: 'short' }).format(now).replace('.', '');
    const date = new Intl.DateTimeFormat('pt-BR', { day: 'numeric', month: 'short' }).format(now).replace('.', '');
    return `${arenaName} · ${weekday} · ${date}`;
  });

  protected readonly initials = computed(() => initialsOf(this.auth.displayName() || this.auth.user()?.email || '·'));

  constructor() {
    this.destroyRef.onDestroy(() => {
      this.unsubscribeBookings?.();
      this.unsubscribeReviews?.();
    });

    effect(() => {
      if (!this.access.ready()) {
        return;
      }
      if (!this.chartTabs().includes(this.chartTab())) {
        this.chartTab.set(this.chartTabs()[0]!);
      }
    });

    effect(() => {
      const arenaId = this.arenaContext.arenaId();
      this.unsubscribeBookings?.();
      this.unsubscribeReviews?.();
      this.unsubscribeBookings = null;
      this.unsubscribeReviews = null;
      if (!arenaId) return;

      this.loading.set(true);
      const db = arenaFirestore();
      // Hoje + 7 dias para trás: gráfico da semana e "mesmo dia da semana passada".
      this.unsubscribeBookings = watchBookingsForArenaInRange(db, arenaId, recentBookingsRange(7), (list) => {
        this.bookings.set(list);
        this.loading.set(false);
      });
      this.unsubscribeReviews = watchReviewsForArena(db, arenaId, (list) => this.reviews.set(list));

      void fetchCourtsList(db, arenaId).then((courts) => {
        const map = new Map<string, string>();
        for (const c of courts) map.set(c.id, c.typeLabels[0] ?? 'Esporte');
        this.courtSportById.set(map);
      });

      const projectId = environment.firebase.projectId;
      if (projectId) {
        void fetchArenaTournaments(db, projectId, arenaId).then((list) => this.tournaments.set(list));
      }
    });

    effect(() => {
      const idsNeeded = new Set<string>();
      for (const b of this.todaysBookings()) {
        if (!b.customerName && b.athleteId) idsNeeded.add(b.athleteId);
      }
      for (const r of this.reviews()) {
        if (r.userId) idsNeeded.add(r.userId);
      }
      const cache = this.athleteNames();
      const missing = [...idsNeeded].filter((id) => !cache.has(id));
      if (missing.length === 0) return;

      const db = arenaFirestore();
      void Promise.all(missing.map(async (id) => [id, await resolveAthleteLabel(db, id)] as const)).then((pairs) => {
        this.athleteNames.update((current) => {
          const next = new Map(current);
          for (const [id, name] of pairs) next.set(id, name);
          return next;
        });
      });
    });
  }
}
