import { ChangeDetectionStrategy, Component, computed, effect, input, signal } from '@angular/core';
import { ladderInviteMessage, ladderInviteUrl, ladderPublicUrl, whatsAppShareUrl } from '@nexago/ladders';
import { environment } from '../../../environments/environment';
import { spDayKey } from '../data/auto-schedule-preview';
import {
  getLadder,
  listLadderEntries,
  listLadderInvites,
  publishLadderFirstRound,
  removeLadderEntry,
  updateLadder,
  type LadderInvite,
} from '../data/ladders-repository';
import { OgCardComponent } from '../ui/card.component';
import { OgConfirmDialogComponent } from '../ui/confirm-dialog.component';
import { OgIconComponent } from '../ui/icon.component';
import { OgPageHeaderComponent } from '../ui/page-header.component';
import { OgPillComponent } from '../ui/pill.component';
import { friendlyLadderError } from './escada-errors';
import { EscadaHistoricoComponent } from './escada-historico.component';
import { EscadaImportarComponent } from './escada-importar.component';
import { EscadaRodadaComponent } from './escada-rodada.component';
import { deltaLabel, deltaTone } from './escada-rodada.model';
import {
  LADDER_STATUS_LABEL,
  MIN_GROUP_ATHLETES,
  divisionCounts,
  groupPlanLabel,
  formatDayKey,
  ladderSportLabel,
  publishReadiness,
  roundCalendar,
  sortEntries,
  upcomingMondays,
  type GroupPlan,
  type LadderEntry,
  type LadderSummary,
} from './escada.model';

/** Tela do Ranking Escada. No rascunho: importar a lista por divisão, acompanhar os convites e
 *  publicar a 1ª rodada. Com o ranking rodando: o painel da rodada (grupos, agendamento,
 *  placares, W.O., fechar), a lista atual com o último movimento e o histórico das rodadas.
 *
 *  Lê o Firestore direto (leitura pública) e recarrega depois de cada ação, em vez de
 *  escutar: as mudanças aqui são sempre do próprio organizador, por callable. */
type LadderView = 'rodada' | 'lista' | 'historico';

const COPIED_FEEDBACK_MS = 2000;

