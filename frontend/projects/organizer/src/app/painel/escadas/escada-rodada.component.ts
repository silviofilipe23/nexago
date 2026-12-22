import { ChangeDetectionStrategy, Component, computed, effect, inject, input, output, signal } from '@angular/core';
import { spDayKey } from '../data/auto-schedule-preview';
import { closeLadderRound, listLadderRounds, listRoundGroups } from '../data/ladders-repository';
import { OgCardComponent } from '../ui/card.component';
import { OgConfirmDialogComponent } from '../ui/confirm-dialog.component';
import { OgIconComponent } from '../ui/icon.component';
import { friendlyLadderError } from './escada-errors';
import { EscadaGrupoCardComponent } from './escada-grupo-card.component';
import { EscadaRodadaApi } from './escada-rodada.api';
import { formatDayKey, type LadderEntry, type LadderSummary } from './escada.model';
import {
  athleteName,
  closeRoundMessage,
  filterCounts,
  filterGroups,
  formatDateTime,
  reminderState,
  roundDeadlines,
  roundSummary,
  type GroupFilter,
  type LadderGroup,
  type LadderRound,
  type ReminderState,
} from './escada-rodada.model';

const FILTERS: readonly { key: GroupFilter; label: string }[] = [
  { key: 'all', label: 'Todos' },
  { key: 'pending', label: 'Pendentes' },
  { key: 'contested', label: 'Contestados' },
  { key: 'walkover', label: 'W.O.' },
];

const NO_REMINDER: ReminderState = { kind: 'none' };

interface RoundStat {
  label: string;
  value: number;
  tone?: 'good' | 'alert' | 'todo';
}

/** Painel da rodada em andamento: situação de cada grupo (agendamento, placar, W.O.), os
 *  prazos da rodada e o botão de fechar. Cada grupo abre a tela do grupo, onde o organizador
 *  corrige placar, dá ou anula W.O., fixa a data e impõe a ordem.
 *
 *  Lê o Firestore uma vez (e de novo a cada ação ou no "Atualizar"): os atletas lançam pelo
 *  app, então a tela não escuta em tempo real para não manter ~30 grupos abertos. */
