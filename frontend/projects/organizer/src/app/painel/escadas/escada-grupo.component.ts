import { ChangeDetectionStrategy, Component, computed, effect, input, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import {
  fixLadderGroupDate,
  getLadder,
  getLadderGroup,
  setLadderGroupResult,
  setLadderManualOrder,
  setLadderWalkover,
  type LadderGameInput,
} from '../data/ladders-repository';
import { OgCardComponent } from '../ui/card.component';
import { OgConfirmDialogComponent } from '../ui/confirm-dialog.component';
import { OgPageHeaderComponent } from '../ui/page-header.component';
import { OgPillComponent } from '../ui/pill.component';
import { friendlyLadderError } from './escada-errors';
import { addDaysKey, formatDayKey, type LadderSummary } from './escada.model';
import {
  CONTEST_WINDOW_MS,
  FIXED_BY_LABEL,
  WALKOVER_REASON_LABEL,
  athleteName,
  deltaLabel,
  deltaTone,
  draftFromGame,
  draftKind,
  formatDateTime,
  gameScoreText,
  groupSituation,
  hasWalkover,
  moveInOrder,
  resultPayload,
  roundDeadlines,
  standingsPreview,
  storedResultPayload,
  type GameDraft,
  type LadderGroup,
  type LadderProposal,
  type StandingSource,
} from './escada-rodada.model';

const SOURCE_NOTE: Record<StandingSource, string> = {
  computed: 'Calculada pelo placar: vitórias, saldo de games, desempate registrado e, por último, a posição no início da rodada.',
  manual: 'Ordem imposta pelo organizador. Vale no fechamento no lugar do placar.',
  walkover: 'Com W.O., o grupo não joga nesta rodada: quem levou W.O. desce 2 grupos e os outros ficam onde estão.',
  not_played: 'Sem placar ainda. Se fechar assim, o grupo fica como não jogado e todos permanecem.',
  final: 'Classificação gravada no fechamento da rodada.',
};

type DraftField = 'a' | 'b' | 'tbA' | 'tbB';

/** Tela de um grupo da rodada: atletas e W.O., agendamento (fixar data), placar (lançar,
 *  confirmar ou corrigir a contestação) e a classificação que o fechamento vai aplicar,
 *  com a ordem manual. Tudo por `ladderOrganizerAction`; o servidor recusa mudanças depois
 *  do fechamento, e a tela fica só leitura. */
@Component({
  selector: 'og-escada-grupo',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [RouterLink, OgPageHeaderComponent, OgCardComponent, OgPillComponent, OgConfirmDialogComponent],
  template: `
    <og-page-header [title]="title()" [subtitle]="subtitle()">
      <a class="og-mini-btn" [routerLink]="['/painel/escadas', ladderId()]">Voltar à rodada</a>
    </og-page-header>

    <div class="og-content">
      @if (loading()) {
        <og-card><div class="og-skeleton-line" style="width:100%"></div></og-card>
      } @else if (loadError(); as msg) {
        <div class="og-alert" role="alert">{{ msg }}</div>
      } @else if (group(); as g) {
        @if (notice(); as msg) {
          <div class="og-banner win" role="status">{{ msg }}</div>
        }
        @if (actionError(); as msg) {
          <div class="og-alert" role="alert">{{ msg }}</div>
        }
        @if (g.status === 'closed') {
          <div class="og-banner">Esta rodada já fechou. O grupo fica só para consulta.</div>
        } @else if (g.resultStatus === 'contested' && !walkover()) {
          <div class="og-banner">{{ contestText() }}</div>
        }

        <og-card title="Atletas" pad="0">
          <div class="og-table-head">
            <span style="width:44px">#</span>
            <span style="flex:1">Atleta</span>
            <span style="width:70px">Cat.</span>
            <span style="width:260px">Situação</span>
            @if (editable()) {
              <span style="width:120px"></span>
            }
          </div>
          <div class="og-table-body">
            @for (a of g.athletes; track a.uid; let i = $index) {
              <div class="og-row">
                <span style="width:44px" class="og-grupo-mono">p{{ i + 1 }}</span>
                <span style="flex:1" class="og-grupo-name">
                  {{ a.name }}
                  @if (a.uid === g.responsibleId) {
                    <span class="og-grupo-tag">marca o jogo</span>
                  }
                  @if (i === 0) {
                    <span class="og-grupo-tag">desempata a data</span>
                  }
                </span>
                <span style="width:70px" class="og-grupo-mono">{{ a.category }}</span>
                <span style="width:260px">
                  @if (walkoverReason(a.uid); as reason) {
                    <og-pill tone="red">W.O.</og-pill>
                    <span class="og-grupo-dim og-grupo-reason">{{ reason }}</span>
                  } @else {
                    <og-pill tone="dim">No grupo</og-pill>
                  }
                </span>
                @if (editable()) {
                  <span style="width:120px">
                    @if (walkoverReason(a.uid)) {
                      <button type="button" class="og-ghost-btn" [disabled]="busy()" (click)="setWalkover(a.uid, false)">Anular W.O.</button>
                    } @else {
                      <button type="button" class="og-ghost-btn" [disabled]="busy()" (click)="walkoverTarget.set(a.uid)">Dar W.O.</button>
                    }
                  </span>
                }
              </div>
            }
          </div>
        </og-card>

        <og-card title="Agendamento" [kicker]="scheduleKicker()">
          @if (g.proposals.length === 0) {
            @if (g.resultStatus !== 'none') {
              <p class="og-grupo-note">O placar foi lançado sem data registrada no app.</p>
            } @else {
              <p class="og-grupo-note">Ninguém propôs data ainda. Quem marca é {{ name(g.responsibleId) }}.</p>
            }
          }
          <div class="og-grupo-proposals">
            @for (p of g.proposals; track p.id) {
              <div class="og-grupo-proposal" [class.fixed]="g.fixed?.proposalId === p.id">
                <div class="og-grupo-proposal-head">
                  <strong>{{ when(p.startsAtMs) }}</strong>
                  @if (p.place) {
                    <span>· {{ p.place }}</span>
                  }
                  <span class="og-grupo-dim">proposta de {{ name(p.by) }}</span>
                  @if (g.fixed?.proposalId === p.id) {
                    <og-pill tone="green">Data marcada · {{ fixedByLabel() }}</og-pill>
                  }
                </div>
                <div class="og-grupo-answers">
                  @for (a of g.athletes; track a.uid) {
                    <span class="og-grupo-answer" [class.yes]="answer(p, a.uid) === 'yes'" [class.no]="answer(p, a.uid) === 'no'">
                      {{ answerMark(p, a.uid) }} {{ a.name }}
                    </span>
                  }
                </div>
                @if (editable() && !walkover() && g.fixed?.proposalId !== p.id) {
                  <button type="button" class="og-mini-btn" [disabled]="busy()" (click)="fixDate(p)">Fixar esta data</button>
                }
              </div>
            }
          </div>
        </og-card>

        <og-card title="Placar" [kicker]="resultKicker()">
          @if (walkover() && g.status === 'open') {
            <p class="og-grupo-note">Com W.O. no grupo, o placar não conta nesta rodada. Anule o W.O. para lançar o placar.</p>
          }
          <div class="og-grupo-games">
            @for (game of g.games; track $index; let i = $index) {
              <div class="og-grupo-game">
                <span class="og-grupo-game-label">Jogo {{ i + 1 }}</span>
                <span class="og-grupo-side">{{ name(game.sideA[0]) }} + {{ name(game.sideA[1]) }}</span>
                @if (scoreEditable()) {
                  <span class="og-grupo-score">
                    @if (kind(i) !== 'super_tiebreak') {
                      <input class="og-input-el" inputmode="numeric" maxlength="2" [attr.aria-label]="'Jogo ' + (i + 1) + ', games do lado A'" [value]="drafts()[i]?.a ?? ''" (input)="setDraft(i, 'a', $any($event.target).value)" />
                      <span>×</span>
                      <input class="og-input-el" inputmode="numeric" maxlength="2" [attr.aria-label]="'Jogo ' + (i + 1) + ', games do lado B'" [value]="drafts()[i]?.b ?? ''" (input)="setDraft(i, 'b', $any($event.target).value)" />
                    }
                    @if (kind(i) !== 'games') {
                      <span class="og-grupo-dim">tie-break</span>
                      <input class="og-input-el" inputmode="numeric" maxlength="2" [attr.aria-label]="'Jogo ' + (i + 1) + ', tie-break do lado A'" [value]="drafts()[i]?.tbA ?? ''" (input)="setDraft(i, 'tbA', $any($event.target).value)" />
                      <span>×</span>
                      <input class="og-input-el" inputmode="numeric" maxlength="2" [attr.aria-label]="'Jogo ' + (i + 1) + ', tie-break do lado B'" [value]="drafts()[i]?.tbB ?? ''" (input)="setDraft(i, 'tbB', $any($event.target).value)" />
                    }
                  </span>
                } @else {
                  <span class="og-grupo-score og-grupo-mono">{{ score(game) }}</span>
                }
                <span class="og-grupo-side">{{ name(game.sideB[0]) }} + {{ name(game.sideB[1]) }}</span>
                @if (scoreEditable()) {
                  <label class="og-grupo-check">
                    <input type="checkbox" [checked]="drafts()[i]?.interrupted ?? false" (change)="setInterrupted(i, $any($event.target).checked)" />
                    Interrompido
                  </label>
                }
                @if (game.sitsOut) {
                  <span class="og-grupo-dim">folga: {{ name(game.sitsOut) }}</span>
                }
              </div>
            }
          </div>
          @if (scoreEditable()) {
            <p class="og-grupo-note">
              Set único. Interrompido (acabou o horário da quadra): vale o placar parcial, vence quem fez mais games e o empate não dá
              vitória a ninguém.
            </p>
            @if (resultError(); as msg) {
              <div class="og-alert" role="alert">{{ msg }}</div>
            }
            <div class="og-grupo-buttons">
              @if (g.resultStatus === 'reported' || g.resultStatus === 'contested') {
                <button type="button" class="og-mini-btn" [disabled]="busy()" (click)="confirmReported()">Confirmar placar lançado</button>
              }
              <button type="button" class="og-mini-btn og-mini-btn-primary" [disabled]="busy()" (click)="saveResult()">
                {{ g.resultStatus === 'none' ? 'Lançar placar' : 'Salvar correção' }}
              </button>
            </div>
          }
        </og-card>

        <og-card title="Classificação" [kicker]="g.status === 'open' ? 'prévia do fechamento' : ''" pad="0">
          <p class="og-grupo-note og-grupo-pad">{{ sourceNote() }}</p>
          @for (tie of preview().unresolvedTies; track $index) {
            <p class="og-grupo-note og-grupo-pad">
              {{ names(tie) }} empataram em vitórias e saldo, sem desempate registrado no app. Fica na frente quem estava mais bem
              posicionado no início da rodada, a menos que você imponha a ordem.
            </p>
          }
          <div class="og-table-head">
            <span style="width:56px">Pos.</span>
            <span style="flex:1">Atleta</span>
            <span style="width:60px">V</span>
            <span style="width:70px">Saldo</span>
            <span style="width:110px">Movimento</span>
            @if (editingOrder()) {
              <span style="width:90px"></span>
            }
          </div>
          <div class="og-table-body">
            @if (editingOrder()) {
              @for (uid of orderDraft(); track uid; let i = $index, last = $last) {
                <div class="og-row">
                  <span style="width:56px" class="og-grupo-mono">{{ i + 1 }}º</span>
                  <span style="flex:1" class="og-grupo-name">{{ name(uid) }}</span>
                  <span style="width:60px"></span>
                  <span style="width:70px"></span>
                  <span style="width:110px"></span>
                  <span style="width:90px" class="og-grupo-move">
                    <button type="button" class="og-ghost-btn" [disabled]="i === 0" [attr.aria-label]="'Subir ' + name(uid)" (click)="move(uid, -1)">▲</button>
                    <button type="button" class="og-ghost-btn" [disabled]="last" [attr.aria-label]="'Descer ' + name(uid)" (click)="move(uid, 1)">▼</button>
                  </span>
                </div>
              }
            } @else {
              @for (row of preview().rows; track row.uid) {
                <div class="og-row">
                  <span style="width:56px" class="og-grupo-mono">{{ row.place }}º</span>
                  <span style="flex:1" class="og-grupo-name">{{ name(row.uid) }}</span>
                  <span style="width:60px" class="og-grupo-mono">{{ row.wins }}</span>
                  <span style="width:70px" class="og-grupo-mono">{{ row.balance > 0 ? '+' + row.balance : row.balance }}</span>
                  <span style="width:110px">
                    <og-pill [tone]="tone(row.delta)">{{ row.walkover ? 'W.O. ' : '' }}{{ delta(row.delta) }}</og-pill>
                  </span>
                </div>
              }
            }
          </div>
          @if (editable() && !walkover()) {
            <div class="og-grupo-buttons og-grupo-pad">
              @if (editingOrder()) {
                <button type="button" class="og-mini-btn" [disabled]="busy()" (click)="editingOrder.set(false)">Cancelar</button>
                <button type="button" class="og-mini-btn og-mini-btn-primary" [disabled]="busy()" (click)="saveOrder()">Salvar ordem</button>
              } @else {
                @if (g.manualOrder) {
                  <button type="button" class="og-mini-btn" [disabled]="busy()" (click)="clearOrder()">Voltar ao cálculo</button>
                }
                <button type="button" class="og-mini-btn" [disabled]="busy()" (click)="startOrder()">Impor ordem</button>
              }
            </div>
          }
        </og-card>
      }
    </div>

    @if (walkoverTarget(); as uid) {
      <og-confirm-dialog
        [title]="'Dar W.O. para ' + name(uid) + '?'"
        message="Sem coringa nesta fase, um W.O. impede o grupo de jogar a rodada: quem levou W.O. desce 2 grupos e os outros ficam onde estão. Três W.O. seguidos tiram o atleta do ranking. Dá para anular até o fechamento."
        confirmLabel="Dar W.O."
        [destructive]="true"
        [busy]="busy()"
        (confirmed)="setWalkover(uid, true)"
        (cancelled)="walkoverTarget.set(null)"
      />
    }
  `,
  styles: `
    .og-grupo-mono {
      font-family: var(--nx-font-mono);
      font-size: 12px;
      color: var(--nx-text-mute);
    }
    .og-grupo-name {
      font-family: var(--nx-font-ui);
      font-size: 13px;
      color: var(--nx-text);
    }
    .og-grupo-tag {
      margin-left: 8px;
      font-family: var(--nx-font-mono);
      font-size: 10px;
      text-transform: uppercase;
      letter-spacing: 0.06em;
      color: var(--nx-text-dim);
    }
    .og-grupo-dim {
      font-family: var(--nx-font-ui);
      font-size: 12px;
      color: var(--nx-text-dim);
    }
    .og-grupo-reason {
      margin-left: 6px;
    }
    .og-grupo-note {
      margin: 0;
      font-family: var(--nx-font-ui);
      font-size: 12.5px;
      line-height: 1.55;
      color: var(--nx-text-mute);
    }
    .og-grupo-pad {
      padding: 12px 16px;
    }
    .og-grupo-proposals {
      display: grid;
      gap: 10px;
    }
    .og-grupo-proposal {
      display: grid;
      gap: 8px;
      justify-items: start;
      padding: 12px;
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-3, 10px);
    }
    .og-grupo-proposal.fixed {
      border-color: var(--nx-green, var(--nx-line));
    }
    .og-grupo-proposal-head {
      display: flex;
      gap: 8px;
      align-items: center;
      flex-wrap: wrap;
      font-family: var(--nx-font-ui);
      font-size: 13px;
      color: var(--nx-text);
    }
    .og-grupo-answers {
      display: flex;
      gap: 12px;
      flex-wrap: wrap;
      font-family: var(--nx-font-ui);
      font-size: 12px;
      color: var(--nx-text-dim);
    }
    .og-grupo-answer.yes {
      color: var(--nx-green, var(--nx-text));
    }
    .og-grupo-answer.no {
      color: var(--nx-live);
    }
    .og-grupo-games {
      display: grid;
      gap: 10px;
    }
    .og-grupo-game {
      display: flex;
      gap: 12px;
      align-items: center;
      flex-wrap: wrap;
    }
    .og-grupo-game-label {
      width: 56px;
      font-family: var(--nx-font-mono);
      font-size: 11px;
      text-transform: uppercase;
      color: var(--nx-text-dim);
    }
    .og-grupo-side {
      width: 230px;
      font-family: var(--nx-font-ui);
      font-size: 13px;
      color: var(--nx-text);
    }
    .og-grupo-score {
      display: flex;
      gap: 6px;
      align-items: center;
      min-width: 120px;
    }
    .og-grupo-score .og-input-el {
      width: 48px;
      text-align: center;
    }
    .og-grupo-check {
      display: flex;
      gap: 6px;
      align-items: center;
      font-family: var(--nx-font-ui);
      font-size: 12px;
      color: var(--nx-text-mute);
    }
    .og-grupo-buttons {
      display: flex;
      gap: 8px;
      justify-content: flex-end;
      margin-top: 12px;
    }
    .og-grupo-move {
      display: flex;
      gap: 4px;
    }
  `,
})
export class EscadaGrupoComponent {
  /** Vêm da rota (`withComponentInputBinding`). */
  readonly ladderId = input<string>('');
  readonly groupId = input<string>('');

  protected readonly ladder = signal<LadderSummary | null>(null);
  protected readonly group = signal<LadderGroup | null>(null);
  protected readonly loading = signal(true);
  protected readonly loadError = signal<string | null>(null);
  protected readonly notice = signal<string | null>(null);
  protected readonly actionError = signal<string | null>(null);
  protected readonly resultError = signal<string | null>(null);
  protected readonly busy = signal(false);
  protected readonly drafts = signal<GameDraft[]>([]);
  protected readonly walkoverTarget = signal<string | null>(null);
  protected readonly editingOrder = signal(false);
  protected readonly orderDraft = signal<string[]>([]);

  protected readonly editable = computed(() => {
    const g = this.group();
    const l = this.ladder();
    return g?.status === 'open' && l?.status === 'running' && l.currentRound === g.round;
  });
  protected readonly walkover = computed(() => {
    const g = this.group();
    return g ? hasWalkover(g) : false;
  });
  protected readonly scoreEditable = computed(() => this.editable() && !this.walkover() && this.ladder()?.scoringProfile != null);
  protected readonly preview = computed(() => {
    const g = this.group();
    return g ? standingsPreview(g, this.ladder()?.scoringProfile ?? null) : { source: 'not_played' as const, rows: [], unresolvedTies: [] };
  });
  protected readonly sourceNote = computed(() => SOURCE_NOTE[this.preview().source]);
  protected readonly title = computed(() => {
    const g = this.group();
    const division = this.ladder()?.divisions.find((d) => d.id === g?.divisionId)?.label;
    return g ? `Grupo ${g.index}${division ? ` · ${division}` : ''}` : 'Grupo';
  });
  protected readonly subtitle = computed(() => {
    const g = this.group();
    const l = this.ladder();
    if (!g || !l) return '';
    return `${l.name} · Rodada ${g.round} · ${groupSituation(g).label}`;
  });
  protected readonly scheduleKicker = computed(() => {
    const g = this.group();
    const l = this.ladder();
    if (!g || !l || !l.firstRoundStartsOn) return '';
    const start = addDaysKey(l.firstRoundStartsOn, (g.round - 1) * l.roundDurationDays);
    const d = roundDeadlines(start, l.roundDurationDays);
    return `propor até ${formatDayKey(d.proposalBy)} · responder até ${formatDayKey(d.answerBy)}`;
  });
  protected readonly fixedByLabel = computed(() => {
    const fixed = this.group()?.fixed;
    return fixed ? FIXED_BY_LABEL[fixed.by] ?? '' : '';
  });
  protected readonly contestText = computed(() => {
    const g = this.group();
    if (!g) return '';
    const reason = g.contestReason ? ` Motivo: “${g.contestReason}”` : '';
    return (
      `${athleteName(g, g.contestedBy)} contestou o placar lançado por ${athleteName(g, g.reportedBy)}.${reason} ` +
      'Confirme o placar lançado ou corrija abaixo. Sem resposta até o fechamento, vale o placar lançado.'
    );
  });
  protected readonly resultKicker = computed(() => {
    const g = this.group();
    if (!g) return '';
    if (g.resultStatus === 'reported') {
      const until = g.reportedAtMs != null ? formatDateTime(g.reportedAtMs + CONTEST_WINDOW_MS) : '—';
      return `lançado por ${athleteName(g, g.reportedBy)} · contestação até ${until}`;
    }
    if (g.resultStatus === 'confirmed') return 'confirmado';
    if (g.resultStatus === 'contested') return `contestado por ${athleteName(g, g.contestedBy)}`;
    return 'sem placar';
  });

  constructor() {
    effect(() => {
      void this.load(this.ladderId(), this.groupId());
    });
  }

  protected name(uid: string | null): string {
    const g = this.group();
    return g ? athleteName(g, uid) : '—';
  }

  protected names(uids: readonly string[]): string {
    const list = uids.map((u) => this.name(u));
    return list.length <= 1 ? list.join('') : `${list.slice(0, -1).join(', ')} e ${list[list.length - 1]}`;
  }

  protected walkoverReason(uid: string): string | null {
    const reason = this.group()?.walkovers[uid];
    return reason ? WALKOVER_REASON_LABEL[reason] : null;
  }

  protected when(ms: number | null): string {
    return formatDateTime(ms);
  }

  protected score(game: LadderGroup['games'][number]): string {
    return gameScoreText(game);
  }

  protected delta(d: number): string {
    return deltaLabel(d);
  }

  protected tone(d: number) {
    return deltaTone(d);
  }

  protected answer(p: LadderProposal, uid: string): 'yes' | 'no' | null {
    if (p.by === uid) return 'yes';
    return p.answers[uid] ?? null;
  }

  protected answerMark(p: LadderProposal, uid: string): string {
    const a = this.answer(p, uid);
    return a === 'yes' ? '✓' : a === 'no' ? '✗' : '–';
  }

  protected kind(i: number) {
    const profile = this.ladder()?.scoringProfile;
    const d = this.drafts()[i];
    return profile && d ? draftKind(d, profile) : 'games';
  }

  protected setDraft(i: number, field: DraftField, value: string): void {
    this.drafts.update((list) => list.map((d, j) => (j === i ? { ...d, [field]: value.replace(/\D/g, '') } : d)));
    this.resultError.set(null);
  }

  protected setInterrupted(i: number, interrupted: boolean): void {
    this.drafts.update((list) => list.map((d, j) => (j === i ? { ...d, interrupted } : d)));
    this.resultError.set(null);
  }

  protected startOrder(): void {
    const rows = this.preview().rows;
    this.orderDraft.set(rows.length ? rows.map((r) => r.uid) : [...(this.group()?.athleteIds ?? [])]);
    this.editingOrder.set(true);
  }

  protected move(uid: string, step: -1 | 1): void {
    this.orderDraft.update((order) => moveInOrder(order, uid, step));
  }

  private async load(ladderId: string, groupId: string): Promise<void> {
    if (!ladderId || !groupId) return;
    this.loading.set(true);
    this.loadError.set(null);
    try {
      const [ladder, group] = await Promise.all([getLadder(ladderId), getLadderGroup(ladderId, groupId)]);
      if (!ladder || !group) {
        this.loadError.set('Grupo não encontrado.');
        return;
      }
      this.ladder.set(ladder);
      this.applyGroup(group);
    } catch (e) {
      this.loadError.set(friendlyLadderError(e, 'Não foi possível carregar o grupo.'));
    } finally {
      this.loading.set(false);
    }
  }

  private applyGroup(group: LadderGroup): void {
    this.group.set(group);
    this.drafts.set(group.games.map(draftFromGame));
    this.editingOrder.set(false);
  }

  /** Roda a ação, recarrega o grupo e mostra o aviso; erros ficam no topo da tela. */
  private async run(action: () => Promise<void>, done: string, fallback: string): Promise<boolean> {
    this.busy.set(true);
    this.notice.set(null);
    this.actionError.set(null);
    try {
      await action();
      const fresh = await getLadderGroup(this.ladderId(), this.groupId());
      if (fresh) this.applyGroup(fresh);
      this.notice.set(done);
      return true;
    } catch (e) {
      this.actionError.set(friendlyLadderError(e, fallback));
      return false;
    } finally {
      this.busy.set(false);
    }
  }

  protected async setWalkover(uid: string, walkover: boolean): Promise<void> {
    const who = this.name(uid);
    await this.run(
      () => setLadderWalkover(this.ladderId(), this.groupId(), uid, walkover),
      walkover ? `W.O. registrado para ${who}.` : `W.O. de ${who} anulado.`,
      'Não foi possível registrar o W.O.',
    );
    this.walkoverTarget.set(null);
  }

  protected fixDate(p: LadderProposal): Promise<boolean> {
    return this.run(
      () => fixLadderGroupDate(this.ladderId(), this.groupId(), p.id),
      `Data fixada: ${formatDateTime(p.startsAtMs)}. Quem recusou esta data leva W.O. no prazo do dia 8.`,
      'Não foi possível fixar a data.',
    );
  }

  protected async saveResult(): Promise<void> {
    const profile = this.ladder()?.scoringProfile;
    if (!profile) return;
    const { games, error } = resultPayload(this.drafts(), profile);
    if (error) {
      this.resultError.set(error);
      return;
    }
    await this.sendResult(games, 'Placar salvo e confirmado.');
  }

  protected async confirmReported(): Promise<void> {
    const g = this.group();
    if (!g) return;
    await this.sendResult(storedResultPayload(g), 'Placar lançado confirmado.');
  }

  private sendResult(games: LadderGameInput[], done: string): Promise<boolean> {
    return this.run(() => setLadderGroupResult(this.ladderId(), this.groupId(), games), done, 'Não foi possível salvar o placar.');
  }

  protected saveOrder(): Promise<boolean> {
    return this.run(
      () => setLadderManualOrder(this.ladderId(), this.groupId(), this.orderDraft()),
      'Ordem do grupo salva. Ela vale no fechamento no lugar do placar.',
      'Não foi possível salvar a ordem.',
    );
  }

  protected clearOrder(): Promise<boolean> {
    return this.run(
      () => setLadderManualOrder(this.ladderId(), this.groupId(), null),
      'Ordem manual removida: vale de novo o placar.',
      'Não foi possível remover a ordem manual.',
    );
  }
}