@Component({
  selector: 'og-escada-detalhe',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [
    OgPageHeaderComponent,
    OgCardComponent,
    OgPillComponent,
    OgConfirmDialogComponent,
    OgIconComponent,
    EscadaImportarComponent,
    EscadaRodadaComponent,
    EscadaHistoricoComponent,
  ],
  template: `
    <og-page-header [title]="ladder()?.name ?? 'Ranking Escada'" [subtitle]="subtitle()">
      @if (ladder(); as l) {
        <a class="og-mini-btn" [href]="publicUrl()" target="_blank" rel="noopener">
          <og-icon name="link" [size]="14" />Página pública
        </a>
      }
      @if (ladder()?.status === 'draft') {
        <button
          type="button"
          class="og-mini-btn og-mini-btn-primary"
          [disabled]="!readiness().canPublish || publishing()"
          (click)="confirmingPublish.set(true)"
        >
          Publicar 1ª rodada
        </button>
      }
    </og-page-header>

    <div class="og-content">
      @if (loading()) {
        <og-card><div class="og-skeleton-line" style="width:100%"></div></og-card>
      } @else if (loadError(); as msg) {
        <div class="og-alert" role="alert">{{ msg }}</div>
      } @else if (ladder(); as l) {
        @if (notice(); as msg) {
          <div class="og-banner win" role="status">{{ msg }}</div>
        }
        @if (actionError(); as msg) {
          <div class="og-alert" role="alert">{{ msg }}</div>
        }

        @if (l.status === 'draft') {
          @if (readiness().blocker; as blocker) {
            <div class="og-banner">{{ blocker }}</div>
          } @else {
            <div class="og-banner">
              Pronto para publicar. Publique até <strong>{{ formatDay(calendar().publishBy) }}</strong>: os grupos recebem o aviso e o
              prazo para propor data começa a contar em {{ formatDay(l.firstRoundStartsOn) }}.
              @for (w of readiness().warnings; track w) {
                <div class="og-escada-warn">{{ w }}</div>
              }
            </div>
          }
        }

        @if (l.status === 'draft') {
          <og-card title="Data da 1ª rodada" pad="sm">
            <div class="og-escada-date">
              <select class="og-select-el" aria-label="Início da 1ª rodada" (change)="startDraft.set($any($event.target).value)">
                @for (m of mondays(); track m) {
                  <option [value]="m" [selected]="m === (startDraft() || l.firstRoundStartsOn)">{{ formatDay(m) }}</option>
                }
              </select>
              <button
                type="button"
                class="og-mini-btn"
                [disabled]="savingDate() || !startDraft() || startDraft() === l.firstRoundStartsOn"
                (click)="saveStartDate()"
              >
                {{ savingDate() ? 'Salvando…' : 'Trocar data' }}
              </button>
            </div>
          </og-card>
        }

        <div class="og-escada-stats">
          @for (c of counts(); track c.division.id) {
            <og-card [title]="c.division.label" pad="sm">
              <div class="og-escada-stat-row">
                <span><strong>{{ c.active }}</strong> com conta</span>
                <span><strong>{{ c.invited }}</strong> convites</span>
                @if (l.status === 'draft') {
                  <span>{{ planLabel(c.plan) }}</span>
                  @if (c.plan.idle > 0 && c.active >= 4) {
                    <span>{{ c.plan.idle }} fora da rodada</span>
                  }
                }
              </div>
            </og-card>
          }
        </div>

        @if (l.divisions.length > 1) {
          <div class="og-escada-tabs" role="tablist">
            @for (d of l.divisions; track d.id) {
              <button type="button" class="og-chip" role="tab" [class.active]="d.id === divisionId()" [attr.aria-selected]="d.id === divisionId()" (click)="divisionId.set(d.id)">
                {{ d.label }}
              </button>
            }
          </div>
        }

        @if (l.status !== 'draft') {
          <div class="og-escada-tabs" role="tablist" aria-label="Seções do ranking">
            @for (v of views(); track v.key) {
              <button type="button" class="og-chip" role="tab" [class.active]="v.key === view()" [attr.aria-selected]="v.key === view()" (click)="chosenView.set(v.key)">
                {{ v.label }}
              </button>
            }
          </div>
          @if (division(); as d) {
            @if (view() === 'rodada') {
              <og-escada-rodada [ladder]="l" [divisionId]="d.id" [entries]="entries()" (closed)="onRoundClosed($event)" />
            } @else if (view() === 'historico') {
              <og-escada-historico [ladder]="l" [divisionId]="d.id" />
            }
          }
        }

        @if (l.status === 'draft' && division(); as d) {
          <og-escada-importar [ladderId]="l.id" [division]="d" [takenUids]="takenUids()" (imported)="onImported($event)" />
        }

        @if (l.status === 'draft' || view() === 'lista') {
        <og-card [title]="'Lista · ' + (division()?.label ?? '')" pad="0">
          <div class="og-table-head">
            <span style="width:56px">Pos.</span>
            <span style="flex:1">Atleta</span>
            <span style="width:90px">Categoria</span>
            <span style="width:150px">Situação</span>
            @if (l.status !== 'draft') {
              <span style="width:110px">Última rodada</span>
            }
            @if (l.status === 'draft') {
              <span style="width:96px"></span>
            }
          </div>
          <div class="og-table-body">
            @for (e of divisionEntries(); track e.id) {
              <div class="og-row">
                <span style="width:56px" class="og-escada-pos">{{ e.position ? e.position + 'º' : '—' }}</span>
                <span style="flex:1" class="og-escada-name">{{ e.name }}</span>
                <span style="width:90px" class="og-escada-cat">{{ e.category }}</span>
                <span style="width:150px">
                  <og-pill [tone]="statusTone(e)">{{ statusLabel(e) }}</og-pill>
                </span>
                @if (l.status !== 'draft') {
                  <span style="width:110px">
                    @if (lastMove(e); as m) {
                      <og-pill [tone]="m.tone">{{ m.label }}</og-pill>
                    } @else {
                      <span class="og-escada-cat">—</span>
                    }
                  </span>
                }
                @if (l.status === 'draft') {
                  <span style="width:96px">
                    <button type="button" class="og-ghost-btn" [disabled]="busyEntry() === e.id" (click)="remove(e)">Remover</button>
                  </span>
                }
              </div>
            } @empty {
              <p class="og-empty">Nenhum atleta nesta divisão ainda. Cole a lista acima para começar.</p>
            }
          </div>
        </og-card>
        }

        @if ((l.status === 'draft' || l.status === 'running') && invites().length > 0) {
          <og-card title="Convites pendentes">
            <p class="og-escada-note">
              Estes atletas ainda não têm conta vinculada. Mande o link de cada um: quem abre cria a conta e aceita o convite.
              @if (l.status === 'draft') {
                Quem não aceitar até a publicação da 1ª rodada perde a posição importada e, quando aceitar, entra no fim da
                lista.
              } @else {
                A 1ª rodada já saiu: quem aceitar agora entra no fim da lista e ganha um grupo na próxima rodada.
              }
            </p>
            <ul class="og-escada-invites">
              @for (i of invites(); track i.token) {
                <li>
                  <span class="og-escada-invite-name">{{ i.name }}</span>
                  <button
                    type="button"
                    class="og-mini-btn"
                    [attr.aria-label]="'Copiar o link de convite de ' + i.name"
                    (click)="copyInvite(i)"
                  >
                    <og-icon name="copy" [size]="14" />{{ copiedToken() === i.token ? 'Copiado' : 'Copiar link' }}
                  </button>
                  <a
                    class="og-mini-btn"
                    [href]="inviteWhatsApp(i)"
                    target="_blank"
                    rel="noopener"
                    [attr.aria-label]="'Mandar o convite de ' + i.name + ' no WhatsApp'"
                  >
                    <og-icon name="whatsapp" [size]="14" />WhatsApp
                  </a>
                </li>
              }
            </ul>
          </og-card>
        }
      }
    </div>

    @if (confirmingPublish()) {
      <og-confirm-dialog
        title="Publicar a 1ª rodada?"
        [message]="publishMessage()"
        confirmLabel="Publicar"
        [busy]="publishing()"
        [error]="publishError()"
        (confirmed)="publish()"
        (cancelled)="confirmingPublish.set(false)"
      />
    }
  `,
  styles: `
    .og-escada-stats {
      display: grid;
      grid-template-columns: repeat(auto-fit, minmax(220px, 1fr));
      gap: 12px;
    }
    .og-escada-stat-row {
      display: flex;
      gap: 16px;
      flex-wrap: wrap;
      font-family: var(--nx-font-ui);
      font-size: 13px;
      color: var(--nx-text-mute);
    }
    .og-escada-stat-row strong {
      color: var(--nx-text);
    }
    .og-escada-date {
      display: flex;
      gap: 8px;
      align-items: center;
    }
    .og-escada-date .og-select-el {
      max-width: 260px;
    }
    .og-escada-tabs {
      display: flex;
      gap: 6px;
    }
    .og-escada-warn {
      margin-top: 6px;
    }
    .og-escada-pos {
      font-family: var(--nx-font-mono);
      font-size: 12px;
      color: var(--nx-text-dim);
    }
    .og-escada-name {
      font-family: var(--nx-font-ui);
      font-size: 13px;
      color: var(--nx-text);
    }
    .og-escada-cat {
      font-family: var(--nx-font-mono);
      font-size: 12px;
      color: var(--nx-text-mute);
    }
    .og-escada-note {
      margin: 0 0 12px;
      font-family: var(--nx-font-ui);
      font-size: 13px;
      line-height: 1.55;
      color: var(--nx-text-mute);
    }
    .og-escada-invites {
      margin: 0;
      padding: 0;
      list-style: none;
      display: flex;
      flex-direction: column;
      font-family: var(--nx-font-ui);
      font-size: 13px;
      color: var(--nx-text);
    }
    .og-escada-invites li {
      display: flex;
      align-items: center;
      gap: 8px;
      padding: 8px 0;
    }
    .og-escada-invites li + li {
      border-top: 1px solid var(--nx-line);
    }
    .og-escada-invite-name {
      flex: 1 1 auto;
      min-width: 0;
      overflow: hidden;
      text-overflow: ellipsis;
      white-space: nowrap;
    }
  `,
})
export class EscadaDetalheComponent {
  /** Vem da rota (`withComponentInputBinding`). */
  readonly ladderId = input<string>('');

