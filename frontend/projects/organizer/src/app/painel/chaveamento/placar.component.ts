import { ChangeDetectionStrategy, Component, computed, effect, inject, input, signal } from '@angular/core';
import { Router } from '@angular/router';
import { truncateName } from '../data/mock-data';
import { courtChangeBlockReason, courtChangePayload } from '../data/match-court-change';
import { type ScoreSet } from '@nexago/live-scoring';
import {
  effectiveScoringProfile,
  matchWinnerSide,
  normalizeQuickSet,
  quickSetKind,
  setsWonBy,
  setTargetLabel,
  validateScoreSets,
  type QuickSetKind,
  type ScoringProfile,
} from '@nexago/sports';
import { declareMatchWalkover, scheduleMatch, submitMatchResult, validateMatchResult } from '../data/organizer-ops.service';
import { OgAvatarComponent } from '../ui/avatar.component';
import { OgCardComponent } from '../ui/card.component';
import { OgFormFieldComponent } from '../ui/form-field.component';
import { OgConfirmDialogComponent } from '../ui/confirm-dialog.component';
import { OgIconComponent } from '../ui/icon.component';
import { OgPageHeaderComponent } from '../ui/page-header.component';
import { OgPillComponent } from '../ui/pill.component';
import { NxPageLoadingComponent } from '../../shared/loading/nx-page-loading.component';
import { NxSpinnerComponent } from '../../shared/loading/nx-spinner.component';
import {
  fetchBracketFaces,
  facesForTeam,
  type BracketFace,
} from './bracket-faces';
import { ChaveamentoContextService } from './chaveamento-context.service';
import { isKobSlot, kobBusyTeamIds, kobCanScore, kobPointsPerWin, kobShortAthleteNames, kobShortSideLabel, kobSideFaces, kobSideLabel, kobWinText } from './kob-match-view';
import { OgReverterWoDialogComponent } from './reverter-wo-dialog.component';

