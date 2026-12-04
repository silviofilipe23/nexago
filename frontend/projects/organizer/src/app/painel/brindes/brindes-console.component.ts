import { ChangeDetectionStrategy, Component, computed, effect, inject, input, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import {
  closePrizeDraw,
  drawNextPrizeAward,
  resolvePrizeAward,
  startPrizeDraw,
  type PrizeAwardOutcome,
} from '../data/organizer-ops.service';
import { friendlyPrizeDrawError } from '../data/prize-draw-errors';
import type { Prize } from '../data/prize-draw.model';
import {
  eligibilityLabel,
  logRowsNewestFirst,
  nextAwardIndex,
  pendingAwards,
  prizeDrawStatusLabel,
  usedUnits,
} from '../data/prize-draw-selectors';
import { PanelContextService } from '../shell/panel-context.service';
import { DrawClockService } from '../sorteio/draw-clock.service';
import { TelaoStageComponent } from '../telao/telao-stage.component';
import { OgCardComponent } from '../ui/card.component';
import { OgConfirmDialogComponent } from '../ui/confirm-dialog.component';
import { OgIconComponent } from '../ui/icon.component';
import { OgPageHeaderComponent } from '../ui/page-header.component';
import { BrindesAwardCardComponent, type AwardAction } from './brindes-award-card.component';
import { defaultPrizeId, drawBlockOf, drawOutcomeMessage, nextUnitLabel, prizeQueue } from './brindes-console-logic';
import { BrindesLogComponent } from './brindes-log.component';
import { BrindesTelaoScreenComponent } from './brindes-telao-screen.component';
import { BrindesUnmetDialogComponent } from './brindes-unmet-dialog.component';
import { prizeReceiptUrl, prizeTelaoUrl } from './prize-draw-links';
import { PrizeDrawStore } from './prize-draw.store';

/** Confirmação aberta no console. */
type PendingConfirm =
  | { kind: 'start' }
  | { kind: 'close' }
  | { kind: 'deliver'; prize: Prize; action: AwardAction; pickupCode: string | null }
  | { kind: 'absent'; prize: Prize; action: AwardAction };

/**
 * Console do Sorteio de brindes (A3): fila de brindes, espelho do telão (o MESMO componente
 * da TV, escalado), ganhador pendente com checklist e registro. O acaso é do servidor:
 * "Sortear próxima unidade" manda `expectedAwardIndex`, e a resposta `stale` significa que
 * outro aparelho já sorteou — nunca sorteia duas vezes.
 */
@Component({
  selector: 'og-brindes-console',
  changeDetection: ChangeDetectionStrategy.OnPush,
  providers: [PrizeDrawStore, DrawClockService],
  imports: [
    RouterLink,
    OgPageHeaderComponent,
    OgCardComponent,
    OgIconComponent,
    OgConfirmDialogComponent,
    TelaoStageComponent,
    BrindesTelaoScreenComponent,
    BrindesAwardCardComponent,
    BrindesLogComponent,
    BrindesUnmetDialogComponent,
  ],
  template: `
    <og-page-header title="Console do sorteio" [subtitle]="statusLabel()">
      <a class="og-mini-btn" [href]="telaoUrl()" target="_blank" rel="noopener">
        <og-icon name="tv" [size]="14" />Abrir telão
      </a>
      <a class="og-mini-btn" [href]="receiptUrl()" target="_blank" rel="noopener">
        <og-icon name="check" [size]="14" />Comprovante
      </a>
      @if (draw(); as d) {
        @if (d.status === 'draft' || d.status === 'open') {
          <button type="button" class="og-mini-btn og-mini-btn-primary" [disabled]="busy() || queue().length === 0" (click)="openConfirm({ kind: 'start' })">
            <og-icon name="play" [size]="14" />Iniciar sorteio
          </button>
        } @else if (d.status === 'live') {
          <button type="button" class="og-mini-btn og-mini-btn-danger" [disabled]="busy()" (click)="openConfirm({ kind: 'close' })">
            Encerrar sorteio
          </button>
        }
      }
    </og-page-header>

    <div class="og-content">
      @if (store.loading()) {
        <og-card pad="sm"><div class="og-skeleton-line" style="width:100%"></div></og-card>
      } @else if (store.error()) {
        <og-card><p class="cs-muted">Não foi possível carregar o sorteio. Verifique a conexão: a tela volta sozinha.</p></og-card>
      } @else if (!draw() || queue().length === 0) {
        <og-card>
          <div class="cs-empty">
            <p>Nenhum brinde publicado. Cadastre e publique os brindes antes de sortear.</p>
            <a class="og-mini-btn og-mini-btn-primary" routerLink="..">Ir para os brindes</a>
          </div>
        </og-card>
      } @else {
        @if (error(); as msg) {
          <p class="cs-alert error" role="alert">{{ msg }}</p>
        }
        @if (notice(); as msg) {
          <p class="cs-alert" role="status">{{ msg }}</p>
        }
        <div class="cs-grid">
          <og-card title="Fila de brindes" class="cs-queue">
            <div class="cs-queue-list">
              @for (prize of queue(); track prize.id) {
                <button
                  type="button"
                  class="cs-queue-item"
                  [class.active]="selected()?.id === prize.id"
                  [class.done]="isDone(prize)"
                  (click)="pick(prize.id)"
                >
                  <b>{{ prize.name }}</b>
                  <span>{{ queueMeta(prize) }}</span>
                </button>
              }
            </div>
          </og-card>

          <div class="cs-main">
            <div class="cs-mirror">
              <span class="cs-kicker">Espelho do telão</span>
              <og-telao-stage class="cs-stage">
                <og-brindes-telao-screen [draw]="draw()!" [now]="clock.now()" [tournamentName]="tournamentName()" />
              </og-telao-stage>
            </div>

            @if (selected(); as prize) {
              @for (award of pending(); track award.index) {
                <og-brindes-award-card
                  [tournamentId]="id()"
                  [prize]="prize"
                  [award]="award"
                  [busy]="busy()"
                  (deliver)="askDeliver(prize, $event)"
                  (absent)="askAbsent(prize, $event)"
                  (unmet)="askUnmet(prize, $event)"
                />
              }
              <button
                type="button"
                class="og-mini-btn og-mini-btn-primary cs-draw"
                [disabled]="busy() || drawBlock() !== null"
                (click)="drawNext(prize)"
              >
                @if (busy()) {
                  Sorteando…
                } @else if (drawBlock() === 'exhausted') {
                  Todas as unidades de “{{ prize.name }}” foram sorteadas
                } @else {
                  Sortear próxima unidade ({{ nextUnit(prize) }}) · {{ prize.name }}
                }
              </button>
              @if (drawBlock() === 'not_live' && draw()?.status !== 'closed') {
                <p class="cs-muted">Inicie o sorteio para sortear. Os atletas da lista recebem aviso no app.</p>
              }
            }

            <og-card title="Registro do sorteio" kicker="Não pode ser editado · comprovante público">
              <og-brindes-log [rows]="logRows()" />
            </og-card>
          </div>
        </div>
      }
    </div>

    @if (confirm()) {
      <og-confirm-dialog
        [title]="confirmTitle()"
        [message]="confirmMessage()"
        [confirmLabel]="confirmLabel()"
        [destructive]="confirm()?.kind === 'close' || confirm()?.kind === 'absent'"
        [busy]="busy()"
        [error]="confirmError()"
        (confirmed)="onConfirmed()"
        (cancelled)="confirm.set(null)"
      />
    }
    @if (unmetTarget(); as target) {
      <og-brindes-unmet-dialog
        [winnerName]="target.action.award.displayName"
        [requirements]="target.prize.requirements"
        [busy]="busy()"
        [error]="confirmError()"
        (confirmed)="onUnmetConfirmed($event)"
        (cancelled)="unmetTarget.set(null)"
      />
    }
  `,
  styles: `
    .cs-grid {
      display: grid;
      grid-template-columns: 300px minmax(0, 1fr);
      gap: 16px;
      align-items: start;
    }
    .cs-queue-list {
      display: flex;
      flex-direction: column;
      gap: 6px;
    }
    .cs-queue-item {
      display: flex;
      flex-direction: column;
      gap: 3px;
      padding: 11px 12px;
      text-align: left;
      border-radius: var(--nx-r-2);
      border: 1px solid var(--nx-line);
      background: var(--nx-surface-0);
      color: var(--nx-text);
      font-family: var(--nx-font-ui);
      cursor: pointer;
    }
    .cs-queue-item b {
      font-size: 13.5px;
    }
    .cs-queue-item span {
      font-size: 12px;
      color: var(--nx-text-mute);
    }
    .cs-queue-item.active {
      border-color: var(--nx-orange-500);
      background: var(--nx-orange-tint);
    }
    .cs-queue-item.done {
      opacity: 0.55;
    }
    .cs-main {
      display: flex;
      flex-direction: column;
      gap: 14px;
      min-width: 0;
    }
    .cs-mirror {
      display: flex;
      flex-direction: column;
      gap: 8px;
    }
    .cs-kicker {
      font-family: var(--nx-font-mono);
      font-size: 10px;
      letter-spacing: 0.14em;
      text-transform: uppercase;
      color: var(--nx-orange-400);
    }
    .cs-stage {
      width: 100%;
      aspect-ratio: 16 / 9;
      border-radius: var(--nx-r-3);
      border: 1px solid var(--nx-line);
      overflow: hidden;
    }
    .cs-draw {
      height: 52px;
      justify-content: center;
      font-size: 14px;
    }
    .cs-alert {
      margin: 0;
      padding: 10px 14px;
      border-radius: 10px;
      background: rgb(244 197 67 / 12%);
      color: var(--nx-pending);
      font-size: 13px;
    }
    .cs-alert.error {
      background: rgb(255 59 48 / 12%);
      color: var(--nx-live);
    }
    .cs-muted {
      margin: 0;
      font-size: 12.5px;
      color: var(--nx-text-dim);
    }
    .cs-empty {
      display: flex;
      flex-direction: column;
      align-items: flex-start;
      gap: 12px;
      font-size: 13px;
      color: var(--nx-text-mute);
    }
    .cs-empty p {
      margin: 0;
    }
    @media (max-width: 1000px) {
      .cs-grid {
        grid-template-columns: 1fr;
      }
    }
  `,
})
export class BrindesConsoleComponent {
  readonly id = input.required<string>();

  protected readonly store = inject(PrizeDrawStore);
  protected readonly clock = inject(DrawClockService);
  private readonly ctx = inject(PanelContextService);

  protected readonly draw = this.store.draw;
  protected readonly busy = signal(false);
  protected readonly error = signal<string | null>(null);
  protected readonly notice = signal<string | null>(null);
  protected readonly confirm = signal<PendingConfirm | null>(null);
  protected readonly confirmError = signal<string | null>(null);
  protected readonly unmetTarget = signal<{ prize: Prize; action: AwardAction } | null>(null);
  private readonly pickedPrizeId = signal<string | null>(null);

  protected readonly tournamentName = computed(() => this.ctx.tournament()?.name ?? '');
  protected readonly queue = computed(() => prizeQueue(this.draw()));
  protected readonly selected = computed<Prize | null>(() => {
    const queue = this.queue();
    const picked = this.pickedPrizeId();
    return queue.find((p) => p.id === picked) ?? queue.find((p) => p.id === defaultPrizeId(this.draw())) ?? null;
  });
  protected readonly pending = computed(() => {
    const prize = this.selected();
    return prize ? [...pendingAwards(prize)].reverse() : [];
  });
  protected readonly drawBlock = computed(() => {
    const draw = this.draw();
    const prize = this.selected();
    return draw && prize ? drawBlockOf(draw, prize) : 'not_live';
  });
  protected readonly logRows = computed(() => {
    const draw = this.draw();
    return draw ? logRowsNewestFirst(draw) : [];
  });
  protected readonly statusLabel = computed(() => {
    const draw = this.draw();
    return draw ? prizeDrawStatusLabel(draw.status) : '';
  });

  protected readonly confirmTitle = computed(() => {
    const c = this.confirm();
    if (!c) return '';
    return {
      start: 'Iniciar o sorteio?',
      close: 'Encerrar o sorteio?',
      deliver: 'Confirmar entrega?',
      absent: 'Ganhador ausente?',
    }[c.kind];
  });
  protected readonly confirmMessage = computed(() => {
    const c = this.confirm();
    if (!c) return '';
    switch (c.kind) {
      case 'start':
        return 'Quem está na lista recebe aviso no app e as regras deixam de mudar. O telão passa a mostrar os sorteios.';
      case 'close':
        return 'A lista fecha, ninguém mais é sorteado e o telão mostra os ganhadores. Não dá para reabrir.';
      case 'deliver': {
        const code = c.pickupCode ? ` Confira no app do ganhador o código ${c.pickupCode}.` : '';
        const missing = c.prize.requirements.length - c.action.checkedRequirementIds.length;
        const warn = missing > 0 ? ` Atenção: ${missing} requisito(s) sem conferência marcada.` : '';
        return `${c.action.award.displayName} retira “${c.prize.name}”.${code}${warn}`;
      }
      case 'absent':
        return `${c.action.award.displayName} não apareceu. Fica no registro público, a unidade volta ao sorteio e um novo nome sai na hora.`;
    }
  });
  protected readonly confirmLabel = computed(() => {
    const kind = this.confirm()?.kind;
    if (kind === 'start') return 'Iniciar sorteio';
    if (kind === 'close') return 'Encerrar';
    if (kind === 'deliver') return 'Confirmar entrega';
    return 'Ausente · sortear de novo';
  });

  constructor() {
    effect(() => this.store.tournamentId.set(this.id()));
  }

  protected pick(prizeId: string): void {
    this.pickedPrizeId.set(prizeId);
    this.notice.set(null);
  }

  protected queueMeta(prize: Prize): string {
    const entrants = this.draw()?.entrantCounts[prize.id] ?? 0;
    return `${usedUnits(prize)} de ${prize.quantity} · ${entrants} na lista · ${eligibilityLabel(prize.eligibility).toLowerCase()}`;
  }

  protected isDone(prize: Prize): boolean {
    return usedUnits(prize) >= prize.quantity && pendingAwards(prize).length === 0;
  }

  protected nextUnit(prize: Prize): string {
    return nextUnitLabel(prize);
  }

  protected telaoUrl(): string {
    return prizeTelaoUrl(location.origin, this.id());
  }

  protected receiptUrl(): string {
    return prizeReceiptUrl(location.origin, this.id());
  }

  protected async drawNext(prize: Prize): Promise<void> {
    await this.run(async () => {
      const result = await drawNextPrizeAward(this.id(), prize.id, nextAwardIndex(prize));
      this.notice.set(drawOutcomeMessage(result.status));
    });
  }

  protected askDeliver(prize: Prize, action: AwardAction & { pickupCode: string | null }): void {
    this.openConfirm({ kind: 'deliver', prize, action, pickupCode: action.pickupCode });
  }

  protected askAbsent(prize: Prize, action: AwardAction): void {
    this.openConfirm({ kind: 'absent', prize, action });
  }

  protected askUnmet(prize: Prize, action: AwardAction): void {
    this.confirmError.set(null);
    this.unmetTarget.set({ prize, action });
  }

  protected openConfirm(confirm: PendingConfirm): void {
    this.confirmError.set(null);
    this.confirm.set(confirm);
  }

  protected async onConfirmed(): Promise<void> {
    const c = this.confirm();
    if (!c) return;
    const ok = await this.runInDialog(async () => {
      switch (c.kind) {
        case 'start':
          await startPrizeDraw(this.id());
          return;
        case 'close':
          await closePrizeDraw(this.id());
          return;
        case 'deliver':
          await this.resolve(c.prize, c.action, 'delivered');
          return;
        case 'absent':
          await this.resolve(c.prize, c.action, 'absent');
          return;
      }
    });
    if (!ok) return;
    this.confirm.set(null);
    if (c.kind === 'absent') await this.redraw(c.prize);
  }

  protected async onUnmetConfirmed(requirementId: string): Promise<void> {
    const target = this.unmetTarget();
    if (!target) return;
    const ok = await this.runInDialog(() => this.resolve(target.prize, target.action, 'unmet', requirementId));
    if (!ok) return;
    this.unmetTarget.set(null);
    await this.redraw(target.prize);
  }

  private resolve(prize: Prize, action: AwardAction, outcome: PrizeAwardOutcome, unmetRequirementId?: string): Promise<unknown> {
    return resolvePrizeAward({
      tournamentId: this.id(),
      prizeId: prize.id,
      awardIndex: action.award.index,
      outcome,
      unmetRequirementId,
      checkedRequirementIds: action.checkedRequirementIds,
    });
  }

  /**
   * "… · sortear de novo": a unidade foi liberada, então o próximo índice é o tamanho atual
   * de `awards` (resolver não cria award). Usa o brinde da resposta mais recente do listener.
   */
  private async redraw(prize: Prize): Promise<void> {
    const fresh = this.draw()?.prizes.find((p) => p.id === prize.id) ?? prize;
    const index = Math.max(nextAwardIndex(fresh), nextAwardIndex(prize));
    await this.run(async () => {
      const result = await drawNextPrizeAward(this.id(), prize.id, index);
      this.notice.set(drawOutcomeMessage(result.status));
    });
  }

  private async run(action: () => Promise<void>): Promise<void> {
    if (this.busy()) return;
    this.busy.set(true);
    this.error.set(null);
    this.notice.set(null);
    try {
      await action();
    } catch (e) {
      this.error.set(friendlyPrizeDrawError(e));
    } finally {
      this.busy.set(false);
    }
  }

  /** Executa a ação de um diálogo; o erro fica DENTRO do diálogo, que continua aberto. */
  private async runInDialog(action: () => Promise<unknown>): Promise<boolean> {
    if (this.busy()) return false;
    this.busy.set(true);
    this.confirmError.set(null);
    try {
      await action();
      return true;
    } catch (e) {
      this.confirmError.set(friendlyPrizeDrawError(e));
      return false;
    } finally {
      this.busy.set(false);
    }
  }
}