  protected readonly ladder = signal<LadderSummary | null>(null);
  protected readonly entries = signal<LadderEntry[]>([]);
  protected readonly invites = signal<LadderInvite[]>([]);
  protected readonly loading = signal(true);
  protected readonly loadError = signal<string | null>(null);
  protected readonly notice = signal<string | null>(null);
  /** Erro de uma ação (remover, trocar data): fica acima da lista, sem esconder a tela. */
  protected readonly actionError = signal<string | null>(null);
  protected readonly divisionId = signal('');
  /** Seção com o ranking rodando; `null` segue o padrão do status (rodada ou lista). */
  protected readonly chosenView = signal<LadderView | null>(null);
  protected readonly view = computed<LadderView>(() => {
    const running = this.ladder()?.status === 'running';
    const chosen = this.chosenView();
    if (chosen && (chosen !== 'rodada' || running)) return chosen;
    return running ? 'rodada' : 'lista';
  });
  protected readonly views = computed(() => {
    const l = this.ladder();
    const list: { key: LadderView; label: string }[] = [];
    if (l?.status === 'running') list.push({ key: 'rodada', label: `Rodada ${l.currentRound}` });
    list.push({ key: 'lista', label: 'Lista' }, { key: 'historico', label: 'Histórico' });
    return list;
  });
  protected readonly busyEntry = signal<string | null>(null);
  /** Convite cujo link acabou de ir para a área de transferência. */
  protected readonly copiedToken = signal<string | null>(null);
  protected readonly publicUrl = computed(() => ladderPublicUrl(environment.athleteAppUrl, this.ladderId()));
  protected readonly confirmingPublish = signal(false);
  protected readonly publishing = signal(false);
  protected readonly publishError = signal<string | null>(null);