const DATE_TIME = new Intl.DateTimeFormat('pt-BR', { day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit' });

/** Lançamento de placar real — mesmo fluxo do app (`organizer_match_quick_score_page.dart`):
 *  sets editáveis (MD1/MD3, igual ao servidor que só aceita bestOf 1|3), validação local
 *  espelhando `match_scoring_logic.dart` (mensagens idênticas) e gravação autoritativa via
 *  `submitMatchResult`. O avanço da chave é automático (trigger
 *  `onTournamentMatchCompletedAdvance` no servidor) — nada a chamar aqui depois do submit.
 *  W.O. via `declareMatchWalkover` (escolhe o vencedor) e validação da súmula via
 *  `validateMatchResult` quando a partida já está concluída. Chegada via
 *  `/painel/eventos/:id/categorias/:catId/placar/:matchId` (nível 3 da cascata); lê a partida
 *  do cache do `ChaveamentoContextService` (dirigido pela rota via `PanelContextService`) e
 *  recarrega os jogos após cada escrita. */
/** Linha de set do placar: o que mostrar e com que rótulo de alvo. Exportada para teste. */
export interface PlacarRow {
  index: number;
  kind: QuickSetKind;
  label: string;
}

export function placarRows(profile: ScoringProfile, sets: readonly ScoreSet[]): PlacarRow[] {
  return sets.map((s, index) => ({ index, kind: quickSetKind(profile, index, s), label: setTargetLabel(profile, index) }));
}

/** Sets prontos para `submitMatchResult`: `tb` só onde a linha usa; super tie-break vira 1×0. */
export function placarPayload(profile: ScoringProfile, sets: readonly ScoreSet[]): ScoreSet[] {
  return sets.map((s, index) => normalizeQuickSet(profile, index, s));
}

@Component({
  selector: 'og-placar',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgPageHeaderComponent, OgCardComponent, OgIconComponent, OgAvatarComponent, OgPillComponent, OgFormFieldComponent, NxPageLoadingComponent, NxSpinnerComponent, OgConfirmDialogComponent, OgReverterWoDialogComponent],
  template: `
    <og-page-header title="Placar" [subtitle]="headerSubtitle()">
      <button type="button" class="og-ghost-btn" (click)="cancel()">Voltar</button>
      <button type="button" class="og-mini-btn og-mini-btn-primary" [disabled]="saving() || !canSubmit()" (click)="save()">
        @if (busyKey() === 'save') {
          <app-nx-spinner [size]="14" tone="dark" />
        } @else {
          <og-icon name="check" [size]="14" />
        }
        {{ busyKey() === 'save' ? 'Salvando…' : 'Salvar placar' }}
      </button>
    </og-page-header>

    <div class="og-wizard-body">
      <div class="og-wizard-col" [class.og-placar-pair]="isKob()">
        @if (!match() && (ctx.loadingMatches() || ctx.loadingTournaments())) {
          <og-card><app-nx-page-loading title="Carregando partida…" subtitle="Buscando a súmula" /></og-card>
        } @else if (!match()) {
          <og-card><p class="og-empty">Partida não encontrada — abra pela lista de jogos.</p></og-card>
        } @else if (isSlot()) {
          <og-card kicker="Vaga" [title]="slotTitle()">
            <p class="og-empty">Este jogo ainda não tem atletas: eles entram quando a fase anterior terminar e a próxima for gerada. Até lá, só o horário e a quadra podem mudar.</p>
            <button type="button" class="og-mini-btn" style="margin-top:12px" (click)="cancel()">Voltar</button>
          </og-card>
        } @else if (!teamsReady()) {
          <og-card kicker="Partida" [title]="truncate(match()!.team1Label, 20) + ' vs ' + truncate(match()!.team2Label, 20)">
            <p class="og-empty">Aguardando as duas equipes nesta partida. O placar só pode ser lançado quando os dois lados estiverem definidos.</p>
            <button type="button" class="og-mini-btn" style="margin-top:12px" (click)="cancel()">Voltar</button>
          </og-card>
        } @else {
          <og-card kicker="Partida" [title]="short('A', 20) + ' vs ' + short('B', 20)">
            <div class="og-placar-header">
              <div class="og-placar-side">
                <span class="og-placar-avatar-stack">
                  @for (face of facesFor('A'); track $index; let i = $index; let n = $count) {
                    <og-avatar
                      zoomable
                      [initials]="face.initials"
                      [photoUrl]="face.photoUrl"
                      [personName]="face.name"
                      [meta]="match()!.team1Label"
                      [size]="40"
                      [style.margin-left.px]="i ? -14 : 0"
                      [style.z-index]="n - i"
                    />
                  }
                </span>
                <span class="og-placar-name" [title]="match()!.team1Label">{{ short('A') }}</span>
              </div>
              <div class="og-placar-score">
                <span class="a">{{ wins().a }}</span>
                <span class="lbl">sets</span>
                <span class="b">{{ wins().b }}</span>
              </div>
              <div class="og-placar-side reverse">
                <span class="og-placar-name" [title]="match()!.team2Label">{{ short('B') }}</span>
                <span class="og-placar-avatar-stack">
                  @for (face of facesFor('B'); track $index; let i = $index; let n = $count) {
                    <og-avatar
                      zoomable
                      [initials]="face.initials"
                      [photoUrl]="face.photoUrl"
                      [personName]="face.name"
                      [meta]="match()!.team2Label"
                      [size]="40"
                      [style.margin-left.px]="i ? -14 : 0"
                      [style.z-index]="n - i"
                    />
                  }
                </span>
              </div>
            </div>
          </og-card>

          <og-card kicker="Formato" title="Melhor de">
            <div class="og-filter-bar">
              @for (option of [1, 3]; track option) {
                <button type="button" class="og-chip" [class.active]="bestOf() === option" (click)="setBestOf(option)">
                  {{ option === 1 ? 'Set único' : 'MD3' }}
                </button>
              }
            </div>
          </og-card>

          <og-card kicker="Placar por set" title="Sets">
            @for (s of sets(); track $index; let i = $index) {
              <div class="og-placar-set-row">
                <span class="og-placar-set-label">Set {{ i + 1 }} <em>{{ rows()[i]?.label }}</em></span>
                @if (rows()[i]?.kind === 'super_tiebreak') {
                  <!-- Super tie-break: digita os pontos do tie-break; o set grava 1×0 do vencedor. -->
                  <div style="flex:1;display:flex;gap:20px">
                    <div class="og-placar-set-box-wrap">
                      <span class="lbl">{{ match()!.team1Label }}</span>
                      <input type="number" inputmode="numeric" min="0" max="99" class="og-placar-set-input" [value]="s.tb?.a ?? 0" (input)="updateSet(i, 'tbA', $event)" />
                    </div>
                    <div class="og-placar-set-box-wrap">
                      <span class="lbl">{{ match()!.team2Label }}</span>
                      <input type="number" inputmode="numeric" min="0" max="99" class="og-placar-set-input" [value]="s.tb?.b ?? 0" (input)="updateSet(i, 'tbB', $event)" />
                    </div>
                  </div>
                } @else {
                  <div style="flex:1;display:flex;gap:20px">
                    <div class="og-placar-set-box-wrap">
                      <span class="lbl">{{ match()!.team1Label }}</span>
                      <input
                        type="number"
                        inputmode="numeric"
                        min="0"
                        max="99"
                        class="og-placar-set-input"
                        [value]="s.a"
                        (input)="updateSet(i, 'a', $event)"
                      />
                    </div>
                    <div class="og-placar-set-box-wrap">
                      <span class="lbl">{{ match()!.team2Label }}</span>
                      <input
                        type="number"
                        inputmode="numeric"
                        min="0"
                        max="99"
                        class="og-placar-set-input"
                        [value]="s.b"
                        (input)="updateSet(i, 'b', $event)"
                      />
                    </div>
                  </div>
                }
                <button type="button" class="og-ghost-btn" (click)="removeSet(i)">Remover</button>
              </div>
              @if (rows()[i]?.kind === 'games_tiebreak') {
                <div class="og-placar-set-row">
                  <span class="og-placar-set-label">Tie-break <em>do set {{ i + 1 }}</em></span>
                  <div style="flex:1;display:flex;gap:20px">
                    <div class="og-placar-set-box-wrap">
                      <span class="lbl">{{ match()!.team1Label }}</span>
                      <input type="number" inputmode="numeric" min="0" max="99" class="og-placar-set-input" [value]="s.tb?.a ?? 0" (input)="updateSet(i, 'tbA', $event)" />
                    </div>
                    <div class="og-placar-set-box-wrap">
                      <span class="lbl">{{ match()!.team2Label }}</span>
                      <input type="number" inputmode="numeric" min="0" max="99" class="og-placar-set-input" [value]="s.tb?.b ?? 0" (input)="updateSet(i, 'tbB', $event)" />
                    </div>
                  </div>
                </div>
              }
              @if (issueForSet(i); as msg) {
                <p class="og-placar-error">{{ msg }}</p>
              }
            } @empty {
              <p class="og-empty">Nenhum set lançado ainda.</p>
            }

            @if (sets().length < bestOf()) {
              <button type="button" class="og-mini-btn" style="margin-top:12px" (click)="addSet()">
                <og-icon name="plus" [size]="14" />Adicionar set {{ sets().length + 1 }}
              </button>
            }

            @if (globalIssue(); as msg) {
              <p class="og-placar-error" style="margin-top:12px">{{ msg }}</p>
            }
            @if (feedback(); as fb) {
              <div class="og-banner" [class.win]="fb.ok" style="margin-top:12px">{{ fb.message }}</div>
            }
          </og-card>

          @if (canWalkover()) {
            <og-card kicker="Ocorrência" title="W.O. (walkover)">
              <p class="og-placar-hint">{{ walkoverHint() }}</p>
              <div style="display:flex;gap:10px;margin-top:10px;flex-wrap:wrap">
                <button type="button" class="og-mini-btn" [disabled]="saving()" [title]="match()!.team1Label" (click)="askWalkover(match()!.teamAId, match()!.team1Label)">
                  @if (busyKey() === 'wo:' + match()!.teamAId) {
                    <app-nx-spinner [size]="12" />
                  }
                  Vitória de {{ short('A', 20) }}
                </button>
                <button type="button" class="og-mini-btn" [disabled]="saving()" [title]="match()!.team2Label" (click)="askWalkover(match()!.teamBId, match()!.team2Label)">
                  @if (busyKey() === 'wo:' + match()!.teamBId) {
                    <app-nx-spinner [size]="12" />
                  }
                  Vitória de {{ short('B', 20) }}
                </button>
              </div>
            </og-card>
          }

          @if (match()!.status === 'completed' && match()!.walkover) {
            <og-card kicker="Ocorrência" title="W.O. lançado por engano?">
              <p class="og-placar-hint">{{ revertHint() }}</p>
              <button type="button" class="og-mini-btn" style="margin-top:10px" [disabled]="saving()" (click)="revertWoOpen.set(true)">Reverter W.O.</button>
            </og-card>
          }

          @if (match()!.status === 'completed') {
            <og-card kicker="Súmula" title="Validação">
              <div style="display:flex;align-items:center;gap:12px">
                <og-pill tone="green">Partida encerrada</og-pill>
                <button type="button" class="og-ghost-btn" [disabled]="saving()" (click)="validate()">
                  @if (busyKey() === 'validate') {
                    <app-nx-spinner [size]="12" />
                  }
                  {{ busyKey() === 'validate' ? 'Validando…' : 'Validar resultado' }}
                </button>
              </div>
            </og-card>
          }

          <og-card kicker="Detalhes" title="Registro da partida">
            <div class="og-field-grid">
              <og-form-field label="Quadra"><div class="og-placar-detail">{{ match()!.court ?? 'A definir' }}</div></og-form-field>
              <og-form-field label="Horário"><div class="og-placar-detail">{{ scheduledLabel() }}</div></og-form-field>
            </div>

            @if (courtBlock() === null && courts().length > 0) {
              <div class="og-placar-court-edit">
                <span class="og-placar-court-title">Alterar quadra</span>
                <div class="og-filter-bar">
                  @for (c of courts(); track c.id) {
                    <button
                      type="button"
                      class="og-chip og-placar-court-chip"
                      [class.active]="match()!.courtId === c.id"
                      [disabled]="saving()"
                      (click)="changeCourt(c.id)"
                    >
                      @if (busyKey() === 'court:' + c.id) {
                        <app-nx-spinner [size]="12" [tone]="match()!.courtId === c.id ? 'dark' : 'orange'" />
                      }
                      {{ c.name }}
                    </button>
                  }
                </div>
                <p class="og-placar-hint">O horário é mantido — só a quadra muda. Conflito com outra partida é recusado.</p>
              </div>
            } @else if (courtBlock() === 'unscheduled') {
              <p class="og-placar-hint">Defina o horário em <strong>Agendamento</strong> pra escolher a quadra desta partida.</p>
            } @else if (courtBlock() === null) {
              <p class="og-placar-hint">Nenhuma quadra configurada no torneio.</p>
            }

            @if (courtFeedback(); as fb) {
              <div class="og-banner" [class.win]="fb.ok" style="margin-top:12px">{{ fb.message }}</div>
            }
          </og-card>
        }
      </div>
    </div>

    @if (revertWoOpen() && match(); as m) {
      <og-reverter-wo-dialog [match]="m" (reverted)="onWalkoverReverted()" (cancelled)="revertWoOpen.set(false)" />
    }

    @if (woPending(); as wo) {
      <og-confirm-dialog
        title="Declarar W.O.?"
        [message]="walkoverMessage(wo.teamId, wo.label)"
        confirmLabel="Declarar W.O."
        [destructive]="true"
        [busy]="saving()"
        [error]="woError()"
        (confirmed)="walkover(wo.teamId)"
        (cancelled)="dismissWalkover()"
      />
    }
  `,
  styles: `
    .og-placar-header {
      display: flex;
      align-items: center;
      justify-content: space-between;
    }
    .og-placar-side {
      display: flex;
      align-items: center;
      gap: 12px;
      min-width: 0;
    }
    .og-placar-side.reverse {
      flex-direction: row-reverse;
    }
    .og-placar-avatar-stack {
      display: flex;
      align-items: center;
      flex: none;
      flex-shrink: 0;
    }
    .og-placar-avatar-stack .og-avatar {
      box-shadow: 0 0 0 2px var(--nx-surface-0);
    }
    .og-placar-name {
      font-family: var(--nx-font-display);
      font-weight: 700;
      font-size: 16px;
      color: var(--nx-text);
      min-width: 0;
    }
    .og-placar-score {
      display: flex;
      align-items: center;
      gap: 10px;
    }
    .og-placar-score .a {
      font-family: var(--nx-font-display);
      font-weight: 800;
      font-size: 28px;
      color: var(--nx-orange-500);
    }
    .og-placar-score .b {
      font-family: var(--nx-font-display);
      font-weight: 800;
      font-size: 28px;
      color: var(--nx-text-dim);
    }
    .og-placar-score .lbl {
      font-family: var(--nx-font-mono);
      font-size: 13px;
      color: var(--nx-text-dim);
    }
    .og-placar-set-row {
      display: flex;
      align-items: center;
      gap: 20px;
      padding: 12px 0;
      border-bottom: 1px solid var(--nx-line);
    }
    .og-placar-set-row:last-of-type {
      border-bottom: none;
    }
    .og-placar-set-label {
      width: 90px;
      font-family: var(--nx-font-mono);
      font-size: 11px;
      font-weight: 600;
      letter-spacing: 0.1em;
      text-transform: uppercase;
      color: var(--nx-text-dim);
    }
    .og-placar-set-label em {
      display: block;
      font-style: normal;
      font-size: 9px;
      color: var(--nx-text-mute);
      text-transform: none;
      letter-spacing: 0;
      margin-top: 2px;
    }
    .og-placar-set-box-wrap {
      display: flex;
      flex-direction: column;
      gap: 8px;
      align-items: center;
    }
    .og-placar-set-box-wrap .lbl {
      font-family: var(--nx-font-mono);
      font-size: 9.5px;
      font-weight: 600;
      letter-spacing: 0.14em;
      text-transform: uppercase;
      color: var(--nx-text-dim);
      max-width: 130px;
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }
    /* Lado montado só para o jogo: os dois nomes precisam caber, então o rótulo quebra. */
    .og-placar-pair .og-placar-set-box-wrap .lbl {
      white-space: normal;
      overflow-wrap: anywhere;
      text-align: center;
    }
    .og-placar-set-input {
      width: 64px;
      height: 64px;
      border-radius: var(--nx-r-3);
      text-align: center;
      background: var(--nx-surface-0);
      border: 1px solid var(--nx-line);
      font-family: var(--nx-font-display);
      font-weight: 800;
      font-size: 26px;
      color: var(--nx-text);
    }
    .og-placar-set-input:focus {
      outline: 2px solid var(--nx-orange-500);
      outline-offset: 0;
    }
    .og-placar-error {
      font-family: var(--nx-font-ui);
      font-size: 12px;
      color: var(--nx-live);
      margin: 6px 0 0;
    }
    .og-placar-hint {
      font-family: var(--nx-font-ui);
      font-size: 12.5px;
      color: var(--nx-text-mute);
      margin: 0;
    }
    .og-placar-detail {
      font-family: var(--nx-font-ui);
      font-size: 13px;
      color: var(--nx-text);
      padding: 10px 0;
    }
    .og-placar-court-edit {
      margin-top: 14px;
      padding-top: 14px;
      border-top: 1px solid var(--nx-line);
    }
    .og-placar-court-title {
      display: block;
      margin-bottom: 10px;
      font-family: var(--nx-font-mono);
      font-size: 11px;
      font-weight: 600;
      letter-spacing: 0.1em;
      text-transform: uppercase;
      color: var(--nx-text-dim);
    }
    .og-placar-court-chip {
      gap: 6px;
    }
    .og-placar-court-chip:disabled {
      cursor: default;
      opacity: 0.7;
    }
    .og-placar-court-edit .og-placar-hint {
      margin-top: 10px;
    }
    .og-empty {
      font-family: var(--nx-font-ui);
      font-size: 13px;
      color: var(--nx-text-mute);
      margin: 0;
    }
  `,
})
export class PlacarComponent {
  private readonly router = inject(Router);
  protected readonly ctx = inject(ChaveamentoContextService);
  protected readonly truncate = truncateName;

  readonly id = input<string>('');
  readonly catId = input<string>('');
  readonly matchId = input<string>('');

  /** Fotos por `teamId` — hidratadas quando a partida chega. */
  private readonly facesByTeam = signal<ReadonlyMap<string, BracketFace[]>>(new Map());
  private readonly hydratedTeamIds = new Set<string>();

  protected readonly match = computed(() => {
    const id = this.matchId();
    if (!id) return null;
    return this.ctx.matches().find((m) => m.id === id) ?? null;
  });

  protected facesFor(side: 'A' | 'B'): BracketFace[] {
    const m = this.match();
    if (!m) return [];
    if (m.kob) return kobSideFaces(m, side, this.facesByTeam());
    return side === 'A' ? facesForTeam(this.facesByTeam(), m.teamAId, m.team1Label) : facesForTeam(this.facesByTeam(), m.teamBId, m.team2Label);
  }

  // ── Rei/Rainha da Praia: lados montados só para o jogo, e vitória que vale pontos ──────────
  private readonly category = computed(() => this.ctx.tournament()?.categories.find((c) => c.id === this.match()?.categoryId) ?? null);
  protected readonly isKob = computed(() => this.match()?.kob != null);
  protected readonly isSlot = computed(() => {
    const m = this.match();
    return m != null && isKobSlot(m);
  });

  protected readonly slotTitle = computed(() => {
    const m = this.match();
    if (!m) return '';
    const gender = this.category()?.gender;
    return `${kobSideLabel(m, 'A', gender)} × ${kobSideLabel(m, 'B', gender)}`;
  });

  private readonly kobNames = computed(() => kobShortAthleteNames(this.ctx.matches()));

  /** Nome curto do lado. No Rei/Rainha encurta cada atleta, nunca corta o segundo nome fora. */
  protected short(side: 'A' | 'B', max?: number): string {
    const m = this.match();
    if (!m) return '';
    if (m.kob) return kobShortSideLabel(m, side, this.category()?.gender, this.kobNames());
    return truncateName(side === 'A' ? m.team1Label : m.team2Label, max);
  }

  /** O que a vitória deste lado vale na classificação do formato. */
  private kobWin(side: 'A' | 'B'): string {
    const m = this.match();
    if (!m) return '';
    return kobWinText(m, side, this.category()?.gender, kobPointsPerWin(this.category()));
  }

  protected readonly walkoverHint = computed(() =>
    this.isKob()
      ? 'Declara vitória sem jogo. Os pontos da vitória vão para os atletas do lado vencedor.'
      : 'Declara vitória sem jogo — a dupla ausente é eliminada e a chave avança.',
  );

  protected readonly revertHint = computed(() =>
    this.isKob()
      ? 'Reverter devolve a partida para "agendada", sem resultado, e desfaz o que a vitória valeu.'
      : 'Reverter devolve a partida para "agendada", sem resultado, e tira da chave a dupla que avançou.',
  );

  protected walkoverMessage(winnerTeamId: string, label: string): string {
    if (this.isKob()) return `A partida encerra sem jogo. ${this.kobWin(winnerTeamId === this.match()?.teamAId ? 'A' : 'B')}`;
    return `A partida encerra sem jogo: ${label} vence, a outra dupla é eliminada e a chave avança na hora.`;
  }

  protected readonly sets = signal<ScoreSet[]>([]);
  protected readonly bestOf = signal<number>(3);
  protected readonly saving = signal(false);
  /** Qual ação está em andamento (`'save' | 'validate' | 'wo:<teamId>'`) — o botão certo mostra o spinner. */
  protected readonly busyKey = signal<string | null>(null);
  protected readonly feedback = signal<{ ok: boolean; message: string } | null>(null);

  /** W.O. aguardando confirmação — guarda o rótulo junto do id pra mensagem dizer quem passa. */
  protected readonly woPending = signal<{ teamId: string; label: string } | null>(null);
  protected readonly woError = signal<string | null>(null);
  /** Diálogo de "Reverter W.O." aberto. */
  protected readonly revertWoOpen = signal(false);
  /** Feedback da troca de quadra — sinal próprio pra aparecer no card "Registro da partida",
   *  junto dos chips, e não lá no card de sets onde `feedback` é renderizado. */
  protected readonly courtFeedback = signal<{ ok: boolean; message: string } | null>(null);
  private hydratedMatchId: string | null = null;

  constructor() {
    // Hidrata sets/bestOf do doc quando a partida chega (uma vez por matchId —
    // edições locais não são sobrescritas por recomputações do cache).
    effect(() => {
      const m = this.match();
      if (!m || this.hydratedMatchId === m.id) return;
      this.hydratedMatchId = m.id;
      this.sets.set(m.sets.map((s) => (s.tb ? { a: s.a, b: s.b, tb: { a: s.tb.a, b: s.tb.b } } : { a: s.a, b: s.b })));
      this.bestOf.set(m.bestOf);
      this.feedback.set(null);
      this.courtFeedback.set(null);
    });

    effect(() => {
      const m = this.match();
      if (!m) return;
      void this.hydrateFaces(m.kob ? kobBusyTeamIds(m) : [m.teamAId, m.teamBId]);
    });
  }

  private async hydrateFaces(teamIds: string[]): Promise<void> {
    const ids = teamIds.filter((id) => id.length > 0 && !this.hydratedTeamIds.has(id));
    if (ids.length === 0) return;
    for (const id of ids) this.hydratedTeamIds.add(id);
    try {
      const fetched = await fetchBracketFaces(ids);
      this.facesByTeam.update((current) => {
        const next = new Map(current);
        for (const [teamId, faces] of fetched) next.set(teamId, faces);
        return next;
      });
    } catch {
      for (const id of ids) this.hydratedTeamIds.delete(id);
    }
  }

  /** Quadras reais do torneio (`courts` do doc) — mesma fonte das colunas do Agendamento. */
  protected readonly courts = computed(() => this.ctx.tournament()?.courts ?? []);

  protected readonly durationMin = computed(() => this.ctx.tournament()?.matchOps.defaultMatchDurationMin ?? 30);

  /** `null` = quadra editável; senão o motivo (`'finished'`/`'unscheduled'`). */
  protected readonly courtBlock = computed(() => {
    const m = this.match();
    return m ? courtChangeBlockReason(m) : 'unscheduled';
  });

  /** Perfil de placar da partida com o formato escolhido aqui (spec multiesporte, 2b1). */
  protected readonly profile = computed(() => effectiveScoringProfile(this.match()?.scoringProfile, this.bestOf()));

  /** Tipo e rótulo de cada linha de set (pontos, games, games + tie-break, super tie-break). */
  protected readonly rows = computed(() => placarRows(this.profile(), this.sets()));

  /** Sets como vão para o servidor — é sobre eles que a tela valida e conta. */
  private readonly payload = computed(() => placarPayload(this.profile(), this.sets()));

  protected readonly wins = computed(() => setsWonBy(this.payload(), this.profile()));

  protected readonly issues = computed(() => validateScoreSets(this.payload(), this.profile()));

  protected readonly canSubmit = computed(() => this.teamsReady() && this.sets().length > 0 && this.issues().length === 0);

  protected readonly teamsReady = computed(() => {
    const m = this.match();
    return m != null && kobCanScore(m) && m.teamAId.length > 0 && m.teamBId.length > 0;
  });

  protected readonly canWalkover = computed(() => {
    const m = this.match();
    return this.teamsReady() && m != null && m.status !== 'completed';
  });

  protected issueForSet(index: number): string | null {
    return this.issues().find((i) => i.setIndex === index)?.message ?? null;
  }

  protected globalIssue(): string | null {
    if (this.sets().length === 0) return null;
    return this.issues().find((i) => i.setIndex == null)?.message ?? null;
  }

  protected readonly headerSubtitle = computed(() => {
    const m = this.match();
    if (!m) return '';
    const t = this.ctx.tournament();
    const parts = [t?.name, m.round, m.court].filter((p): p is string => Boolean(p));
    return parts.join(' · ');
  });

  protected setBestOf(option: number): void {
    // Espelha `canReduceBestOf`: não deixa reduzir se descartaria sets lançados.
    const played = this.sets().filter((s) => s.a > 0 || s.b > 0).length;
    if (option < this.bestOf() && played > option) {
      this.feedback.set({ ok: false, message: `Já há ${played} sets lançados — remova antes de trocar pra ${option === 1 ? 'set único' : 'MD3'}.` });
      return;
    }
    this.bestOf.set(option);
    if (this.sets().length > option) this.sets.update((s) => s.slice(0, option));
    this.feedback.set(null);
  }

  protected addSet(): void {
    if (this.sets().length >= this.bestOf()) return;
    this.sets.update((s) => [...s, { a: 0, b: 0 }]);
  }

  protected removeSet(index: number): void {
    this.sets.update((s) => s.filter((_, i) => i !== index));
  }

  protected updateSet(index: number, field: 'a' | 'b' | 'tbA' | 'tbB', event: Event): void {
    const raw = Number((event.target as HTMLInputElement).value);
    const value = Number.isFinite(raw) ? Math.max(0, Math.min(99, Math.trunc(raw))) : 0;
    this.sets.update((sets) =>
      sets.map((s, i) => {
        if (i !== index) return s;
        if (field === 'a' || field === 'b') return { ...s, [field]: value };
        const tb = { a: s.tb?.a ?? 0, b: s.tb?.b ?? 0 };
        return { ...s, tb: field === 'tbA' ? { ...tb, a: value } : { ...tb, b: value } };
      }),
    );
  }

  protected async save(): Promise<void> {
    const m = this.match();
    if (!m || !this.canSubmit()) return;
    this.saving.set(true);
    this.busyKey.set('save');
    this.feedback.set(null);
    try {
      const result = await submitMatchResult({ matchId: m.id, sets: this.payload(), bestOf: this.bestOf() });
      const winner = matchWinnerSide(this.payload(), this.profile());
      const winnerLabel = winner === 'A' ? m.team1Label : m.team2Label;
      this.feedback.set({
        ok: true,
        message: !result.completed
          ? 'Placar parcial salvo.'
          : m.kob && winner
            ? `Placar salvo. ${this.kobWin(winner)}`
            : `Placar salvo — vitória de ${winnerLabel}. A chave avança automaticamente.`,
      });
      this.hydratedMatchId = null; // re-hidrata com o doc novo
      await this.ctx.reloadMatches();
    } catch (e) {
      this.feedback.set({ ok: false, message: (e as Error).message || 'Falha ao salvar o placar.' });
    } finally {
      this.saving.set(false);
      this.busyKey.set(null);
    }
  }

  /** Troca só a quadra: reusa `scheduleMatch` com o mesmo horário já agendado. O servidor
   *  recusa sobreposição de quadra e devolve avisos de descanso insuficiente. Não mexe nos
   *  sets em edição — a hidratação só roda quando o `matchId` muda. */
  protected async changeCourt(courtId: string): Promise<void> {
    const m = this.match();
    if (!m || this.saving() || m.courtId === courtId) return;
    const payload = courtChangePayload(m, courtId, this.durationMin());
    if (!payload) return;
    const courtName = this.courts().find((c) => c.id === courtId)?.name ?? courtId;
    this.saving.set(true);
    this.busyKey.set(`court:${courtId}`);
    this.courtFeedback.set(null);
    try {
      const result = await scheduleMatch(payload);
      const warnings = result.warnings ?? [];
      this.courtFeedback.set({
        ok: true,
        message:
          warnings.length > 0
            ? `Quadra alterada para ${courtName} — aviso: ${warnings.map((w) => w.message).join(' ')}`
            : `Quadra alterada para ${courtName}.`,
      });
      await this.ctx.reloadMatches();
    } catch (e) {
      this.courtFeedback.set({ ok: false, message: (e as Error).message || 'Falha ao alterar a quadra.' });
    } finally {
      this.saving.set(false);
      this.busyKey.set(null);
    }
  }

  protected askWalkover(winnerTeamId: string, label: string): void {
    if (this.saving() || !winnerTeamId) return;
    this.woError.set(null);
    this.woPending.set({ teamId: winnerTeamId, label });
  }

  protected dismissWalkover(): void {
    if (this.saving()) return;
    this.woPending.set(null);
    this.woError.set(null);
  }

  protected async walkover(winnerTeamId: string): Promise<void> {
    const m = this.match();
    if (!m || !winnerTeamId || this.saving()) return;
    this.saving.set(true);
    this.busyKey.set(`wo:${winnerTeamId}`);
    this.feedback.set(null);
    try {
      await declareMatchWalkover({ matchId: m.id, winnerTeamId });
      this.woPending.set(null);
      this.feedback.set({ ok: true, message: m.kob ? `W.O. registrado. ${this.kobWin(winnerTeamId === m.teamAId ? 'A' : 'B')}` : 'W.O. registrado — a chave avança automaticamente.' });
      this.hydratedMatchId = null;
      await this.ctx.reloadMatches();
    } catch (e) {
      this.woError.set((e as Error).message || 'Falha ao registrar W.O.');
    } finally {
      this.saving.set(false);
      this.busyKey.set(null);
    }
  }

  protected async onWalkoverReverted(): Promise<void> {
    this.revertWoOpen.set(false);
    this.feedback.set({ ok: true, message: 'W.O. revertido — a partida voltou para "agendada".' });
    this.hydratedMatchId = null;
    await this.ctx.reloadMatches();
  }

  protected async validate(): Promise<void> {
    const m = this.match();
    if (!m) return;
    this.saving.set(true);
    this.busyKey.set('validate');
    try {
      await validateMatchResult(m.id);
      this.feedback.set({ ok: true, message: 'Resultado validado na súmula.' });
    } catch (e) {
      this.feedback.set({ ok: false, message: (e as Error).message || 'Falha ao validar o resultado.' });
    } finally {
      this.saving.set(false);
      this.busyKey.set(null);
    }
  }

  protected scheduledLabel(): string {
    const d = this.match()?.scheduledAt;
    return d ? DATE_TIME.format(d) : 'A definir';
  }

  protected cancel(): void {
    void this.router.navigate(['/painel/eventos', this.id(), 'categorias', this.catId(), 'jogos']);
  }
}
