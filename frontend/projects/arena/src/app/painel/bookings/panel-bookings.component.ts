import { ChangeDetectionStrategy, Component, computed, effect, inject, signal } from '@angular/core';
import { Router, RouterLink } from '@angular/router';
import { ArenaAccessService } from '../data/arena-access.service';
import { ArenaContextService } from '../data/arena-context.service';
import { arenaFirestore } from '../data/firestore';
import { HomeKpiCardComponent } from '../home/home-kpi-card.component';
import { pluralize } from '../home/home.model';
import { PageHeaderComponent } from '../ui/page-header.component';
import { PanelShellComponent } from '../ui/panel-shell.component';
import {
  BOOKING_VIEW_MODE_LABEL,
  bookingIsActive,
  formatBRL,
  enrichCourtName,
  sectionTitleForDateKey,
  type ArenaBooking,
  type ArenaBookingViewMode,
} from './arena-booking.model';
import { BookingListRowComponent } from './booking-list-row.component';
import { resolveAthleteProfile, watchBookingsForArenaInRange, type AthleteProfileSummary } from './bookings-repository';
import { paidSplit, pendingCheckInCount, recurringCustomersNote } from './bookings-summary';
import { bookingsListRange } from './bookings-window';
import { fetchCourtsList } from '../courts/courts-repository';
import type { ArenaCourt } from '../courts/court.model';
import { IconComponent } from '../ui/icon.component';
import { ManualBookingModalComponent } from './manual-booking-modal.component';

const VIEW_MODES: ArenaBookingViewMode[] = ['today', 'tomorrow', 'upcoming', 'past'];

interface BookingSection {
  dateKey: string;
  title: string;
  bookings: ArenaBooking[];
}

function todayKey(): string {
  const now = new Date();
  return `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}-${String(now.getDate()).padStart(2, '0')}`;
}

function tomorrowKey(): string {
  const d = new Date();
  d.setDate(d.getDate() + 1);
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
}

/** Tela Reservas: reservas reais de `arenaBookings`, distinta da Agenda (grade de horários).
 *  Espelha as 4 abas do painel do gestor no Flutter (Hoje/Amanhã/Futuras/Passadas).
 *  Layout (dez/2026): mesmo desenho do Início — KPIs com valor grande, tabela com avatar do
 *  atleta (foto ampliável), horário em chip e selos de check-in/status. */