  private readonly today = spDayKey(new Date());
  protected readonly startDraft = signal('');
  protected readonly savingDate = signal(false);
  /** As próximas segundas, mais a data atual do rascunho se ela já tiver passado (para o
   *  select mostrar o valor gravado em vez de cair na primeira opção). */
  protected readonly mondays = computed(() => {
    const next = upcomingMondays(this.today, 16);
    const current = this.ladder()?.firstRoundStartsOn ?? '';
    return current && !next.includes(current) ? [current, ...next] : next;
  });

  protected readonly division = computed(() => {
    const l = this.ladder();
    return l?.divisions.find((d) => d.id === this.divisionId()) ?? l?.divisions[0] ?? null;
  });
  protected readonly divisionEntries = computed(() =>
    sortEntries(this.entries().filter((e) => e.divisionId === this.division()?.id && (e.status === 'active' || e.status === 'invited'))),
  );
  protected readonly takenUids = computed(() =>
    this.divisionEntries()
      .map((e) => e.uid)
      .filter((uid): uid is string => !!uid),
  );
  protected readonly counts = computed(() => {
    const l = this.ladder();
    return l ? divisionCounts(l, this.entries()) : [];
  });
  protected readonly readiness = computed(() => {
    const l = this.ladder();
    return l ? publishReadiness(l, this.entries(), this.today) : { canPublish: false, blocker: null, warnings: [] };
  });
  protected readonly calendar = computed(() => {
    const l = this.ladder();
    return roundCalendar(l?.firstRoundStartsOn ?? this.today, l?.roundDurationDays ?? 21);
  });
  protected readonly subtitle = computed(() => {
    const l = this.ladder();
    if (!l) return '';
    const status = LADDER_STATUS_LABEL[l.status];
    const round = l.currentRound > 0 ? ` · Rodada ${l.currentRound}` : ` · 1ª rodada em ${formatDayKey(l.firstRoundStartsOn)}`;
    return `${ladderSportLabel(l.sport)} · ${status}${round}`;
  });
  protected readonly publishMessage = computed(() => {
    const plans = this.counts()
      .filter((c) => c.active >= MIN_GROUP_ATHLETES)
      .map((c) => `${c.division.label}: ${groupPlanLabel(c.plan)}`)
      .join('; ');
    const warnings = this.readiness().warnings.join(' ');
    return (
      `Os grupos são montados pela lista de agora (${plans}) e cada atleta recebe o aviso. ` +
      `Depois disso a lista inicial não muda mais. ${warnings}`
    ).trim();
  });

  constructor() {
    effect(() => {
      const id = this.ladderId();
      if (!id) {
        this.loading.set(false);
        return;
      }
      void this.load(id);
    });
  }

  protected lastMove(e: LadderEntry): { label: string; tone: 'green' | 'red' | 'dim' | 'yellow' | 'orange' } | null {
    const last = e.history[e.history.length - 1];
    if (!last) return null;
    if (last.outcome === 'idle') return { label: 'Sem grupo', tone: 'dim' };
    const delta = last.delta ?? 0;
    return { label: `${last.walkover ? 'W.O. ' : ''}${deltaLabel(delta)}`, tone: deltaTone(delta) };
  }

  protected async onRoundClosed(out: { closedRound: number; nextRound: number | null }): Promise<void> {
    this.actionError.set(null);
    this.notice.set(
      out.nextRound == null
        ? `Rodada ${out.closedRound} fechada. Era a última: o ranking foi encerrado com a lista final.`
        : `Rodada ${out.closedRound} fechada. A rodada ${out.nextRound} foi publicada e os atletas foram avisados.`,
    );
    await this.reload(this.ladderId()).catch(() => undefined);
  }

  protected formatDay(key: string): string {
    return formatDayKey(key);
  }

  protected planLabel(plan: GroupPlan): string {
    const label = groupPlanLabel(plan);
    return label.charAt(0).toUpperCase() + label.slice(1);
  }

