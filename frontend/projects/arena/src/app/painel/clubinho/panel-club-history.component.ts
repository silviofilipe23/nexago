import { ChangeDetectionStrategy, Component, computed, effect, inject, input, signal, untracked } from '@angular/core';
import { Router } from '@angular/router';
import { arenaFirestore } from '../data/firestore';
import { IconComponent } from '../ui/icon.component';
import { PanelCardComponent } from '../ui/panel-card.component';
import { PillComponent } from '../ui/pill.component';
import {
  CLUB_HISTORY_OUTCOME_LABEL,
  CLUB_HISTORY_OUTCOME_TONE,
  CLUB_HISTORY_WINDOW_DAYS,
  clubHistoryOutcome,
  pastClubSessions,
  shiftDateKey,
} from './club-history';
import { formatFullDate, formatShortDate, todayDateKey, type ArenaClubSession } from './club.model';
import { fetchArenaClubSessionsBetween } from './clubs-repository';

/** Aba "Histórico" do Clubinho: sessões de todos os clubinhos da arena que já passaram,
 *  da mais recente para a mais antiga, em janelas de 90 dias ("Carregar mais antigas"). */
@Component({
  selector: 'ar-panel-club-history',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [PanelCardComponent, PillComponent, IconComponent],
  template: `
    @if (loading() && sessions().length === 0) {
      <p class="state-text">Carregando histórico…</p>
    } @else if (loadError() && sessions().length === 0) {
      <p class="state-text">{{ loadError() }}</p>
    } @else {
      <div class="summary-row">
        <ar-panel-card pad="sm" class="summary-card">
          <div class="summary-label">Sessões realizadas</div>
          <div class="summary-value">{{ heldCount() }}</div>
        </ar-panel-card>
        <ar-panel-card pad="sm" class="summary-card">
          <div class="summary-label">Presenças confirmadas</div>
          <div class="summary-value">{{ confirmedTotal() }}</div>
        </ar-panel-card>
      </div>

      <ar-panel-card [kicker]="periodLabel()" title="Clubinhos que já passaram" class="table-card">
        <div class="ar-table-scroll" tabindex="0" role="region" aria-label="Histórico de sessões do clubinho">
          <div class="ar-table-inner">
            <div class="table-head">
              <span>Data</span>
              <span>Clubinho</span>
              <span>Horário</span>
              <span>Lista</span>
              <span>Status</span>
              <span></span>
            </div>
            <div class="table-list">
              @for (session of sessions(); track session.id) {
                <div class="table-row">
                  <div class="session-date">{{ formatFullDate(session.date) }}</div>
                  <div class="club-name">{{ session.clubName }}</div>
                  <div class="mono-cell">{{ session.startTime }}–{{ session.endTime }}</div>
                  <div class="mono-cell">{{ session.confirmedCount }}/{{ session.capacity }} confirmados</div>
                  <div>
                    <ar-pill [tone]="outcomeTone[outcome(session)]">{{ outcomeLabel[outcome(session)] }}</ar-pill>
                  </div>
                  <div class="row-actions">
                    <button type="button" class="ar-mini-btn" (click)="openSession(session)">
                      Lista
                      <ar-icon name="chevron-right" [size]="13" />
                    </button>
                  </div>
                </div>
              } @empty {
                <p class="state-text empty-text">Nenhum clubinho passou neste período.</p>
              }
            </div>
          </div>
        </div>

        @if (loadError(); as err) {
          <p class="state-text more-error">{{ err }}</p>
        }
        <div class="more-row">
          <button type="button" class="ar-mini-btn" [disabled]="loading()" (click)="loadOlder()">
            {{ loading() ? 'Carregando…' : 'Carregar mais antigas' }}
          </button>
        </div>
      </ar-panel-card>
    }
  `,
  styles: `
    @use 'breakpoints' as ar;

    :host {
      display: flex;
      flex-direction: column;
      gap: 16px;
    }

    .state-text {
      font-size: 13.5px;
      color: var(--nx-text-mute);
      margin: 0;
    }

    .empty-text {
      margin: 12px 0;
    }

    .summary-row {
      display: flex;
      gap: 16px;
      flex: none;
    }

    .summary-card {
      flex: 1;
      max-width: 240px;
    }

    .summary-label {
      font-family: var(--nx-font-mono);
      font-size: 9.5px;
      font-weight: 600;
      letter-spacing: 0.16em;
      text-transform: uppercase;
      color: var(--nx-text-dim);
    }

    .summary-value {
      font-family: var(--nx-font-display);
      font-weight: 800;
      font-size: 26px;
      letter-spacing: -0.02em;
      color: var(--nx-text);
      margin-top: 8px;
    }

    .table-head,
    .table-row {
      display: grid;
      grid-template-columns: 110px 1.6fr 120px 150px 100px 90px;
      gap: 12px;
      align-items: center;
    }

    .table-head {
      padding: 0 0 8px;
      border-bottom: 1px solid var(--nx-line-strong);
    }

    .table-head span {
      font-family: var(--nx-font-mono);
      font-size: 9.5px;
      font-weight: 600;
      letter-spacing: 0.1em;
      text-transform: uppercase;
      color: var(--nx-text-dim);
    }

    .table-list {
      display: flex;
      flex-direction: column;
    }

    .table-row {
      padding: 14px 0;
      border-bottom: 1px solid var(--nx-line);
    }

    .table-row:last-child {
      border-bottom: none;
    }

    .session-date {
      font-family: var(--nx-font-mono);
      font-weight: 600;
      font-size: 12.5px;
      color: var(--nx-text);
    }

    .club-name {
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 14px;
      color: var(--nx-text);
      overflow: hidden;
      text-overflow: ellipsis;
      white-space: nowrap;
    }

    .mono-cell {
      font-family: var(--nx-font-mono);
      font-size: 12px;
      color: var(--nx-text-mute);
    }

    .row-actions {
      display: flex;
      justify-content: flex-end;
    }

    .more-error {
      margin-top: 12px;
    }

    .more-row {
      display: flex;
      justify-content: center;
      padding-top: 14px;
    }

    /* Celular: vira card — data e status em cima, clubinho, horário e lista, e o botão. */
    @include ar.below(sm) {
      .ar-table-inner {
        min-width: 0;
      }

      .table-head {
        display: none;
      }

      .table-row {
        grid-template-columns: minmax(0, 1fr) auto;
        row-gap: 6px;
      }

      .table-row > * {
        min-width: 0;
      }

      .table-row > :nth-child(1) { grid-column: 1; grid-row: 1; }
      .table-row > :nth-child(5) { grid-column: 2; grid-row: 1; justify-self: end; }
      .table-row > :nth-child(2) { grid-column: 1 / -1; grid-row: 2; white-space: normal; overflow-wrap: anywhere; }
      .table-row > :nth-child(3) { grid-column: 1; grid-row: 3; }
      .table-row > :nth-child(4) { grid-column: 2; grid-row: 3; justify-self: end; }
      .table-row > :nth-child(6) { grid-column: 1 / -1; grid-row: 4; }

      .row-actions .ar-mini-btn,
      .more-row .ar-mini-btn {
        min-height: 40px;
      }
    }
  `,
})
export class PanelClubHistoryComponent {
  private readonly router = inject(Router);