@Component({
  selector: 'ar-panel-bookings',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [
    RouterLink,
    PanelShellComponent,
    PageHeaderComponent,
    HomeKpiCardComponent,
    BookingListRowComponent,
    IconComponent,
    ManualBookingModalComponent,
  ],
  template: `
    <ar-panel-shell>
      <ar-page-header size="lg" title="Reservas" [subtitle]="headerSubtitle()">
        <div class="header-actions">
          <a class="btn btn-outline" routerLink="/painel/agenda/cancelamento" title="O que o atleta recebe quando cancela no prazo">
            Política de cancelamento
          </a>
          <button
            type="button"
            class="btn btn-primary"
            [disabled]="readOnly()"
            [title]="readOnly() ? 'Seu cargo não permite criar reservas' : 'Criar reserva de balcão'"
            (click)="openManualBooking()"
          >
            <ar-icon name="plus" [size]="18" [strokeWidth]="2.2" />
            Nova reserva
          </button>
        </div>
      </ar-page-header>

      <div class="body">
        <div class="content">
          @if (arenaNotFound()) {
            <p class="state-text">Nenhuma arena vinculada à sua conta ainda. Fale com o suporte para concluir o cadastro.</p>
          } @else if (arenaLoading() || loading()) {
            <p class="state-text">Carregando reservas…</p>
          } @else {
            <section class="kpi-row" aria-label="Resumo de reservas">
              <ar-home-kpi-card
                [label]="modeLabel[mode()]"
                icon="calendar"
                iconTone="orange"
                [value]="'' + visibleBookings().length"
                [note]="pluralize(pendingCheckIns(), 'check-in pendente', 'check-ins pendentes')"
                [noteTone]="pendingCheckIns() > 0 ? 'orange' : 'muted'"
              />
              <ar-home-kpi-card
                label="Faturamento no período"
                icon="cash"
                iconTone="green"
                valueTone="green"
                [value]="formatBRL(periodTotalReais())"
                [noteSuffix]="revenueNote()"
              />
              <ar-home-kpi-card
                class="kpi-recurring"
                label="Recorrentes (mensalista)"
                icon="repeat"
                [value]="'' + recurringBookings().length"
                [noteSuffix]="recurringNote()"
              />
            </section>

            <section class="list-card" aria-label="Lista de reservas">
              <div class="list-head">
                <div class="list-titles">
                  <span class="kicker">{{ listKicker() }}</span>
                  <h2>Reservas</h2>
                </div>
                <div class="period-tabs" role="tablist" aria-label="Filtrar por período">
                  @for (m of viewModes; track m) {
                    <button
                      type="button"
                      role="tab"
                      class="period-tab"
                      [class.active]="mode() === m"
                      [attr.aria-selected]="mode() === m"
                      (click)="mode.set(m)"
                    >
                      {{ modeLabel[m] }}
                    </button>
                  }
                </div>
              </div>

              @if (visibleBookings().length === 0) {
                <div class="empty">
                  <div class="empty-icon"><ar-icon name="calendar" [size]="20" /></div>
                  <p class="empty-title">Nenhuma reserva neste período.</p>
                  <p class="empty-sub">
                    {{ readOnly() ? 'As reservas do período aparecem aqui.' : 'Clique em Nova reserva para agendar uma quadra.' }}
                  </p>
                </div>
              } @else {
                <div class="cols-head" aria-hidden="true">
                  <span>Cliente</span>
                  <span>Quadra / modalidade</span>
                  <span>Horário</span>
                  <span class="right">Valor</span>
                  <span>Check-in</span>
                  <span>Status</span>
                </div>
                @if (mode() === 'today' || mode() === 'tomorrow') {
                  <div class="rows">
                    @for (b of visibleBookings(); track b.id) {
                      <ar-booking-list-row
                        [booking]="b"
                        [customer]="customerLabel(b)"
                        [photoUrl]="photoFor(b)"
                        tabindex="0"
                        (click)="open(b.id)"
                        (keydown.enter)="open(b.id)"
                      />
                    }
                  </div>
                } @else {
                  @for (section of groupedSections(); track section.dateKey) {
                    <div class="section-head">
                      <span class="section-title">{{ section.title }}</span>
                      <span class="section-count">{{ section.bookings.length }} · {{ formatBRL(sectionTotal(section)) }}</span>
                    </div>
                    <div class="rows">
                      @for (b of section.bookings; track b.id) {
                        <ar-booking-list-row
                          [booking]="b"
                          [customer]="customerLabel(b)"
                          [photoUrl]="photoFor(b)"
                          tabindex="0"
                          (click)="open(b.id)"
                          (keydown.enter)="open(b.id)"
                        />
                      }
                    </div>
                  }
                }
              }
            </section>
          }
        </div>
      </div>

      @if (manualBookingOpen()) {
        <ar-manual-booking-modal
          [arenaId]="arenaContext.arenaId() ?? ''"
          [courts]="courts()"
          [dateKey]="manualDateKey()"
          (close)="manualBookingOpen.set(false)"
          (created)="manualBookingOpen.set(false)"
        />
      }
    </ar-panel-shell>
  `,
  styles: `
    @use 'breakpoints' as ar;

    :host {
      /* Colunas da tabela: o cabeçalho e cada ar-booking-list-row leem daqui. */
      --bk-cols: minmax(0, 1.6fr) minmax(0, 1.25fr) 116px 100px 136px 112px;
    }

    .header-actions {
      display: flex;
      align-items: center;
      gap: 12px;
      flex-wrap: wrap;
    }

    .btn {
      height: 44px;
      display: inline-flex;
      align-items: center;
      justify-content: center;
      gap: 8px;
      border-radius: var(--nx-r-3);
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 13px;
      text-decoration: none;
      cursor: pointer;
      transition:
        background var(--nx-d-fast) var(--nx-ease-out),
        border-color var(--nx-d-fast) var(--nx-ease-out);
    }

    .btn:focus-visible {
      outline: 2px solid var(--nx-orange-500);
      outline-offset: 2px;
    }

    .btn-outline {
      padding: 0 16px;
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line);
      color: var(--nx-text);
    }

    .btn-outline:hover {
      background: var(--nx-surface-2);
    }

    .btn-primary {
      padding: 0 24px;
      border: none;
      background: var(--nx-orange-500);
      color: var(--nx-text-on-orange);
      font-size: 14px;
    }

    .btn-primary:hover:not(:disabled) {
      background: var(--nx-orange-400);
    }

    .btn-primary:disabled {
      opacity: 0.5;
      cursor: default;
    }

    .body {
      flex: 1;
      min-height: 0;
      overflow: auto;
    }

    /* Largura toda da área do painel: a tabela de reservas aproveita a tela larga. */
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
      grid-template-columns: repeat(3, minmax(0, 1fr));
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
      gap: 12px;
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

    .period-tabs {
      display: inline-flex;
      align-items: center;
      gap: 4px;
      padding: 4px;
      border-radius: var(--nx-r-pill);
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line);
    }

    .period-tab {
      padding: 4px 16px;
      min-height: 28px;
      border: none;
      border-radius: var(--nx-r-pill);
      background: transparent;
      font-family: var(--nx-font-display);
      font-size: 12px;
      font-weight: 600;
      color: var(--nx-text-mute);
      cursor: pointer;
      transition:
        background var(--nx-d-fast) var(--nx-ease-out),
        color var(--nx-d-fast) var(--nx-ease-out);
    }

    .period-tab:hover {
      color: var(--nx-text);
    }

    .period-tab.active {
      background: var(--nx-orange-500);
      color: var(--nx-text-on-orange);
    }

    .period-tab:focus-visible {
      outline: 2px solid var(--nx-orange-500);
      outline-offset: 2px;
    }

    .cols-head {
      display: grid;
      grid-template-columns: var(--bk-cols);
      column-gap: 16px;
      padding: 12px 24px;
      background: var(--nx-surface-1);
      border-bottom: 1px solid var(--nx-line);
    }

    .cols-head span {
      font-family: var(--nx-font-mono);
      font-size: 11px;
      font-weight: 600;
      line-height: 14px;
      letter-spacing: 0.1em;
      text-transform: uppercase;
      color: var(--nx-text-dim);
      white-space: nowrap;
    }

    .cols-head .right {
      text-align: right;
    }

    .rows > ar-booking-list-row + ar-booking-list-row {
      border-top: 1px solid var(--nx-line);
    }

    .section-head {
      display: flex;
      align-items: baseline;
      justify-content: space-between;
      flex-wrap: wrap;
      gap: 4px 12px;
      padding: 10px 24px;
      background: var(--nx-surface-1);
      border-top: 1px solid var(--nx-line);
      border-bottom: 1px solid var(--nx-line);
    }

    .cols-head + .section-head {
      border-top: none;
    }

    .section-title {
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 13px;
      color: var(--nx-text);
    }

    .section-count {
      font-family: var(--nx-font-mono);
      font-size: 11px;
      font-variant-numeric: tabular-nums;
      color: var(--nx-text-dim);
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

    /* Mesmo corte da linha (ar-booking-list-row): abaixo de 1180px a linha vira bloco e o
       cabeçalho de colunas perde a função. */
    @include ar.below(lg) {
      .cols-head {
        display: none;
      }

      .section-head {
        padding: 10px var(--ar-pad-page-x, 16px);
      }
    }

    @include ar.below(md) {
      .kpi-row {
        grid-template-columns: repeat(2, minmax(0, 1fr));
      }

      /* Dois por linha; o terceiro ocupa a linha de baixo inteira. */
      .kpi-recurring {
        grid-column: 1 / -1;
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

      .period-tabs {
        width: 100%;
        justify-content: space-between;
      }

      .period-tab {
        flex: 1;
        min-height: 36px;
        padding: 4px 8px;
      }

      .header-actions {
        width: 100%;
      }

      .btn {
        flex: 1;
        height: 40px;
      }

      .btn-outline {
        padding: 0 12px;
      }
    }
  `,
})
export class PanelBookingsComponent {
  private readonly router = inject(Router);
  protected readonly arenaContext = inject(ArenaContextService);
  private readonly access = inject(ArenaAccessService);