  protected statusLabel(e: LadderEntry): string {
    if (e.status === 'invited') return 'Convite pendente';
    if (e.position == null) return 'Novato · próxima rodada';
    return 'Com conta';
  }

  protected statusTone(e: LadderEntry): 'green' | 'yellow' | 'dim' {
    if (e.status === 'invited') return 'yellow';
    return e.position == null ? 'dim' : 'green';
  }

  private async load(id: string): Promise<void> {
    this.loading.set(true);
    this.loadError.set(null);
    try {
      await this.reload(id);
    } catch (e) {
      this.loadError.set(friendlyLadderError(e, 'Não foi possível carregar o ranking.'));
    } finally {
      this.loading.set(false);
    }
  }

  private async reload(id: string): Promise<void> {
    const [ladder, entries] = await Promise.all([getLadder(id), listLadderEntries(id)]);
    if (!ladder) {
      this.loadError.set('Ranking não encontrado.');
      return;
    }
    this.ladder.set(ladder);
    this.entries.set(entries);
    if (!ladder.divisions.some((d) => d.id === this.divisionId())) this.divisionId.set(ladder.divisions[0]?.id ?? '');
    // Os tokens só o servidor lê: a callable confere que quem pede é o gestor.
    if ((ladder.status === 'draft' || ladder.status === 'running') && entries.some((e) => e.status === 'invited')) {
      this.invites.set((await listLadderInvites(id).catch(() => ({ invites: [] }))).invites);
    } else {
      this.invites.set([]);
    }
  }

  protected async onImported(out: { imported: number; invites: LadderInvite[] }): Promise<void> {
    const invited = out.invites.length;
    this.notice.set(
      `${out.imported} ${out.imported === 1 ? 'atleta importado' : 'atletas importados'}` +
        (invited > 0 ? `, ${invited} ${invited === 1 ? 'como convite' : 'como convites'}.` : '.'),
    );
    await this.reload(this.ladderId()).catch(() => undefined);
  }

  private inviteUrl(invite: LadderInvite): string {
    return ladderInviteUrl(environment.athleteAppUrl, this.ladderId(), invite.token);
  }

  protected inviteWhatsApp(invite: LadderInvite): string {
    const ladder = this.ladder();
    return whatsAppShareUrl(ladderInviteMessage(invite.name, ladder?.name ?? 'Ranking Escada', this.inviteUrl(invite)));
  }

  protected async copyInvite(invite: LadderInvite): Promise<void> {
    try {
      await navigator.clipboard.writeText(this.inviteUrl(invite));
      this.copiedToken.set(invite.token);
      setTimeout(() => {
        if (this.copiedToken() === invite.token) this.copiedToken.set(null);
      }, COPIED_FEEDBACK_MS);
    } catch {
      // Clipboard negado (contexto inseguro, permissão): o botão do WhatsApp segue levando o link.
      this.copiedToken.set(null);
    }
  }

  protected async remove(entry: LadderEntry): Promise<void> {
    this.busyEntry.set(entry.id);
    this.notice.set(null);
    this.actionError.set(null);
    try {
      await removeLadderEntry(this.ladderId(), entry.id);
      await this.reload(this.ladderId());
    } catch (e) {
      this.actionError.set(friendlyLadderError(e, 'Não foi possível remover o atleta.'));
    } finally {
      this.busyEntry.set(null);
    }
  }

  protected async saveStartDate(): Promise<void> {
    const key = this.startDraft();
    if (!key) return;
    this.savingDate.set(true);
    this.notice.set(null);
    this.actionError.set(null);
    try {
      await updateLadder(this.ladderId(), { firstRoundStartsOn: key });
      this.startDraft.set('');
      this.notice.set(`Data da 1ª rodada trocada para ${formatDayKey(key)}.`);
      await this.reload(this.ladderId());
    } catch (e) {
      this.actionError.set(friendlyLadderError(e, 'Não foi possível trocar a data.'));
    } finally {
      this.savingDate.set(false);
    }
  }

  protected async publish(): Promise<void> {
    this.publishing.set(true);
    this.publishError.set(null);
    try {
      await publishLadderFirstRound(this.ladderId());
      this.confirmingPublish.set(false);
      this.notice.set('1ª rodada publicada. Os atletas foram avisados e os grupos já podem combinar a data.');
      await this.reload(this.ladderId());
    } catch (e) {
      this.publishError.set(friendlyLadderError(e, 'Não foi possível publicar a rodada. Tente de novo em instantes.'));
    } finally {
      this.publishing.set(false);
    }
  }
}