@Component({
  selector: 'og-escada-rodada',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgCardComponent, OgConfirmDialogComponent, OgIconComponent, EscadaGrupoCardComponent],
  template: `
    @if (loading()) {
      <og-card><div class="og-skeleton-line" style="width:100%"></div></og-card>
    } @else if (loadError(); as msg) {
      <div class="og-alert" role="alert">{{ msg }}</div>
    } @else if (round(); as r) {
      @if (r.status === 'closing') {
        <div class="og-banner">A rodada {{ r.round }} está sendo fechada. Atualize em alguns instantes.</div>
      }

      <section class="og-rodada-head" [attr.aria-label]="'Rodada ' + r.round">
        <div class="og-rodada-when">
          <div class="og-rodada-kicker">{{ roundKicker() }}</div>
          <h2 class="og-rodada-title">Rodada {{ r.round }}</h2>
          <ul class="og-rodada-dates">
            @if (deadlines(); as d) {
              <li><og-icon name="calendar" [size]="14" />Propor data até <strong>{{ day(d.proposalBy) }}</strong></li>
              <li><og-icon name="clock" [size]="14" />Responder até <strong>{{ day(d.answerBy) }}</strong></li>
            }
            <li><og-icon name="flag" [size]="14" />Fecha sozinha em <strong>{{ when(r.closesAtMs) }}</strong></li>
          </ul>
          <p class="og-rodada-note">Quem perde o prazo de propor ou de responder leva W.O. automático.</p>
        </div>
        <div class="og-rodada-actions">
          <button type="button" class="og-mini-btn" [disabled]="refreshing()" (click)="refresh()">
            {{ refreshing() ? 'Atualizando…' : 'Atualizar' }}
          </button>
          @if (r.status === 'open' && ladder().status === 'running') {
            <button type="button" class="og-mini-btn og-mini-btn-primary" (click)="confirmingClose.set(true)">Fechar rodada</button>
          }
        </div>
      </section>

      <dl class="og-rodada-stats">
        @for (s of stats(); track s.label) {
          <div class="og-rodada-stat" [class]="s.value > 0 ? (s.tone ?? '') : ''">
            <dt>{{ s.label }}</dt>
            <dd>{{ s.value }}</dd>
          </div>
        }
      </dl>

      <div class="og-seg" role="tablist" aria-label="Filtrar grupos">
        @for (f of filters; track f.key) {
          <button type="button" class="og-chip" role="tab" [class.active]="filter() === f.key" [attr.aria-selected]="filter() === f.key" (click)="filter.set(f.key)">
            {{ f.label }} ({{ counts()[f.key] }})
          </button>
        }
      </div>

      @if (remindNotice(); as msg) {
        <div class="og-banner win" role="status">{{ msg }}</div>
      }
      @if (remindError(); as msg) {
        <div class="og-alert" role="alert">{{ msg }}</div>
      }

      @if (visibleGroups().length > 0) {
        <div class="og-rodada-grid">
          @for (c of cards(); track c.group.id) {
            <og-escada-grupo-card
              [ladderId]="ladder().id"
              [group]="c.group"
              [reminder]="c.reminder"
              [reminding]="remindingId() === c.group.id"
              (remind)="remind(c.group)"
            />
          }
        </div>
      } @else {
        <og-card><p class="og-rodada-empty">{{ emptyMessage() }}</p></og-card>
      }

      @if (idleNames().length > 0) {
        <p class="og-rodada-note">
          Sem grupo nesta rodada (a lista não fechou em grupos de 4 e 5): {{ idleNames().join(', ') }}. Mantêm a posição.
        </p>
      }
    } @else {
      <og-card><p class="og-empty">A rodada atual ainda não foi publicada.</p></og-card>
    }

    @if (confirmingClose()) {
      <og-confirm-dialog
        [title]="'Fechar a rodada ' + (round()?.round ?? '') + '?'"
        [message]="closeMessage()"
        confirmLabel="Fechar rodada"
        [destructive]="true"
        [busy]="closing()"
        [error]="closeError()"
        (confirmed)="close()"
        (cancelled)="confirmingClose.set(false)"
      />
    }
  `,
  styles: `
    :host {
      display: grid;
      gap: 16px;
    }
    .og-rodada-head {
      display: flex;
      gap: 16px 24px;
      align-items: center;
      justify-content: space-between;
      flex-wrap: wrap;
      padding: 20px;
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-4);
      background: var(--nx-surface-0);
    }
    .og-rodada-when {
      flex: 1 1 320px;
      min-width: 0;
    }
    .og-rodada-kicker {
      font-family: var(--nx-font-mono);
      font-size: 10.5px;
      font-weight: 600;
      letter-spacing: 0.1em;
      text-transform: uppercase;
      color: var(--nx-orange-500);
    }
    .og-rodada-title {
      margin: 4px 0 12px;
      font-family: var(--nx-font-display);
      font-size: 22px;
      font-weight: 800;
      letter-spacing: -0.02em;
      color: var(--nx-text);
    }
    .og-rodada-dates {
      display: flex;
      flex-wrap: wrap;
      gap: 8px;
      margin: 0 0 10px;
      padding: 0;
      list-style: none;
    }
    .og-rodada-dates li {
      display: flex;
      align-items: center;
      gap: 6px;
      min-height: 32px;
      padding: 4px 12px;
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-2);
      background: var(--nx-surface-1);
      font-family: var(--nx-font-ui);
      font-size: 13px;
      color: var(--nx-text-mute);
    }
    .og-rodada-dates og-icon {
      flex: none;
      display: inline-flex;
      color: var(--nx-orange-500);
    }
    .og-rodada-dates strong {
      font-weight: 600;
      color: var(--nx-text);
    }
    .og-rodada-actions {
      display: flex;
      gap: 8px;
    }
    /* 7 por linha quando cabem; apertado, quebra em 4 + 3 e a última linha estica. */
    .og-rodada-stats {
      display: flex;
      flex-wrap: wrap;
      gap: 10px;
      margin: 0;
    }
    .og-rodada-stat {
      flex: 1 1 118px;
      min-width: 0;
      display: flex;
      flex-direction: column;
      justify-content: space-between;
      gap: 8px;
      padding: 14px 16px;
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-3);
      background: var(--nx-surface-0);
    }
    .og-rodada-stat dt {
      font-family: var(--nx-font-mono);
      font-size: 10px;
      font-weight: 600;
      line-height: 1.4;
      letter-spacing: 0.08em;
      text-transform: uppercase;
      color: var(--nx-text-dim);
    }
    .og-rodada-stat dd {
      margin: 0;
      font-family: var(--nx-font-display);
      font-size: 26px;
      font-weight: 800;
      line-height: 1;
      font-variant-numeric: tabular-nums;
      color: var(--nx-text);
    }
    .og-rodada-stat.good dd {
      color: var(--nx-win);
    }
    .og-rodada-stat.alert dd {
      color: var(--nx-live);
    }
    .og-rodada-stat.todo {
      border-color: var(--nx-orange-500);
    }
    .og-rodada-stat.todo dt,
    .og-rodada-stat.todo dd {
      color: var(--nx-orange-500);
    }
    .og-rodada-grid {
      display: grid;
      grid-template-columns: repeat(auto-fit, minmax(min(100%, 340px), 1fr));
      gap: 16px;
    }
    .og-rodada-empty {
      margin: 0;
      padding: 16px 0;
      text-align: center;
      font-family: var(--nx-font-ui);
      font-size: 13.5px;
      color: var(--nx-text-mute);
    }
    .og-rodada-note {
      margin: 0;
      font-family: var(--nx-font-ui);
      font-size: 12.5px;
      color: var(--nx-text-mute);
    }
  `,
})
export class EscadaRodadaComponent {
  private readonly api = inject(EscadaRodadaApi);