  protected readonly readOnly = computed(() => !this.access.canWrite('agenda'));
  protected readonly courts = signal<ArenaCourt[]>([]);
  protected readonly manualBookingOpen = signal(false);
  protected readonly manualDateKey = signal('');

  protected readonly viewModes = VIEW_MODES;
  protected readonly modeLabel = BOOKING_VIEW_MODE_LABEL;
  protected readonly formatBRL = formatBRL;
  protected readonly pluralize = pluralize;

  protected readonly arenaLoading = computed(() => this.arenaContext.loading());
  protected readonly arenaNotFound = computed(() => this.arenaContext.notFound());

  protected readonly loading = signal(true);
  protected readonly bookings = signal<ArenaBooking[]>([]);
  protected readonly courtNames = signal<ReadonlyMap<string, string>>(new Map());
  /** Nome e foto de `public_profiles`, por atleta — a lista mostra o avatar de cada um. */
  protected readonly athleteProfiles = signal<Record<string, AthleteProfileSummary>>({});
  protected readonly mode = signal<ArenaBookingViewMode>('today');

  private unsubscribeBookings: (() => void) | null = null;

  protected readonly enrichedBookings = computed(() => {
    const names = this.courtNames();
    return this.bookings().map((b) => enrichCourtName(b, names));
  });

