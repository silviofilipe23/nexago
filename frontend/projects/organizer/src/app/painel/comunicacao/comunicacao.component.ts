import { ChangeDetectionStrategy, Component, computed, effect, input, signal } from '@angular/core';
import { sendCategoryCommunication } from '../data/organizer-ops.service';
import {
  listCategoryCommunicationsPage,
  type CategoryCommunicationEntry,
} from '../data/category-communications-repository';
import type { QueryDocumentSnapshot } from 'firebase/firestore';
import type { OrganizerTournament } from '../data/tournament.model';
import { getTournament } from '../data/tournaments-repository';
import { OgCardComponent } from '../ui/card.component';
import { OgFormFieldComponent } from '../ui/form-field.component';
import { OgIconComponent } from '../ui/icon.component';
import { OgPageHeaderComponent } from '../ui/page-header.component';
import { OgToggleRowComponent } from '../ui/toggle-row.component';
import { NxSpinnerComponent } from '../../shared/loading/nx-spinner.component';
import {
  MESSAGE_MAX_LENGTH,
  charCountLabel,
  historyCountLabel,
  isNearMessageLimit,
  pushDeliveredLabel,
  sentAtLabel,
} from './comunicacao-labels';

type Audience = 'all' | 'paid' | 'pending';

const AUDIENCE_LABEL: Record<Audience, string> = {
  all: 'Todos os inscritos',
  paid: 'Só confirmados (pagos)',
  pending: 'Só pendentes',
};

interface SentResult {
  pushCount: number;
  pushNoChannel: number;
  pushFailed: number;
  whatsappLinks: Array<{ teamId: string; links: string[] }>;
}

/** Comunicação real com os atletas — espelha `organizer_category_communicate_page.dart`
 *  (Flutter): broadcast por categoria via `sendCategoryCommunication` (push pro elenco
 *  inteiro de cada inscrição — inclusive trio/quarteto e a reserva solo sem dupla — mais os
 *  links de WhatsApp prontos, que o servidor monta a partir dos telefones).
 *  Na cascata o torneio vem da rota (`/painel/eventos/:id/comunicacao`); no nível categoria
 *  (`…/categorias/:catId/comunicacao`) a categoria também vem travada da rota. O histórico de
 *  avisos é persistido pela function em `tournaments/{id}/categoryCommunications` e lido
 *  paginado (`listCategoryCommunicationsPage`); o envio mais recente entra otimista na lista
 *  antes do próximo reload confirmar. */