  readonly arenaId = input.required<string>();

  protected readonly formatFullDate = formatFullDate;
  protected readonly outcome = clubHistoryOutcome;
  protected readonly outcomeLabel = CLUB_HISTORY_OUTCOME_LABEL;
  protected readonly outcomeTone = CLUB_HISTORY_OUTCOME_TONE;

  protected readonly sessions = signal<ArenaClubSession[]>([]);
  protected readonly loading = signal(false);
  protected readonly loadError = signal<string | null>(null);
  /** Data mais antiga já coberta pelas cargas (inclusive). */
  private readonly oldestLoaded = signal<string | null>(null);

  protected readonly heldCount = computed(
    () => this.sessions().filter((s) => clubHistoryOutcome(s) === 'held').length,
  );
  protected readonly confirmedTotal = computed(() =>
    this.sessions()
      .filter((s) => clubHistoryOutcome(s) === 'held')
      .reduce((total, s) => total + s.confirmedCount, 0),
  );
  protected readonly periodLabel = computed(() => {
    const oldest = this.oldestLoaded();
    return oldest ? `Desde ${formatShortDate(oldest)}/${oldest.slice(0, 4)}` : 'Histórico';
  });

  constructor() {
    effect(() => {
      const arenaId = this.arenaId();
      untracked(() => void this.reset(arenaId));
    });
  }

  private async reset(arenaId: string): Promise<void> {
    this.sessions.set([]);
    this.oldestLoaded.set(null);
    await this.loadWindow(arenaId, todayDateKey());
  }

  protected loadOlder(): void {
    const oldest = this.oldestLoaded();
    if (!oldest || this.loading()) return;
    void this.loadWindow(this.arenaId(), shiftDateKey(oldest, -1));
  }

  /** Carrega `CLUB_HISTORY_WINDOW_DAYS` dias terminando em `toDate` e junta ao que já há. */
  private async loadWindow(arenaId: string, toDate: string): Promise<void> {
    const fromDate = shiftDateKey(toDate, -(CLUB_HISTORY_WINDOW_DAYS - 1));
    this.loading.set(true);
    this.loadError.set(null);
    try {
      const batch = await fetchArenaClubSessionsBetween(arenaFirestore(), arenaId, fromDate, toDate);
      if (arenaId !== this.arenaId()) return;
      const known = new Set(this.sessions().map((s) => s.id));
      const merged = [...this.sessions(), ...batch.filter((s) => !known.has(s.id))];
      this.sessions.set(pastClubSessions(merged, todayDateKey(), new Date()));
      this.oldestLoaded.set(fromDate);
    } catch {
      this.loadError.set('Não foi possível carregar o histórico.');
    } finally {
      this.loading.set(false);
    }
  }

  protected openSession(session: ArenaClubSession): void {
    void this.router.navigate(['/painel/clubinho', session.clubId, 'sessao', session.id]);
  }
}