  protected readonly visibleBookings = computed(() => {
    const all = this.enrichedBookings();
    const mode = this.mode();
    const today = todayKey();
    const tomorrow = tomorrowKey();

    if (mode === 'today') {
      return all.filter((b) => b.dateKey === today).sort(this.sortByStartTime);
    }
    if (mode === 'tomorrow') {
      return all.filter((b) => b.dateKey === tomorrow).sort(this.sortByStartTime);
    }
    if (mode === 'upcoming') {
      return all.filter((b) => b.dateKey.length >= 10 && b.dateKey > tomorrow);
    }
    return all.filter((b) => b.dateKey.length >= 10 && b.dateKey < today);
  });

  protected readonly groupedSections = computed<BookingSection[]>(() => {
    const list = this.visibleBookings();
    const byDate = new Map<string, ArenaBooking[]>();
    for (const b of list) {
      const arr = byDate.get(b.dateKey) ?? [];
      arr.push(b);
      byDate.set(b.dateKey, arr);
    }
    const ascending = this.mode() === 'upcoming';
    const keys = [...byDate.keys()].sort((a, c) => (ascending ? a.localeCompare(c) : c.localeCompare(a)));
    return keys.map((dateKey) => ({
      dateKey,
      title: sectionTitleForDateKey(dateKey),
      bookings: (byDate.get(dateKey) ?? []).sort(this.sortByStartTime),
    }));
  });

  protected readonly periodTotalReais = computed(() =>
    this.visibleBookings()
      .filter(bookingIsActive)
      .reduce((sum, b) => sum + (b.amountReais ?? 0), 0),
  );