@Component({
  selector: 'og-comunicacao',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgPageHeaderComponent, OgCardComponent, OgIconComponent, OgFormFieldComponent, OgToggleRowComponent, NxSpinnerComponent],
  styleUrl: './comunicacao.component.scss',
  template: `
    <og-page-header title="Comunicação" [subtitle]="headerSubtitle()" />

    <div class="og-content">
      <div class="og-comm">
        <og-card pad="0" class="og-comm-panel" role="region" aria-label="Novo aviso">
          <header class="og-comm-head">
            <div class="og-card-head-text">
              <div class="og-card-kicker">Broadcast</div>
              <h2 class="og-comm-title">Novo aviso</h2>
            </div>
          </header>

          <div class="og-comm-body">
            @if (loading()) {
              <p class="og-comm-empty">Carregando torneio…</p>
            } @else if (!tournament()) {
              <p class="og-comm-empty">Torneio não encontrado.</p>
            } @else if (categories().length === 0) {
              <p class="og-comm-empty">Este torneio não tem categorias.</p>
            } @else {
              <og-form-field label="Categoria" [forId]="lockedCategoryName() ? '' : 'og-comm-category'">
                @if (lockedCategoryName(); as locked) {
                  <div class="og-comm-fixed">{{ locked }}</div>
                } @else {
                  <div class="og-comm-select-wrap">
                    <select id="og-comm-category" class="og-comm-select" (change)="onCategory($event)">
                      @for (c of categories(); track c.id) {
                        <option [value]="c.id" [selected]="c.id === selectedCategoryId()">{{ c.name }}</option>
                      }
                    </select>
                    <og-icon class="og-comm-select-caret" name="chevronDown" [size]="16" />
                  </div>
                }
              </og-form-field>

              <og-form-field label="Público">
                <div class="og-comm-audiences" role="group" aria-label="Selecionar público">
                  @for (a of audiences; track a) {
                    <button
                      type="button"
                      class="og-comm-audience"
                      [class.active]="audience() === a"
                      [attr.aria-pressed]="audience() === a"
                      (click)="audience.set(a)"
                    >
                      {{ audienceLabel[a] }}
                    </button>
                  }
                </div>
              </og-form-field>

              <div class="og-field">
                <div class="og-comm-label-row">
                  <label class="og-field-label" for="og-comm-message">Mensagem</label>
                  <span class="og-comm-count" [class.near]="nearLimit()" aria-live="polite">{{ charCount() }}</span>
                </div>
                <textarea
                  id="og-comm-message"
                  class="og-comm-textarea"
                  rows="5"
                  [attr.maxlength]="maxLength"
                  placeholder="Ex.: Atenção: os jogos de amanhã começam às 8h. Cheguem 30min antes."
                  [value]="message()"
                  (input)="message.set($any($event.target).value)"
                ></textarea>
              </div>

              <div class="og-comm-push">
                <og-toggle-row
                  title="Enviar push no app"
                  desc="Além dos links de WhatsApp, notifica os atletas no nexaGO."
                  [on]="sendPush()"
                  (toggled)="sendPush.set($event)"
                />
              </div>

              @if (feedback(); as fb) {
                <div class="og-banner" [class.win]="fb.ok" role="status">{{ fb.message }}</div>
              }

              <div class="og-comm-footer">
                <p class="og-comm-footer-hint">O envio gera links individuais de WhatsApp{{ sendPush() ? ' e disparo imediato no app' : '' }}.</p>
                <button type="button" class="og-mini-btn og-mini-btn-primary og-comm-send" [disabled]="sending() || !canSend()" (click)="send()">
                  @if (sending()) {
                    <app-nx-spinner [size]="14" tone="dark" />
                  } @else {
                    <og-icon name="mail" [size]="16" />
                  }
                  {{ sending() ? 'Enviando…' : 'Enviar aviso' }}
                </button>
              </div>
            }
          </div>
        </og-card>

        <div class="og-comm-side">
          @if (lastResult(); as result) {
            <og-card pad="0" class="og-comm-panel" role="region" aria-label="Links de WhatsApp">
              <header class="og-comm-head">
                <div class="og-card-head-text">
                  <div class="og-card-kicker">WhatsApp</div>
                  <h2 class="og-comm-title">Links de conversa</h2>
                </div>
              </header>
              <div class="og-comm-body og-comm-body-tight">
                @if (result.whatsappLinks.length === 0) {
                  <p class="og-comm-empty">Nenhum telefone cadastrado entre os destinatários.</p>
                } @else {
                  <p class="og-comm-hint">Clique pra abrir a conversa já com a mensagem preenchida:</p>
                  <div class="og-comm-links">
                    @for (team of result.whatsappLinks; track team.teamId; let i = $index) {
                      @for (link of team.links; track link; let j = $index) {
                        <a class="og-mini-btn" [href]="link" target="_blank" rel="noopener">
                          <og-icon name="whatsapp" [size]="14" />
                          Inscrição {{ i + 1 }} · atleta {{ j + 1 }}
                        </a>
                      }
                    }
                  </div>
                }
              </div>
            </og-card>
          }

          <og-card pad="0" class="og-comm-panel" role="region" aria-label="Histórico de avisos">
            <header class="og-comm-head og-comm-head-row">
              <div class="og-card-head-text">
                <div class="og-card-kicker">Histórico</div>
                <h2 class="og-comm-title">Avisos enviados</h2>
              </div>
              @if (!historyLoadFailed() || sentLog().length > 0) {
                <span class="og-comm-pill og-comm-count-pill">{{ historyCount() }}</span>
              }
            </header>

            @if (sentLog().length > 0) {
              <ul class="og-comm-history">
                @for (s of sentLog(); track s.id) {
                  <li class="og-comm-aviso">
                    <div class="og-comm-aviso-top">
                      <span class="og-comm-aviso-title">{{ categoryNameOf(s.categoryId) }}</span>
                      <span class="og-comm-aviso-date">{{ sentAt(s.createdAt) }}</span>
                    </div>
                    <p class="og-comm-aviso-body">{{ s.message }}</p>
                    <div class="og-comm-aviso-footer">
                      <span class="og-comm-pill">{{ audienceLabel[s.audience] }}</span>
                      @if (s.sendPush) {
                        <span class="og-comm-pill og-comm-pill-win">Push + WhatsApp</span>
                        <span class="og-comm-aviso-alcance">{{ pushDelivered(s.pushCount) }}</span>
                        @if (s.pushNoChannel + s.pushFailed > 0) {
                          <span class="og-comm-pill og-comm-pill-alert">{{ s.pushNoChannel + s.pushFailed }} sem notificação</span>
                        }
                      } @else {
                        <span class="og-comm-pill">Só WhatsApp</span>
                      }
                    </div>
                  </li>
                }
              </ul>
              @if (historyHasMore()) {
                <div class="og-comm-more">
                  <button type="button" class="og-mini-btn" [disabled]="historyLoading()" (click)="loadMoreHistory()">
                    {{ historyLoading() ? 'Carregando…' : 'Carregar mais' }}
                  </button>
                </div>
              }
            } @else {
              <div class="og-comm-history-empty">
                <span class="og-comm-history-empty-icon" [class.alert]="historyLoadFailed()">
                  <og-icon [name]="historyLoadFailed() ? 'alert' : 'megaphone'" [size]="22" />
                </span>
                @if (historyLoadFailed()) {
                  <p class="og-comm-history-empty-title">Não foi possível carregar o histórico.</p>
                  <p class="og-comm-history-empty-desc">Recarregue a página pra tentar de novo.</p>
                } @else {
                  <p class="og-comm-history-empty-title">Nenhum aviso enviado ainda.</p>
                  <p class="og-comm-history-empty-desc">
                    Os comunicados disparados para as categorias aparecerão aqui com horário, público e canal.
                  </p>
                }
              </div>
            }
          </og-card>
        </div>
      </div>
    </div>
  `,
})
export class ComunicacaoComponent {
  readonly id = input<string>('');
  readonly catId = input<string>('');

