import { ChangeDetectionStrategy, Component, DestroyRef, computed, effect, inject, signal } from '@angular/core';
import { ActivatedRoute, RouterLink } from '@angular/router';
import type { DocumentData, QueryDocumentSnapshot } from 'firebase/firestore';
import { ConfirmDialogComponent } from '../ui/confirm-dialog.component';
import { FieldComponent } from '../ui/field.component';
import { IconComponent } from '../ui/icon.component';
import { PageHeaderComponent } from '../ui/page-header.component';
import { PanelCardComponent } from '../ui/panel-card.component';
import { PanelShellComponent } from '../ui/panel-shell.component';
import {
  ENTRY_MODE_LABELS,
  EVERYONE_NOTICE,
  RAFFLE_LIMITS,
  chancesCell,
  formatDateTime,
  isNoSignupMode,
  participantsCell,
  publicLink,
  shortHash,
  totalWinners,
  type EntryMode,
  type Raffle,
  type RaffleContact,
  type RaffleEntry,
  type RaffleWinner,
} from './data/raffle';
import {
  drawBlockReason,
  drawDescription,
  everyoneEntrantsLine,
  logLine,
  logNames,
  logTime,
  skippedCount,
} from './data/raffle-console';
import { raffleErrorMessage } from './data/raffle-error';
import { RafflesRepository } from './data/raffles.repository';
import { RaffleStatusPillComponent } from './ui/raffle-badges.component';
import { RaffleEntriesTableComponent } from './ui/raffle-entries-table.component';
import { RaffleWinnersComponent } from './ui/raffle-winners.component';

type LoadState = 'loading' | 'ok' | 'missing' | 'error';
type Dialog = { kind: 'draw' } | { kind: 'deliver'; winner: RaffleWinner } | { kind: 'disqualify'; winner: RaffleWinner } | null;

const NOTICE_MS = 5000;

/**
 * Console do sorteio: números ao vivo, participantes, sortear, entregar/desclassificar e registro.
 * No `everyone` não há entradas: no lugar da tabela, quem concorre e, depois do sorteio, quantos.
 */
