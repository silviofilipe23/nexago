import { ChangeDetectionStrategy, Component, computed, effect, input, output, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { closeLadderRound, listLadderRounds, listRoundGroups } from '../data/ladders-repository';
import { OgCardComponent } from '../ui/card.component';
import { OgConfirmDialogComponent } from '../ui/confirm-dialog.component';
import { OgPillComponent } from '../ui/pill.component';
import { friendlyLadderError } from './escada-errors';
import { formatDayKey, type LadderEntry, type LadderSummary } from './escada.model';
import {
  closeRoundMessage,
  filterGroups,
  formatDateTime,
  gameScoreText,
  groupSituation,
  roundDeadlines,
  roundSummary,
  scheduleLine,
  type GroupFilter,
  type LadderGroup,
  type LadderRound,
} from './escada-rodada.model';

const FILTERS: readonly { key: GroupFilter; label: string }[] = [
  { key: 'all', label: 'Todos' },
  { key: 'pending', label: 'Pendentes' },
  { key: 'contested', label: 'Contestados' },
  { key: 'walkover', label: 'W.O.' },
];

/** Painel da rodada em andamento: situação de cada grupo (agendamento, placar, W.O.), os
 *  prazos da rodada e o botão de fechar. Cada grupo abre a tela do grupo, onde o organizador
 *  corrige placar, dá ou anula W.O., fixa a data e impõe a ordem.
 *
 *  Lê o Firestore uma vez (e de novo a cada ação ou no "Atualizar"): os atletas lançam pelo
 *  app, então a tela não escuta em tempo real para não manter ~30 grupos abertos. */
@Component({
  selector: 'og-escada-rodada',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [RouterLink, OgCardComponent, OgPillComponent, OgConfirmDialogComponent],
  template: `
    @if (loading()) {
      <og-card><div class="og-skeleton-line" style="width:100%"></div></og-card>
    } @else if (loadError(); as msg) {
      <div class="og-alert" role="alert">{{ msg }}</div>
    } @else if (round(); as r) {
      @if (r.status === 'closing') {
        <div class="og-banner">A rodada {{ r.round }} está sendo fechada. Atualize em alguns instantes.</div>
      }

      <og-card [title]="'Rodada ' + r.round" [kicker]="roundKicker()" pad="sm">
        <div class="og-rodada-head">
          <div class="og-rodada-dates">
            <span>Fecha sozinha em <strong>{{ when(r.closesAtMs) }}</strong>, com a apuração dos jogos de domingo.</span>
            @if (deadlines(); as d) {
              <span>Propor data até <strong>{{ day(d.proposalBy) }}</strong> · responder até <strong>{{ day(d.answerBy) }}</strong>. Prazo vencido vira W.O. automático.</span>
            }
          </div>
          <div class="og-rodada-actions">
            <button type="button" class="og-mini-btn" [disabled]="refreshing()" (click)="refresh()">
              {{ refreshing() ? 'Atualizando…' : 'Atualizar' }}
            </button>
            @if (r.status === 'open' && ladder().status === 'running') {
              <button type="button" class="og-mini-btn og-mini-btn-primary" (click)="confirmingClose.set(true)">Fechar rodada</button>
            }
          </div>
        </div>
      </og-card>

      <div class="og-rodada-stats">
        <div class="og-rodada-stat"><strong>{{ summary().groups }}</strong><span>grupos</span></div>
        <div class="og-rodada-stat"><strong>{{ summary().confirmed }}</strong><span>confirmados</span></div>
        <div class="og-rodada-stat"><strong>{{ summary().reported }}</strong><span>placar em conferência</span></div>
        <div class="og-rodada-stat" [class.alert]="summary().contested > 0"><strong>{{ summary().contested }}</strong><span>contestados</span></div>
        <div class="og-rodada-stat" [class.alert]="summary().walkover > 0"><strong>{{ summary().walkover }}</strong><span>com W.O.</span></div>
        <div class="og-rodada-stat"><strong>{{ summary().scheduled }}</strong><span>com data, sem placar</span></div>
        <div class="og-rodada-stat"><strong>{{ summary().unscheduled }}</strong><span>sem data</span></div>
      </div>

      <div class="og-rodada-filters" role="tablist" aria-label="Filtrar grupos">
        @for (f of filters; track f.key) {
          <button type="button" class="og-chip" role="tab" [class.active]="filter() === f.key" [attr.aria-selected]="filter() === f.key" (click)="filter.set(f.key)">
            {{ f.label }}
          </button>
        }
      </div>

      <div class="og-rodada-grid">
        @for (g of visibleGroups(); track g.id) {
          <a class="og-rodada-group" [routerLink]="['/painel/escadas', ladder().id, 'grupos', g.id]">
            <div class="og-rodada-group-head">
              <span class="og-rodada-group-title">Grupo {{ g.index }}</span>
              <og-pill [tone]="situation(g).tone">{{ situation(g).label }}</og-pill>
            </div>
            <ol class="og-rodada-athletes">
              @for (a of g.athletes; track a.uid) {
                <li [class.wo]="isWalkover(g, a.uid)">
                  <span class="name">{{ a.name }}</span>
                  <span class="cat">{{ a.category }}</span>
                  @if (a.uid === g.responsibleId) {
                    <span class="tag" title="Responsável por marcar o jogo">marca</span>
                  }
                  @if (isWalkover(g, a.uid)) {
                    <span class="tag wo">W.O.</span>
                  }
                </li>
              }
            </ol>
            @if (schedule(g); as line) {
              <div class="og-rodada-line">{{ line }}</div>
            }
            @if (g.resultStatus !== 'none') {
              <div class="og-rodada-line mono">
                @for (game of g.games; track $index) {
                  <span>{{ score(game) }}</span>
                }
              </div>
            }
          </a>
        } @empty {
          <p class="og-empty">Nenhum grupo neste filtro.</p>
        }
      </div>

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
      gap: 12px;
    }
    .og-rodada-head {
      display: flex;
      gap: 16px;
      align-items: flex-start;
      justify-content: space-between;
      flex-wrap: wrap;
    }
    .og-rodada-dates {
      display: grid;
      gap: 4px;
      font-family: var(--nx-font-ui);
      font-size: 13px;
      color: var(--nx-text-mute);
    }
    .og-rodada-dates strong {
      color: var(--nx-text);
    }
    .og-rodada-actions {
      display: flex;
      gap: 8px;
    }
    .og-rodada-stats {
      display: grid;
      grid-template-columns: repeat(auto-fit, minmax(120px, 1fr));
      gap: 8px;
    }
    .og-rodada-stat {
      display: grid;
      gap: 2px;
      padding: 10px 12px;
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-3, 10px);
      background: var(--nx-surface-0);
      font-family: var(--nx-font-ui);
      font-size: 11.5px;
      color: var(--nx-text-dim);
    }
    .og-rodada-stat strong {
      font-family: var(--nx-font-display);
      font-size: 20px;
      color: var(--nx-text);
    }
    .og-rodada-stat.alert strong {
      color: var(--nx-live);
    }
    .og-rodada-filters {
      display: flex;
      gap: 6px;
      flex-wrap: wrap;
    }
    .og-rodada-grid {
      display: grid;
      grid-template-columns: repeat(auto-fill, minmax(260px, 1fr));
      gap: 12px;
    }
    .og-rodada-group {
      display: grid;
      gap: 10px;
      padding: 14px;
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-4, 14px);
      background: var(--nx-surface-0);
      color: inherit;
      text-decoration: none;
      transition: border-color 0.15s ease;
    }
    .og-rodada-group:hover,
    .og-rodada-group:focus-visible {
      border-color: var(--nx-orange, var(--nx-accent));
      outline: none;
    }
    .og-rodada-group-head {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 8px;
    }
    .og-rodada-group-title {
      font-family: var(--nx-font-display);
      font-size: 15px;
      font-weight: 800;
      color: var(--nx-text);
    }
    .og-rodada-athletes {
      margin: 0;
      padding-left: 18px;
      display: grid;
      gap: 4px;
      font-family: var(--nx-font-ui);
      font-size: 13px;
      color: var(--nx-text);
    }
    .og-rodada-athletes li.wo .name {
      text-decoration: line-through;
      color: var(--nx-text-dim);
    }
    .og-rodada-athletes .cat {
      margin-left: 6px;
      font-family: var(--nx-font-mono);
      font-size: 11px;
      color: var(--nx-text-dim);
    }
    .og-rodada-athletes .tag {
      margin-left: 6px;
      font-family: var(--nx-font-mono);
      font-size: 10px;
      text-transform: uppercase;
      letter-spacing: 0.06em;
      color: var(--nx-text-mute);
    }
    .og-rodada-athletes .tag.wo {
      color: var(--nx-live);
    }
    .og-rodada-line {
      font-family: var(--nx-font-ui);
      font-size: 12px;
      color: var(--nx-text-mute);
    }
    .og-rodada-line.mono {
      display: flex;
      gap: 10px;
      flex-wrap: wrap;
      font-family: var(--nx-font-mono);
      color: var(--nx-text);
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
  protected readonly summary = computed(() => roundSummary(this.divisionGroups()));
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

  protected situation(g: LadderGroup) {
    return groupSituation(g);
  }

  protected isWalkover(g: LadderGroup, uid: string): boolean {
    return uid in g.walkovers;
  }

  protected schedule(g: LadderGroup): string {
    return scheduleLine(g);
  }

  protected score(game: LadderGroup['games'][number]): string {
    return gameScoreText(game);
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
    await this.fetch(this.ladder().id, this.ladder().currentRound);
    this.refreshing.set(false);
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