  protected readonly recurringBookings = computed(() => this.visibleBookings().filter((b) => bookingIsActive(b) && b.isRecurring));

  protected readonly recurringNote = computed(() => {
    const note = recurringCustomersNote(this.recurringBookings().map((b) => this.customerLabel(b)));
    return note || 'Nenhum mensalista no período';
  });

  protected readonly pendingCheckIns = computed(() => pendingCheckInCount(this.visibleBookings()));

  /** "2 reservas pagas · 2 cortesia/aula" — a parte grátis some quando não há. */
  protected readonly revenueNote = computed(() => {
    const { paid, free } = paidSplit(this.visibleBookings());
    const paidLabel = pluralize(paid, 'reserva paga', 'reservas pagas');
    return free > 0 ? `${paidLabel} · ${free} cortesia/aula` : paidLabel;
  });

  protected readonly listKicker = computed(() => pluralize(this.visibleBookings().length, 'registro', 'registros'));

  protected readonly headerSubtitle = computed(() => `${this.arenaContext.arenaName() ?? 'Arena'} · reservas em tempo real`);

  constructor() {
    effect(() => {
      const arenaId = this.arenaContext.arenaId();
      this.unsubscribeBookings?.();
      this.unsubscribeBookings = null;
      if (!arenaId) return;

      this.loading.set(true);
      const db = arenaFirestore();
      void fetchCourtsList(db, arenaId).then((courts) => {
        this.courts.set(courts);
        this.courtNames.set(new Map(courts.map((c) => [c.id, c.name])));
      });
      // Janela por data (um mês para trás, dois à frente) no lugar do `limit(256)` sem data.
      this.unsubscribeBookings = watchBookingsForArenaInRange(db, arenaId, bookingsListRange(), (list) => {
        this.bookings.set(list);
        this.loading.set(false);
        this.resolveMissingAthleteProfiles(list);
      });
    });
  }

  /** Reserva de balcão: abre no dia da aba (Amanhã → amanhã; as demais → hoje). */
  protected openManualBooking(): void {
    if (this.readOnly()) return;
    this.manualDateKey.set(this.mode() === 'tomorrow' ? tomorrowKey() : todayKey());
    this.manualBookingOpen.set(true);
  }

  private sortByStartTime = (a: ArenaBooking, b: ArenaBooking): number => a.startTime.localeCompare(b.startTime);

  private resolveMissingAthleteProfiles(list: ArenaBooking[]): void {
    const known = this.athleteProfiles();
    const missing = new Set(list.map((b) => b.athleteId).filter((id) => id && !(id in known)));
    if (missing.size === 0) return;
    const db = arenaFirestore();
    for (const athleteId of missing) {
      void resolveAthleteProfile(db, athleteId).then((profile) => {
        this.athleteProfiles.update((current) => ({ ...current, [athleteId]: profile }));
      });
    }
  }

  protected customerLabel(booking: ArenaBooking): string {
    if (booking.customerName) return booking.customerName;
    if (!booking.athleteId) return 'Cliente';
    return this.athleteProfiles()[booking.athleteId]?.name ?? 'Carregando…';
  }

  /** Foto do atleta dono da reserva. Bloqueio de aula fica sem foto: o nome é o da turma, e a
   *  foto de quem criou o bloqueio passaria por aluno. */
  protected photoFor(booking: ArenaBooking): string | null {
    if (!booking.athleteId || booking.classSessionId) return null;
    return this.athleteProfiles()[booking.athleteId]?.photoUrl ?? null;
  }

  protected sectionTotal(section: BookingSection): number {
    return section.bookings.filter(bookingIsActive).reduce((sum, b) => sum + (b.amountReais ?? 0), 0);
  }

  protected open(bookingId: string): void {
    void this.router.navigate(['/painel/reservas', bookingId]);
  }
}