  readonly ladder = input.required<LadderSummary>();
  readonly divisionId = input.required<string>();
  /** Para os nomes de quem ficou sem grupo. */
  readonly entries = input<readonly LadderEntry[]>([]);
  /** A rodada fechou: o pai recarrega o ranking (rodada nova, lista nova). */
  readonly closed = output<{ closedRound: number; nextRound: number | null }>();

  protected readonly filters = FILTERS;
  protected readonly round = signal<LadderRound | null>(null);
  protected readonly groups = signal<LadderGroup[]>([]);
  protected readonly loading = signal(true);
  protected readonly refreshing = signal(false);
  protected readonly loadError = signal<string | null>(null);
  protected readonly filter = signal<GroupFilter>('all');
  protected readonly confirmingClose = signal(false);
  protected readonly closing = signal(false);
  protected readonly closeError = signal<string | null>(null);

  protected readonly divisionGroups = computed(() => this.groups().filter((g) => g.divisionId === this.divisionId()));
  protected readonly visibleGroups = computed(() => filterGroups(this.divisionGroups(), this.filter()));
  /** Os grupos do filtro, cada um com a situação da cobrança de data. */
  protected readonly cards = computed(() => {
    const open = this.round()?.status === 'open' && this.ladder().status === 'running';
    const proposalBy = this.deadlines()?.proposalBy;
    const now = new Date();
    return this.visibleGroups().map((group) => ({
      group,
      reminder: open && proposalBy ? reminderState(group, proposalBy, spDayKey(now), now.getTime()) : NO_REMINDER,
    }));
  });
  protected readonly remindingId = signal<string | null>(null);
  protected readonly remindNotice = signal<string | null>(null);
  protected readonly remindError = signal<string | null>(null);
  protected readonly summary = computed(() => roundSummary(this.divisionGroups()));
  protected readonly counts = computed(() => filterCounts(this.divisionGroups()));
  protected readonly emptyMessage = computed(() =>
    this.divisionGroups().length === 0 ? 'Esta divisão não tem grupos nesta rodada.' : 'Nenhum grupo neste filtro.',
  );
  /** O destaque só entra com valor acima de zero: "0 contestados" não é alerta. */
  protected readonly stats = computed<readonly RoundStat[]>(() => {
    const s = this.summary();
    return [
      { label: 'Grupos', value: s.groups },
      { label: 'Confirmados', value: s.confirmed, tone: 'good' },
      { label: 'Em conferência', value: s.reported },
      { label: 'Contestados', value: s.contested, tone: 'alert' },
      { label: 'Com W.O.', value: s.walkover, tone: 'alert' },
      { label: 'Data, sem placar', value: s.scheduled },
      { label: 'Sem data', value: s.unscheduled, tone: 'todo' },
    ];
  });
  protected readonly deadlines = computed(() => {
    const r = this.round();
    return r?.startDate ? roundDeadlines(r.startDate, this.ladder().roundDurationDays) : null;
  });
  protected readonly roundKicker = computed(() => {
    const r = this.round();
    const d = this.deadlines();
    if (!r || !d) return '';
    const final = this.isFinal() ? ' · última rodada' : '';
    return `${formatDayKey(r.startDate)} a ${formatDayKey(d.lastDay)}${final}`;
  });
  protected readonly isFinal = computed(() => {
    const l = this.ladder();
    return l.finalRound != null && l.currentRound >= l.finalRound;
  });
  /** Fecha todas as divisões juntas: a mensagem conta os grupos do ranking inteiro. */
  protected readonly closeMessage = computed(() => closeRoundMessage(this.groups(), this.isFinal()));
  protected readonly idleNames = computed(() => {
    const ids = this.round()?.idle[this.divisionId()] ?? [];
    const byId = new Map(this.entries().map((e) => [e.id, e.name]));
    return ids.map((id) => byId.get(id) ?? 'Atleta');
  });