@Component({
  selector: 'bo-raffle-console',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [
    RouterLink,
    PanelShellComponent,
    PageHeaderComponent,
    PanelCardComponent,
    FieldComponent,
    IconComponent,
    ConfirmDialogComponent,
    RaffleStatusPillComponent,
    RaffleEntriesTableComponent,
    RaffleWinnersComponent,
  ],
  template: `
    <bo-panel-shell>
      <bo-page-header [title]="raffle()?.title || 'Sorteio'" subtitle="Sorteios › Console">
        @if (raffle(); as r) {
          <bo-raffle-status-pill [status]="r.status" />
          <a class="bo-mini-btn" [routerLink]="['/painel/sorteios', r.id]"><bo-icon name="edit" [size]="13" /> {{ r.status === 'open' || r.status === 'draft' ? 'Editar' : 'Detalhes' }}</a>
          @if (r.status !== 'draft') {
            <a class="bo-mini-btn" [href]="link(r)" target="_blank" rel="noopener">Ver página pública</a>
          }
          @if (r.status !== 'drawn' && r.status !== 'cancelled') {
            <button
              type="button"
              class="bo-mini-btn bo-mini-btn-primary"
              [disabled]="busy() || drawBlocked() !== null"
              [attr.title]="drawBlocked()"
              (click)="openDialog({ kind: 'draw' })"
            >
              Sortear
            </button>
          }
        }
      </bo-page-header>

      <div class="body">
        @switch (state()) {
          @case ('loading') {
            <div class="skeleton" aria-hidden="true"></div>
          }
          @case ('missing') {
            <div class="empty">
              <bo-icon name="gift" [size]="20" />
              <p>Sorteio não encontrado</p>
              <a class="bo-mini-btn" routerLink="/painel/sorteios">Voltar aos sorteios</a>
            </div>
          }
          @case ('error') {
            <div class="bo-alert" role="alert"><bo-icon name="alert" [size]="16" /><span>{{ loadError() }}</span></div>
          }
          @default {
            @if (raffle(); as r) {
              @if (notice(); as text) {
                <div class="bo-feedback" role="status" aria-live="polite"><bo-icon name="check" [size]="15" /><span>{{ text }}</span></div>
              }
              @if (drawBlocked(); as why) {
                @if (r.status === 'open' || r.status === 'closed') {
                  <p class="why">{{ why }}</p>
                }
              }

              <div class="stats">
                <div class="stat">
                  <span class="k">Participantes</span><span class="v">{{ participants(r) }}</span>
                  <span class="s">{{ modeLabel(r.entryMode) }}</span>
                </div>
                <div class="stat">
                  <span class="k">Chances</span><span class="v">{{ chances(r) }}</span>
                  @if (noSignup()) {
                    <span class="s">1 por atleta</span>
                  }
                </div>
                <div class="stat"><span class="k">Ganhadores</span><span class="v">{{ winnersTotal() }}</span><span class="s">+ {{ r.alternates }} suplentes</span></div>
                <div class="stat"><span class="k">{{ noSignup() ? 'Encerra em' : 'Inscrições até' }}</span><span class="v small">{{ date(r.closesAtMs) }}</span></div>
                @if (r.status === 'drawn') {
                  <div class="stat"><span class="k">Pulados no sorteio</span><span class="v">{{ skipped() }}</span><span class="s">perderam um requisito</span></div>
                }
              </div>

              <div class="grid">
                <div class="main">
                  @if (r.status === 'drawn') {
                    <bo-panel-card kicker="Resultado" [title]="'Ganhadores · ' + r.winners.length">
                      <bo-raffle-winners
                        [raffle]="r"
                        [contacts]="contacts()"
                        [busy]="busy()"
                        (deliver)="openDialog({ kind: 'deliver', winner: $event })"
                        (disqualify)="openDisqualify($event)"
                      />
                    </bo-panel-card>
                  }
                  @if (everyone()) {
                    <bo-panel-card kicker="Todo mundo" title="Quem concorre">
                      <div class="everyone">
                        <p>{{ everyoneNotice }}</p>
                        @if (r.requirements.length === 0) {
                          <p class="muted">Sem requisitos extras: vale a base ativa inteira com o app instalado.</p>
                        }
                        @if (entrantsLine(); as line) {
                          <p class="total">{{ line }}</p>
                        } @else {
                          <p class="muted">A lista sai na hora do sorteio, com a base do momento.</p>
                        }
                      </div>
                    </bo-panel-card>
                  } @else {
                    <bo-panel-card pad="sm" kicker="Por número da sorte" title="Participantes">
                      <button card-actions type="button" class="bo-mini-btn" [disabled]="entriesLoading()" (click)="reloadEntries()">Atualizar</button>
                      @if (entriesError(); as text) {
                        <div class="bo-alert" role="alert"><bo-icon name="alert" [size]="16" /><span>{{ text }}</span></div>
                      }
                      <bo-raffle-entries-table
                        [entries]="entries()"
                        [total]="r.entrantCount"
                        [hasMore]="cursor() !== null"
                        [loading]="entriesLoading()"
                        (loadMore)="loadEntries()"
                      />
                    </bo-panel-card>
                  }
                </div>

                <div class="side">
                  <bo-panel-card kicker="Registro público" title="Cadeia de eventos">
                    @if (r.log.length === 0) {
                      <p class="muted">Nada registrado ainda. O registro começa na publicação.</p>
                    } @else {
                      <ol class="log">
                        @for (e of r.log; track e.index) {
                          <li>
                            <span class="line">{{ line(e) }}</span>
                            <span class="at">{{ time(e) }}</span>
                          </li>
                        }
                      </ol>
                    }
                    @if (r.drawProof; as proof) {
                      <div class="proof">
                        <span class="k">Comprovante do sorteio</span>
                        <span>{{ count(proof.entrantCount) }} participantes · {{ count(proof.ticketCount) }} chances</span>
                        <span class="hash" [attr.title]="proof.entriesDigest">lista {{ short(proof.entriesDigest) }}</span>
                      </div>
                    }
                    @if (r.headHash) {
                      <span class="hash" [attr.title]="r.headHash">cabeça {{ short(r.headHash) }}</span>
                    }
                    <p class="muted">Qualquer um confere a cadeia no comprovante da página pública.</p>
                  </bo-panel-card>
                </div>
              </div>
            }
          }
        }
      </div>

      <bo-confirm-dialog
        [open]="dialog()?.kind === 'draw'"
        title="Sortear agora?"
        [description]="drawDescription()"
        confirmLabel="Sortear"
        [busy]="busy()"
        [error]="dialogError()"
        (confirmed)="draw()"
        (dismissed)="closeDialog()"
      />
      <bo-confirm-dialog
        [open]="dialog()?.kind === 'deliver'"
        title="Marcar como entregue?"
        [description]="'O prêmio de ' + dialogWinnerName() + ' fica como entregue no registro público. Não dá para desfazer.'"
        confirmLabel="Entregue"
        [busy]="busy()"
        [error]="dialogError()"
        (confirmed)="resolve('delivered')"
        (dismissed)="closeDialog()"
      />
      <bo-confirm-dialog
        [open]="dialog()?.kind === 'disqualify'"
        [title]="'Desclassificar ' + dialogWinnerName() + '?'"
        description="O motivo fica no registro público e o próximo suplente deste prêmio é chamado (recebe push). Não dá para desfazer."
        confirmLabel="Desclassificar"
        tone="danger"
        size="md"
        [busy]="busy()"
        [confirmDisabled]="!reason().trim()"
        [error]="dialogError()"
        (confirmed)="resolve('disqualified')"
        (dismissed)="closeDialog()"
      >
        <bo-field label="Motivo" [hint]="reason().length + '/' + limits.cancelReasonMax">
          <textarea class="bo-input area" rows="3" [maxLength]="limits.cancelReasonMax" placeholder="Ex.: não segue o perfil do apoiador" [value]="reason()" (input)="reason.set(text($event))"></textarea>
        </bo-field>
      </bo-confirm-dialog>
    </bo-panel-shell>
  `,
  styles: `
    .body { padding: 22px 32px 40px; min-width: 0; display: flex; flex-direction: column; gap: 16px; }
    @media (max-width: 760px) { .body { padding: 16px; } }
    .bo-mini-btn { text-decoration: none; }
    .why { margin: 0; font-size: 12.5px; color: var(--nx-pending); }
    .stats { display: grid; grid-template-columns: repeat(auto-fit, minmax(160px, 1fr)); gap: 12px; }
    .stat { display: flex; flex-direction: column; gap: 4px; padding: 14px 16px; border-radius: var(--nx-r-4); background: var(--nx-surface-0); border: 1px solid var(--nx-line); }
    .k { font-family: var(--nx-font-mono); font-size: 9.5px; font-weight: 600; letter-spacing: 0.14em; text-transform: uppercase; color: var(--nx-text-dim); }
    .v { font-family: var(--nx-font-display); font-weight: 800; font-size: 24px; letter-spacing: -0.02em; }
    .v.small { font-size: 15px; font-family: var(--nx-font-mono); font-weight: 500; }
    .s { font-size: 11.5px; color: var(--nx-text-dim); }
    .grid { display: grid; grid-template-columns: minmax(0, 1fr) 360px; gap: 18px; align-items: start; }
    @media (max-width: 1180px) { .grid { grid-template-columns: minmax(0, 1fr); } }
    .main, .side { display: flex; flex-direction: column; gap: 16px; min-width: 0; }
    .log { list-style: none; margin: 0 0 12px; padding: 0; display: flex; flex-direction: column; gap: 8px; max-height: 420px; overflow-y: auto; }
    .log li { display: flex; flex-direction: column; gap: 2px; font-family: var(--nx-font-mono); font-size: 11.5px; }
    .line { color: var(--nx-text); }
    .at { color: var(--nx-text-dim); font-size: 10.5px; }
    .proof { display: flex; flex-direction: column; gap: 4px; padding: 10px 12px; margin-bottom: 8px; border-radius: var(--nx-r-2); background: var(--nx-surface-1); font-size: 12px; }
    .hash { font-family: var(--nx-font-mono); font-size: 11px; color: var(--nx-text-mute); }
    .muted { margin: 8px 0 0; font-size: 11.5px; color: var(--nx-text-dim); }
    .everyone { display: flex; flex-direction: column; gap: 6px; }
    .everyone p { margin: 0; font-size: 13px; line-height: 1.5; color: var(--nx-text-mute); }
    .everyone .muted { font-size: 11.5px; color: var(--nx-text-dim); }
    .everyone .total { font-family: var(--nx-font-display); font-weight: 700; font-size: 16px; color: var(--nx-text); }
    .bo-input.area { height: auto; min-height: 76px; padding: 10px 13px; resize: vertical; line-height: 1.45; font-family: var(--nx-font-ui); }
    .skeleton { height: 420px; border-radius: var(--nx-r-4); background: var(--nx-surface-1); opacity: 0.5; }
    .empty { display: flex; flex-direction: column; align-items: center; gap: 8px; padding: 60px 0; color: var(--nx-text-dim); text-align: center; }
    .empty p { margin: 0; font-size: 14px; color: var(--nx-text); }
  `,
})
export class RaffleConsoleComponent {
  private readonly repository = inject(RafflesRepository);
  private readonly raffleId = inject(ActivatedRoute).snapshot.paramMap.get('id') ?? '';