  protected readonly audiences: Audience[] = ['all', 'paid', 'pending'];
  protected readonly audienceLabel = AUDIENCE_LABEL;
  protected readonly maxLength = MESSAGE_MAX_LENGTH;

  protected readonly loading = signal(true);
  protected readonly sending = signal(false);
  protected readonly tournament = signal<OrganizerTournament | null>(null);
  protected readonly selectedCategoryId = signal<string | null>(null);
  protected readonly audience = signal<Audience>('all');
  protected readonly message = signal('');
  protected readonly sendPush = signal(true);
  protected readonly feedback = signal<{ ok: boolean; message: string } | null>(null);
  protected readonly lastResult = signal<SentResult | null>(null);
  protected readonly sentLog = signal<CategoryCommunicationEntry[]>([]);
  private readonly historyCursor = signal<QueryDocumentSnapshot | null>(null);
  protected readonly historyHasMore = signal(false);
  protected readonly historyLoading = signal(false);
  protected readonly historyLoadFailed = signal(false);
  private static readonly HISTORY_PAGE_SIZE = 20;

  protected readonly categories = computed(() => this.tournament()?.categories ?? []);

  /** Categoria fixa quando a tela é aberta no nível 3 da cascata (rota da categoria). */
  protected readonly lockedCategoryName = computed<string | null>(() => {
    const cid = this.catId();
    if (!cid) return null;
    return this.categories().find((c) => c.id === cid)?.name ?? null;
  });

  protected readonly headerSubtitle = computed(() => {
    const t = this.tournament();
    if (!t) return 'Aviso em broadcast pros inscritos — push no app + WhatsApp';
    const locked = this.lockedCategoryName();
    return locked ? `${t.name} · categoria ${locked}` : `${t.name} · avisos aos participantes`;
  });

  protected readonly charCount = computed(() => charCountLabel(this.message().length));
  protected readonly nearLimit = computed(() => isNearMessageLimit(this.message().length));
  protected readonly historyCount = computed(() => historyCountLabel(this.sentLog().length, this.historyHasMore()));

  protected readonly canSend = computed(() => this.selectedCategoryId() != null && this.message().trim().length > 0);

  constructor() {
    effect(() => {
      const tid = this.id();
      this.tournament.set(null);
      this.selectedCategoryId.set(null);
      if (!tid) {
        this.loading.set(false);
        return;
      }
      this.loading.set(true);
      void this.load(tid);
    });
  }