  constructor() {
    effect(() => {
      const l = this.ladder();
      void this.load(l.id, l.currentRound);
    });
  }

  protected when(ms: number | null): string {
    return formatDateTime(ms);
  }

  protected day(key: string): string {
    return formatDayKey(key);
  }

  private async load(ladderId: string, roundNumber: number): Promise<void> {
    this.loading.set(true);
    await this.fetch(ladderId, roundNumber);
    this.loading.set(false);
  }

  private async fetch(ladderId: string, roundNumber: number): Promise<void> {
    this.loadError.set(null);
    if (!ladderId || roundNumber < 1) {
      this.round.set(null);
      this.groups.set([]);
      return;
    }
    try {
      const [rounds, groups] = await Promise.all([listLadderRounds(ladderId), listRoundGroups(ladderId, roundNumber)]);
      this.round.set(rounds.find((r) => r.round === roundNumber) ?? null);
      this.groups.set(groups);
    } catch (e) {
      this.loadError.set(friendlyLadderError(e, 'Não foi possível carregar a rodada.'));
    }
  }

  protected async refresh(): Promise<void> {
    this.refreshing.set(true);
    this.remindNotice.set(null);
    this.remindError.set(null);
    await this.fetch(this.ladder().id, this.ladder().currentRound);
    this.refreshing.set(false);
  }

  protected async remind(group: LadderGroup): Promise<void> {
    if (this.remindingId()) return;
    this.remindingId.set(group.id);
    this.remindNotice.set(null);
    this.remindError.set(null);
    try {
      const { remindedAtMs } = await this.api.remindScheduler(this.ladder().id, group.id);
      this.groups.update((list) => list.map((g) => (g.id === group.id ? { ...g, schedulerRemindedAtMs: remindedAtMs } : g)));
      this.remindNotice.set(`Lembrete enviado para ${athleteName(group, group.responsibleId)}, que marca o jogo do Grupo ${group.index}.`);
    } catch (e) {
      this.remindError.set(friendlyLadderError(e, 'Não foi possível enviar o lembrete. Tente de novo em instantes.'));
    } finally {
      this.remindingId.set(null);
    }
  }

  protected async close(): Promise<void> {
    this.closing.set(true);
    this.closeError.set(null);
    try {
      const out = await closeLadderRound(this.ladder().id);
      this.confirmingClose.set(false);
      this.closed.emit(out);
    } catch (e) {
      this.closeError.set(friendlyLadderError(e, 'Não foi possível fechar a rodada.'));
    } finally {
      this.closing.set(false);
    }
  }
}