  protected readonly limits = RAFFLE_LIMITS;
  protected readonly state = signal<LoadState>('loading');
  protected readonly loadError = signal('');
  protected readonly raffle = signal<Raffle | null>(null);
  protected readonly entries = signal<RaffleEntry[]>([]);
  protected readonly cursor = signal<QueryDocumentSnapshot<DocumentData> | null>(null);
  protected readonly entriesLoading = signal(false);
  protected readonly entriesError = signal('');
  protected readonly contacts = signal<ReadonlyMap<string, RaffleContact>>(new Map());
  protected readonly busy = signal(false);
  protected readonly dialog = signal<Dialog>(null);
  protected readonly dialogError = signal<string | null>(null);
  protected readonly reason = signal('');
  protected readonly notice = signal('');
  /** Relógio de minuto: o botão de sortear libera sozinho quando o prazo vence. */
  private readonly now = signal(Date.now());
  private noticeTimer: ReturnType<typeof setTimeout> | null = null;
  /** A tabela de participantes só carrega com entradas (`signup`, `selected`), quando o doc chega. */
  private entriesStarted = false;

  protected readonly everyoneNotice = EVERYONE_NOTICE;
  protected readonly everyone = computed(() => this.raffle()?.entryMode === 'everyone');
  protected readonly noSignup = computed(() => {
    const r = this.raffle();
    return r ? isNoSignupMode(r.entryMode) : false;
  });
  protected readonly entrantsLine = computed(() => {
    const r = this.raffle();
    return r ? everyoneEntrantsLine(r) : null;
  });
  protected readonly winnersTotal = computed(() => totalWinners(this.raffle()?.prizes ?? []));
  protected readonly skipped = computed(() => skippedCount(this.raffle()?.log ?? []));
  protected readonly names = computed(() => logNames(this.raffle() ?? { prizes: [], winners: [], alternatesList: [] }));
  protected readonly drawBlocked = computed(() => {
    const r = this.raffle();
    return r ? drawBlockReason(r, this.now()) : null;
  });
  protected readonly drawDescription = computed(() => {
    const r = this.raffle();
    return r ? drawDescription(r) : '';
  });
  protected readonly dialogWinnerName = computed(() => {
    const d = this.dialog();
    if (!d || d.kind === 'draw') return '';
    return this.contacts().get(d.winner.uid)?.displayName ?? d.winner.publicName;
  });
  /** Modalidade + uids de ganhadores e suplentes: muda só quando o sorteio muda de resultado. */
  private readonly resultKey = computed(() => {
    const r = this.raffle();
    if (!r || (r.winners.length === 0 && r.alternatesList.length === 0)) return '';
    const uids = [...r.winners.map((w) => w.uid), ...r.alternatesList.map((a) => a.uid)].sort().join(',');
    return `${r.entryMode}|${uids}`;
  });