  private async load(tid: string): Promise<void> {
    try {
      const tournament = await getTournament(tid);
      this.tournament.set(tournament);
      const cid = this.catId();
      const categories = tournament?.categories ?? [];
      const initial = (cid && categories.some((c) => c.id === cid) ? cid : null) ?? categories[0]?.id ?? null;
      this.selectedCategoryId.set(initial);
    } finally {
      this.loading.set(false);
    }
    try {
      await this.loadHistoryFirstPage(tid);
      this.historyLoadFailed.set(false);
    } catch (e) {
      console.error('Falha ao carregar histórico de avisos', e);
      this.historyLoadFailed.set(true);
    }
  }

  private async loadHistoryFirstPage(tid: string): Promise<void> {
    const page = await listCategoryCommunicationsPage(tid, ComunicacaoComponent.HISTORY_PAGE_SIZE);
    this.sentLog.set(page.items);
    this.historyCursor.set(page.lastCursor);
    this.historyHasMore.set(page.items.length === ComunicacaoComponent.HISTORY_PAGE_SIZE);
  }

  protected async loadMoreHistory(): Promise<void> {
    const tid = this.id();
    const cursor = this.historyCursor();
    if (!tid || !cursor || this.historyLoading()) return;
    this.historyLoading.set(true);
    try {
      const page = await listCategoryCommunicationsPage(tid, ComunicacaoComponent.HISTORY_PAGE_SIZE, cursor);
      this.sentLog.update((log) => [...log, ...page.items]);
      this.historyCursor.set(page.lastCursor);
      this.historyHasMore.set(page.items.length === ComunicacaoComponent.HISTORY_PAGE_SIZE);
      this.historyLoadFailed.set(false);
    } catch (e) {
      console.error('Falha ao carregar mais avisos do histórico', e);
      this.historyLoadFailed.set(true);
    } finally {
      this.historyLoading.set(false);
    }
  }

  protected onCategory(event: Event): void {
    this.selectedCategoryId.set((event.target as HTMLSelectElement).value);
  }

  protected async send(): Promise<void> {
    const tid = this.id();
    const cid = this.selectedCategoryId();
    if (!tid || !cid || !this.canSend() || this.sending()) return;
    this.sending.set(true);
    this.feedback.set(null);
    try {
      const sentAudience = this.audience();
      const sentPush = this.sendPush();
      const sentMessage = this.message().trim();
      const result = await sendCategoryCommunication({
        tournamentId: tid,
        categoryId: cid,
        message: this.message(),
        audience: sentAudience,
        sendPush: sentPush,
      });
      const pushCount = result.pushCount ?? 0;
      const pushNoChannel = result.pushNoChannel ?? 0;
      const pushFailed = result.pushFailed ?? 0;
      const links = result.whatsappLinks ?? [];
      this.lastResult.set({ pushCount, pushNoChannel, pushFailed, whatsappLinks: links });
      const missed = pushNoChannel + pushFailed;
      const missedNote = missed > 0 ? ` · ${missed} sem notificação (avise por WhatsApp)` : '';
      this.feedback.set({
        ok: true,
        message: `Aviso enviado — ${pushCount} push entregue${pushCount === 1 ? '' : 's'}${missedNote}${links.length ? ` · ${links.length} inscriç${links.length === 1 ? 'ão' : 'ões'} com WhatsApp` : ''}.`,
      });
      this.sentLog.update((log) => [
        {
          id: `optimistic-${Date.now()}`,
          categoryId: cid,
          message: sentMessage,
          audience: sentAudience,
          sendPush: sentPush,
          pushCount,
          pushNoChannel,
          pushFailed,
          createdAt: new Date(),
          createdBy: '',
        },
        ...log,
      ]);
      this.message.set('');
    } catch (e) {
      this.feedback.set({ ok: false, message: (e as Error).message || 'Falha ao enviar o aviso.' });
    } finally {
      this.sending.set(false);
    }
  }

  protected sentAt(d: Date): string {
    return sentAtLabel(d);
  }

  protected pushDelivered(count: number): string {
    return pushDeliveredLabel(count);
  }

  protected categoryNameOf(categoryId: string): string {
    return this.categories().find((c) => c.id === categoryId)?.name ?? categoryId;
  }
}