  constructor() {
    const destroyRef = inject(DestroyRef);
    const unsubscribe = this.repository.watch(
      this.raffleId,
      (raffle) => {
        this.raffle.set(raffle);
        this.state.set(raffle ? 'ok' : 'missing');
        if (raffle && raffle.entryMode !== 'everyone' && !this.entriesStarted) {
          this.entriesStarted = true;
          void this.loadEntries();
        }
      },
      (error) => {
        this.loadError.set(`Não foi possível carregar o sorteio. ${raffleErrorMessage(error)}`);
        this.state.set('error');
      },
    );
    const clock = setInterval(() => this.now.set(Date.now()), 30_000);
    destroyRef.onDestroy(() => {
      unsubscribe();
      clearInterval(clock);
      if (this.noticeTimer !== null) clearTimeout(this.noticeTimer);
    });
    // Contato (nome completo, Instagram, telefone) de quem ganhou, para a entrega.
    effect(() => {
      const key = this.resultKey();
      if (!key) return;
      const [mode, uids] = key.split('|') as [EntryMode, string];
      void this.loadContacts(mode, uids.split(','));
    });
  }

  private async loadContacts(mode: EntryMode, uids: string[]): Promise<void> {
    try {
      this.contacts.set(await this.repository.contactsOf(this.raffleId, mode, uids));
    } catch {
      // Sem contato a tela segue com o nome público.
    }
  }

  protected async loadEntries(): Promise<void> {
    this.entriesLoading.set(true);
    this.entriesError.set('');
    try {
      const page = await this.repository.entries(this.raffleId, this.cursor());
      this.entries.update((list) => [...list, ...page.entries]);
      this.cursor.set(page.cursor);
    } catch (error) {
      this.entriesError.set(`Não foi possível carregar os participantes. ${raffleErrorMessage(error)}`);
    } finally {
      this.entriesLoading.set(false);
    }
  }

  protected reloadEntries(): void {
    this.entries.set([]);
    this.cursor.set(null);
    void this.loadEntries();
  }

  protected openDialog(dialog: Dialog): void {
    this.dialogError.set(null);
    this.dialog.set(dialog);
  }

  protected openDisqualify(winner: RaffleWinner): void {
    this.reason.set('');
    this.openDialog({ kind: 'disqualify', winner });
  }

  protected closeDialog(): void {
    if (this.busy()) return;
    this.dialog.set(null);
  }

  protected async draw(): Promise<void> {
    await this.run(async () => {
      const { skipped } = await this.repository.draw(this.raffleId);
      return skipped > 0
        ? `Sorteio feito. ${skipped} participante(s) pulado(s) por não cumprir mais um requisito.`
        : 'Sorteio feito. Os ganhadores receberam push.';
    });
  }

  protected async resolve(outcome: 'delivered' | 'disqualified'): Promise<void> {
    const d = this.dialog();
    if (!d || d.kind === 'draw') return;
    const reason = outcome === 'disqualified' ? this.reason().trim() : null;
    await this.run(async () => {
      await this.repository.resolveWinner(this.raffleId, d.winner.slot, outcome, reason);
      return outcome === 'delivered' ? 'Prêmio marcado como entregue.' : 'Ganhador desclassificado. O próximo suplente foi chamado.';
    });
  }

  private async run(action: () => Promise<string>): Promise<void> {
    this.busy.set(true);
    this.dialogError.set(null);
    try {
      const message = await action();
      this.dialog.set(null);
      this.showNotice(message);
    } catch (error) {
      this.dialogError.set(raffleErrorMessage(error));
    } finally {
      this.busy.set(false);
    }
  }

  private showNotice(text: string): void {
    this.notice.set(text);
    if (this.noticeTimer !== null) clearTimeout(this.noticeTimer);
    this.noticeTimer = setTimeout(() => this.notice.set(''), NOTICE_MS);
  }

  protected line(e: Raffle['log'][number]): string {
    return logLine(e, this.names());
  }

  protected time(e: Raffle['log'][number]): string {
    return logTime(e);
  }

  protected link(r: Raffle): string {
    return publicLink(r.id);
  }

  protected date(ms: number | null): string {
    return formatDateTime(ms);
  }

  protected short(hash: string): string {
    return shortHash(hash);
  }

  protected participants(r: Raffle): string {
    return participantsCell(r);
  }

  protected chances(r: Raffle): string {
    return chancesCell(r);
  }

  protected modeLabel(mode: EntryMode): string {
    return ENTRY_MODE_LABELS[mode];
  }

  protected count(n: number): string {
    return n.toLocaleString('pt-BR');
  }

  protected text(event: Event): string {
    return (event.target as HTMLTextAreaElement).value;
  }
}
