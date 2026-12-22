import { ChangeDetectionStrategy, Component, DestroyRef, ElementRef, afterEveryRender, afterRenderEffect, computed, effect, inject, input, signal, viewChild } from '@angular/core';
import { RouterLink } from '@angular/router';
import { KOC_CHANGEOVER_MIN } from '../data/koc';
import type { TournamentMatch } from '../data/matches-repository';
import {
  GRID_MAX_SPAN_MIN,
  formatHHMM,
  gridEndMin,
  gridPlacement,
  matchBelongsToDay,
  minutesFromDayStart,
  parseHHMM,
  previewBlocksByCourt,
  spWallToDate,
  startTimeOptions,
  tournamentDayKeys,
  tournamentDayKeysFromMatches,
  wallClockLabel,
} from '../data/auto-schedule-preview';
import type { AutoScheduleSkip, AutoScheduleSlot } from '../data/organizer-ops.service';
import {
  autoScheduleTournamentDay,
  dayKeyFromDate,
  assignMatchCourt,
  scheduleMatch,
  unscheduleMatch,
  updateMatchOpsSettings,
} from '../data/organizer-ops.service';
import { OgCardComponent } from '../ui/card.component';
import { OgConfirmDialogComponent } from '../ui/confirm-dialog.component';
import { OgIconComponent } from '../ui/icon.component';
import { OgPageHeaderComponent } from '../ui/page-header.component';
import { NxProcessingOverlayComponent } from '../../shared/loading/nx-processing-overlay.component';
import { NxSpinnerComponent } from '../../shared/loading/nx-spinner.component';
import {
  categoryTone,
  isReadyToSchedule,
  matchPassesFilters,
  matchTeamIds,
  relatedMatches,
  roundOptions,
  type AgendaFilters,
} from './agenda-filters';
import {
  AGENDA_SLOT_MIN,
  BASE_SLOT_PX,
  blockHeightPx,
  agendaScale,
  minuteToY,
  yToMinute,
  type AgendaSpan,
} from './agenda-scale';
import { measureCardHeights, sameHeights } from './agenda-card-measure';
import { OgAgendaFilterBarComponent, type AgendaCategoryOption } from './agenda-filter-bar.component';
import { OgAgendaMatchDetailComponent, type AgendaRelatedView, type AgendaSide } from './agenda-match-detail.component';
import { OgAgendaTeamComponent } from './agenda-team.component';
import { facesForTeam } from './bracket-faces';
import { ChaveamentoContextService } from './chaveamento-context.service';
import { isKobSlot, kobScheduleGroups, kobScoreText, kobShortAthleteNames, kobShortSideLabel, kobSideFaces, kobSideLabel, kobSitsOutText } from './kob-match-view';
import { TeamFacesService } from './team-faces.service';

const SLOT_MIN = AGENDA_SLOT_MIN;
/** Mesma largura em que o shell troca a sidebar pela gaveta — abaixo dela o
 *  layout de duas colunas desta tela também empilha. */
const COMPACT_QUERY = '(max-width: 1023.98px)';
/** De quanto em quanto tempo a linha do "agora" anda na grade. */
const NOW_TICK_MS = 60_000;
/** Quanto de grade fica à vista ACIMA da linha do "agora" quando a tela abre — o jogo que
 *  começou há pouco continua aparecendo. */
const NOW_SCROLL_LEAD_PX = BASE_SLOT_PX;

interface CategoryInfo {
  name: string;
  tone: string;
}

interface AgendaBloco {
  match: TournamentMatch;
  startMin: number;
  durMin: number;
  /** Fora do recorte atual (categoria, fase, busca, equipe em foco). Aparece
   *  apagado em vez de sumir: a partida ocupa a quadra de verdade, e um slot que
   *  PARECE livre e não está só rende "quadra ocupada" do servidor. */
  foreign: boolean;
  /** Em andamento — tem início real, não tem fim pra prometer. */
  openEnded: boolean;
  /** Minuto que o card escreve como fim. */
  endMin: number;
  /** Início que estava agendado, quando a partida começou em outra hora; senão nulo. */
  plannedStartMin: number | null;
}

/** Altura do slot a partir da qual a grade marca também os quartos de hora. */
const QUARTER_MARKS_FROM_PX = 180;

/** Diferença, em minutos, a partir da qual vale dizer que a partida saiu do previsto. */
const PLANNED_DRIFT_MIN = 5;

/** Agendamento real — mesmos Cloud Functions do app (`scheduleMatch`/`unscheduleMatch`/
 *  `autoScheduleTournamentDay`, ver `organizer_match_schedule_service.dart`): colunas são as
 *  quadras REAIS do doc do torneio (`courts`), a jornada vem de `matchOps`
 *  (dayStart/dayEnd/duração padrão) e os horários são gravados em UTC a partir da parede
 *  America/Sao_Paulo (fuso canônico dos eventos, offset fixo -03 desde 2019). Interação por
 *  clique no lugar do drag do protótipo: selecionar partida na fila (ou um bloco já agendado)
 *  → clicar num slot livre agenda/reagenda; conflito de quadra é rejeitado pelo servidor e
 *  avisos de descanso insuficiente aparecem no banner. */
@Component({
  selector: 'og-agendamento',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [
    RouterLink,
    OgPageHeaderComponent,
    OgCardComponent,
    OgIconComponent,
    OgConfirmDialogComponent,
    NxProcessingOverlayComponent,
    NxSpinnerComponent,
    OgAgendaFilterBarComponent,
    OgAgendaMatchDetailComponent,
    OgAgendaTeamComponent,
  ],
  providers: [TeamFacesService],
  host: { '(document:keydown.escape)': 'onEscape()' },
  template: `
    <og-page-header title="Agendamento de jogos" [subtitle]="headerSubtitle()">
      <button type="button" class="og-mini-btn" [disabled]="busy() || autoOpen() || !ctx.tournament()" (click)="toggleBulkMode()">
        <og-icon [name]="bulkMode() ? 'close' : 'check'" [size]="14" />
        {{ bulkMode() ? 'Cancelar seleção' : 'Selecionar partidas' }}
      </button>
      <button type="button" class="og-mini-btn" [disabled]="busy() || autoOpen() || bulkMode() || !ctx.tournament()" (click)="openAuto()">
        @if (autoApplying()) {
          <app-nx-spinner [size]="14" />
        } @else {
          <og-icon name="clock" [size]="14" />
        }
        {{ busy() ? 'Processando…' : 'Auto-agendar dia' }}
      </button>
    </og-page-header>

    <div class="og-content">
      @if (dayKeys().length > 0) {
        <div class="og-filter-bar">
          @if (dayKeys().length > 1) {
            @for (d of dayKeys(); track d) {
              <button type="button" class="og-chip og-agenda-day" [class.active]="selectedDayKey() === d" (click)="selectDay(d)">
                {{ dayLabel(d) }}
                @if (dayCount(d); as n) {
                  <span class="conta" [attr.aria-label]="n + ' partidas agendadas'">{{ n }}</span>
                }
              </button>
            }
          } @else {
            <span class="og-agenda-day-static">{{ dayLabel(dayKeys()[0]!) }}</span>
          }
        </div>
      }

      @if (feedback(); as fb) {
        <div class="og-banner" [class.win]="fb.ok">{{ fb.message }}</div>
      }

      @if (skippedDetail().length > 0) {
        <ul class="og-auto-skipped">
          @for (s of skippedDetail(); track s.matchId) {
            <li>{{ s.label }} — {{ s.reason }}</li>
          }
        </ul>
      }

      @if (ctx.loadingTournaments() || ctx.loadingMatches()) {
        <div class="og-card" style="color:var(--nx-text-dim);font-family:var(--nx-font-ui);font-size:13px">Carregando jogos…</div>
      } @else if (!ctx.tournament()) {
        <div class="og-card og-agenda-empty">
          <p class="og-agenda-empty-title">Torneio não está disponível</p>
          <p class="og-agenda-empty-copy">
            A grade tira as quadras do doc do torneio, e ele não está na sua lista de eventos.
            Costuma ser sessão expirada (a conta que abriu esta página não é mais dona do evento)
            ou torneio que trocou de dono. Entre de novo e abra o evento por Meus eventos.
          </p>
          <a class="og-mini-btn og-mini-btn-primary" routerLink="/painel/eventos">
            <og-icon name="whistle" [size]="14" />
            Ir para Meus eventos
          </a>
        </div>
      } @else if (ctx.matches().length === 0) {
        <div class="og-card og-agenda-empty">
          <p class="og-agenda-empty-title">Chaves ainda não geradas</p>
          <p class="og-agenda-empty-copy">
            O agendamento precisa das partidas da chave. Gere a chave em Seeds (cabeças de chave)
            ou em Grupos pra liberar a grade e a fila.
          </p>
          @if (seedsLink(); as link) {
            <a class="og-mini-btn og-mini-btn-primary" [routerLink]="link">
              <og-icon name="whistle" [size]="14" />
              Ir para Seeds
            </a>
          }
        </div>
      } @else {
        <og-agenda-filter-bar
          [categories]="categoryOptions()"
          [categoryId]="activeCategoryId()"
          [rounds]="rounds()"
          [round]="roundFilter()"
          [query]="query()"
          [searchTargets]="onlyKobInScope() ? 'atleta' : 'equipe, atleta'"
          [teamLabel]="focusTeamLabel()"
          [active]="hasExtraFilters()"
          [summary]="progressSummary()"
          (categoryChange)="setCategory($event)"
          (roundChange)="roundFilter.set($event)"
          (queryChange)="query.set($event)"
          (teamCleared)="teamFilter.set(null)"
          (cleared)="clearFilters()"
        />
        <div class="og-agenda-layout" [class.with-minibar]="autoMinibar()">
        <og-card style="min-height:0;overflow:hidden">
          <div class="og-agenda" [style.--og-agenda-courts]="courts().length">
            <div class="og-agenda-cols">
              @for (c of courts(); track c.id) {
                <div class="og-agenda-col-label" [class.off]="autoOpen() && !isCourtSelected(c.id)">{{ c.name }}</div>
              }
            </div>
            @if (hasCourtOnly()) {
              <div class="og-agenda-tray" aria-label="Partidas com quadra definida e sem horário">
                @for (c of courts(); track c.id) {
                  <div class="og-agenda-tray-col">
                    @for (m of courtOnly()[c.id]; track m.id) {
                      <button
                        type="button"
                        class="og-agenda-tray-item"
                        [class.selected]="selectedMatchId() === m.id"
                        [disabled]="autoOpen() || bulkMode()"
                        [title]="matchTitle(m) + ' — sem horário'"
                        (click)="toggleSelectQueue(m.id)"
                      >
                        <span class="num">#{{ m.matchNumber || '—' }}</span>
                        <span class="nome">{{ matchLabel(m) }}</span>
                      </button>
                    }
                  </div>
                }
              </div>
            }
            <div #agendaScroll class="og-agenda-scroll">
              <div class="og-agenda-grid" [style.height.px]="gridHeight() + 10">
                @for (i of rowIndexes(); track i) {
                  <div class="og-agenda-hour-row" [style.top.px]="slotTop(i)">
                    @if ((startMin() + i * slotMin) % 60 === 0) {
                      <div class="og-agenda-hour-label">{{ wall(startMin() + i * slotMin) }}</div>
                    } @else {
                      <div class="og-agenda-half-label">{{ wall(startMin() + i * slotMin) }}</div>
                    }
                    <div class="og-agenda-hour-line" [class.solid]="(startMin() + i * slotMin) % 60 === 0"></div>
                    @if (hasQuarterMark(i)) {
                      <div class="og-agenda-quarter" [style.top.px]="quarterOffset(i)">
                        <span>{{ wall(startMin() + i * slotMin + slotMin / 2) }}</span>
                      </div>
                    }
                  </div>
                }
                @if (showMidnightMark()) {
                  <div class="og-agenda-midnight" [style.top.px]="minToY(1440)">
                    <span>{{ nextDayLabel() }}</span>
                  </div>
                }
                @if (nowY(); as y) {
                  <div class="og-agenda-now" [style.top.px]="y" aria-hidden="true"><span>agora</span></div>
                }
                <div class="og-agenda-columns">
                  @for (c of courts(); track c.id) {
                    <div class="og-agenda-column" [class.off]="autoOpen() && !isCourtSelected(c.id)">
                      @for (i of rowIndexes(); track i) {
                        <button
                          type="button"
                          class="og-agenda-slot"
                          [class.targetable]="!autoOpen() && !bulkMode() && selectedMatchId() != null"
                          [style.top.px]="slotTop(i)"
                          [style.height.px]="slotHeight(i)"
                          [disabled]="busy() || autoOpen() || bulkMode() || selectedMatchId() == null"
                          (click)="scheduleAt(c.id, startMin() + i * slotMin)"
                          [attr.aria-label]="'Agendar às ' + wall(startMin() + i * slotMin) + ' na ' + c.name"
                        ></button>
                      }
                      @for (b of blocks()[c.id]; track b.match.id) {
                        <div
                          class="og-agenda-block"
                          [class.confirmada]="isFinished(b.match)"
                          [class.pendente]="!isFinished(b.match)"
                          [class.ao-vivo]="isLive(b.match)"
                          [class.locked]="isFinished(b.match) || autoOpen()"
                          [class.foreign]="b.foreign"
                          [class.related]="relatedIds().has(b.match.id)"
                          [class.selected]="!isFinished(b.match) && !bulkMode() && selectedMatchId() === b.match.id"
                          [class.bulk-selected]="bulkMode() && bulkSelectedIds().has(b.match.id)"
                          [attr.data-card-key]="'m:' + b.match.id"
                          [style.top.px]="minToY(b.startMin) + 1"
                          [style.height.px]="blockH(b)"
                          (click)="onBlockClick(b.match)"
                        >
                          <div class="hora">
                            @if (b.openEnded) {
                              desde {{ wall(b.startMin) }}
                            } @else {
                              {{ wall(b.startMin) }}–{{ wall(b.endMin) }}
                            }
                            @if (isLive(b.match)) {
                              <span class="vivo">ao vivo</span>
                            }
                          </div>
                          <div class="partida" [title]="matchTitle(b.match)">
                            @for (side of sides(b.match); track $index) {
                              <og-agenda-team class="equipe" [faces]="side.faces" [label]="side.label" [pending]="side.pending" />
                            } @empty {
                              <span class="equipe">{{ matchLabel(b.match) }}</span>
                            }
                          </div>
                          <div class="meta">
                            @if (categoryInfo(b.match); as cat) {
                              <span class="cat"><i class="dot" [style.background]="cat.tone"></i>{{ cat.name }} ·</span>
                            }
                            <span>#{{ b.match.matchNumber || '—' }}</span>
                            @if (b.match.round; as round) {
                              <span>· {{ round }}</span>
                            }
                            @if (sitsOutText(b.match); as rest) {
                              <span>· {{ rest }}</span>
                            }
                            @if (isSlot(b.match)) {
                              <strong class="vaga">· Vaga</strong>
                            }
                            @if (scoreText(b.match); as score) {
                              <span>· {{ score }}</span>
                            }
                            @if (b.plannedStartMin !== null) {
                              <span>· previsto {{ wall(b.plannedStartMin) }}</span>
                            }
                          </div>
                        </div>
                      }
                      @for (p of previewBlocks()[c.id]; track p.matchId) {
                        <div
                          class="og-agenda-block preview"
                          [attr.data-card-key]="'p:' + p.matchId"
                          [style.top.px]="minToY(p.startMin) + 1"
                          [style.height.px]="blockH(p)"
                        >
                          <div class="hora">{{ wall(p.startMin) }}–{{ wall(p.startMin + p.durMin) }}</div>
                          <div class="partida">
                            @for (side of sidesById(p.matchId); track $index) {
                              <og-agenda-team class="equipe" [faces]="side.faces" [label]="side.label" [pending]="side.pending" />
                            } @empty {
                              <span class="equipe">{{ previewLabel(p.matchId) }}</span>
                            }
                          </div>
                          <div class="meta">{{ previewMeta(p.matchId) }}</div>
                        </div>
                      }
                    </div>
                  }
                </div>
              </div>
              @if (canExtendGrid()) {
                <button type="button" class="og-agenda-extend" (click)="extendGrid()">+1 hora</button>
              }
            </div>
            @if (autoOpen() || hasDimmedBlocks() || relatedIds().size > 0) {
              <div class="og-agenda-legend">
                <span><i class="dot pendente"></i> agendado</span>
                @if (autoOpen()) {
                  <span><i class="dot preview"></i> prévia</span>
                }
                @if (hasDimmedBlocks()) {
                  <span><i class="dot foreign"></i> fora do filtro</span>
                }
                @if (relatedIds().size > 0) {
                  <span><i class="dot related"></i> mesmos atletas da partida selecionada</span>
                }
              </div>
            }
          </div>
        </og-card>

        @if (autoMinibar()) {
          <div class="og-auto-minibar">
            <p class="og-auto-summary">{{ autoSummary() }}</p>
            <div class="og-auto-actions">
              <button type="button" class="og-ghost-btn" [disabled]="busy()" (click)="expandAuto()">Ajustar</button>
              <button
                type="button"
                class="og-mini-btn"
                [disabled]="busy() || autoLoading() || autoCourtsIgnored() || autoSlots().length === 0"
                (click)="applyAuto()"
              >
                Aplicar
              </button>
            </div>
          </div>
        } @else if (autoOpen()) {
          @if (narrow()) {
            <button type="button" class="og-auto-backdrop" aria-label="Fechar auto-agendamento" (click)="closeAuto()"></button>
          }
          <og-card
            kicker="Auto-agendamento"
            title="Gerar grade do dia"
            class="og-auto-panel"
            [class.sheet]="narrow()"
            [attr.role]="narrow() ? 'dialog' : null"
            [attr.aria-modal]="narrow() ? 'true' : null"
            [attr.aria-label]="narrow() ? 'Gerar grade do dia' : null"
            style="min-height:0;overflow:hidden"
          >
            @if (narrow()) {
              <button card-action type="button" class="og-auto-close" aria-label="Fechar" (click)="closeAuto()">
                <og-icon name="close" [size]="16" />
              </button>
            }
            <div class="og-auto-fields">
              <div class="og-auto-field">
                <span class="og-auto-label">Dia</span>
                @if (dayKeys().length > 1) {
                  <div class="og-auto-chips">
                    @for (d of dayKeys(); track d) {
                      <button type="button" class="og-chip" [class.active]="selectedDayKey() === d" (click)="selectDay(d)">{{ dayLabel(d) }}</button>
                    }
                  </div>
                } @else {
                  <span class="og-auto-static">{{ dayLabel(selectedDayKey()) }}</span>
                }
              </div>

              <div class="og-auto-field">
                <span class="og-auto-label">Começar a partir das</span>
                <div class="og-auto-chips">
                  @for (min of startOptions(); track min) {
                    <button type="button" class="og-chip" [class.active]="autoStartMin() === min" (click)="setAutoStart(min)">{{ fmt(min) }}</button>
                  }
                </div>
              </div>

              <div class="og-auto-field">
                <span class="og-auto-label">Quadras</span>
                <div class="og-auto-checks">
                  @for (c of courts(); track c.id) {
                    <label class="og-auto-check">
                      <input type="checkbox" [checked]="isCourtSelected(c.id)" (change)="toggleCourt(c.id)" />
                      <span>{{ c.name }}</span>
                    </label>
                  }
                </div>
                @if (autoCourtIds().length === 0) {
                  <p class="og-auto-warn">Selecione ao menos uma quadra.</p>
                }
              </div>

              @if (activeCategoryName(); as cat) {
                <div class="og-auto-field">
                  <span class="og-auto-label">Agendar</span>
                  <div class="og-auto-chips">
                    <button type="button" class="og-chip" [class.active]="autoScopeCategory()" (click)="setAutoScope(true)">Só {{ cat }}</button>
                    <button type="button" class="og-chip" [class.active]="!autoScopeCategory()" (click)="setAutoScope(false)">Torneio inteiro</button>
                  </div>
                </div>
              }

              <label class="og-auto-check">
                <input type="checkbox" [checked]="autoAvoidConflict()" (change)="toggleAvoidConflict()" />
                <span>Evitar conflito de atletas</span>
              </label>
              <label class="og-auto-check">
                <input type="checkbox" [checked]="autoRespectDeps()" (change)="toggleRespectDeps()" />
                <span>Respeitar dependências da chave</span>
              </label>
              <label class="og-auto-check">
                <input
                  type="checkbox"
                  [checked]="autoDynamicReschedule()"
                  [disabled]="autoDynamicSaving()"
                  (change)="toggleDynamicReschedule()"
                />
                <span>Reagendamento dinâmico</span>
              </label>
              <p class="og-auto-hint">
                Recalcula automaticamente o horário das próximas partidas da quadra quando uma
                termina antes/depois ou vira W.O.
              </p>
            </div>

            <div class="og-auto-footer">
              @if (autoCourtsIgnored()) {
                <p class="og-auto-warn">
                  O servidor ignorou a seleção de quadras e distribuiu em todas — as Cloud Functions
                  ainda não têm essa atualização. Aplicar está bloqueado até o deploy.
                </p>
              }
              <p class="og-auto-summary">{{ autoSummary() }}</p>
              <div class="og-auto-actions">
                @if (narrow()) {
                  <button type="button" class="og-ghost-btn" [disabled]="busy()" (click)="collapseAuto()">Ver na grade</button>
                } @else {
                  <button type="button" class="og-ghost-btn" [disabled]="busy()" (click)="closeAuto()">Cancelar</button>
                }
                <button type="button" class="og-ghost-btn" [disabled]="busy() || autoLoading() || autoCourtIds().length === 0" (click)="recalcAuto()">Recalcular</button>
                <button type="button" class="og-mini-btn" [disabled]="busy() || autoLoading() || autoCourtsIgnored() || autoSlots().length === 0" (click)="applyAuto()">Aplicar</button>
              </div>
            </div>
          </og-card>
        } @else if (bulkMode()) {
        <og-card kicker="Seleção em massa" title="Remover agendamento" style="min-height:0;overflow:hidden">
          <p class="og-bulk-hint">Clique nas partidas já agendadas na grade pra selecionar. Elas voltam pra fila sem quadra nem horário.</p>
          <div class="og-agenda-fila">
            @for (m of bulkSelectedMatches(); track m.id) {
              <div class="og-agenda-fila-item bulk-item">
                <div class="bulk-item-info">
                  <div class="partida" [title]="matchTitle(m)">{{ matchLabel(m) }}</div>
                  <div class="meta">
                    #{{ m.matchNumber || '—' }}
                    @if (m.scheduledAt) {
                      · {{ timeLabel(m.scheduledAt) }} ({{ matchDayLabel(m) }})
                    }
                  </div>
                </div>
                <button type="button" class="og-bulk-remove-chip" aria-label="Remover da seleção" (click)="toggleBulkSelect(m)">
                  <og-icon name="close" [size]="12" />
                </button>
              </div>
            } @empty {
              <p class="og-empty">Nenhuma partida selecionada</p>
            }
          </div>
          <div style="display:flex;gap:8px;margin-top:12px;flex:none">
            <button type="button" class="og-ghost-btn" [disabled]="busy()" (click)="exitBulkMode()">Cancelar</button>
            <button type="button" class="og-mini-btn" [disabled]="busy() || bulkSelectedIds().size === 0" (click)="openBulkConfirm()">
              Remover horários ({{ bulkSelectedIds().size }})
            </button>
          </div>
        </og-card>
        } @else {
        <og-card kicker="Aguardando horário" [title]="filaTitle()" style="min-height:0;overflow:hidden">
          @if (selectedMatch(); as sel) {
            <og-agenda-match-detail
              [sides]="sides(sel)"
              [title]="matchLabel(sel)"
              [meta]="previewMeta(sel.id)"
              [categoryName]="categoryInfo(sel)?.name ?? null"
              [categoryTone]="categoryInfo(sel)?.tone ?? null"
              [scheduleLabel]="scheduleLabel(sel)"
              [related]="selectedRelated()"
              [busy]="busy()"
              [courts]="isLive(sel) && sel.courtId ? [] : courts()"
              [courtId]="sel.courtId"
              (courtChange)="assignCourt(sel, $event)"
              (unschedule)="unschedule(sel)"
              (dismissed)="selectedMatchId.set(null)"
              (focusTeam)="teamFilter.set($event)"
            />
          }
          <label class="og-auto-check og-agenda-ready">
            <input type="checkbox" [checked]="onlyReady()" (change)="onlyReady.set(!onlyReady())" />
            <span>{{ onlyKobInScope() ? 'Só com atletas definidos' : 'Só com as equipes definidas' }}</span>
          </label>
          <div class="og-agenda-fila">
            @for (g of filaGroups(); track g.key) {
              @if (g.label) {
                <h3 class="og-agenda-fila-grupo">{{ g.label }}</h3>
              }
              @for (m of g.matches; track m.id) {
                <button type="button" class="og-agenda-fila-item" [class.selected]="selectedMatchId() === m.id" (click)="toggleSelectQueue(m.id)">
                  <div class="meta">
                    @if (categoryInfo(m); as cat) {
                      <span class="cat"><i class="dot" [style.background]="cat.tone"></i>{{ cat.name }} ·</span>
                    }
                    #{{ m.matchNumber || '—' }}
                    @if (m.round) {
                      · {{ m.round }}
                    }
                    @if (sitsOutText(m); as rest) {
                      · {{ rest }}
                    }
                    @if (isSlot(m)) {
                      · <strong class="vaga">Vaga</strong>
                    }
                    @if (kocSlotsLabel(m); as slots) {
                      · {{ slots }}
                    }
                    @if (isLive(m)) {
                      · <strong class="vivo">ao vivo, sem quadra</strong>
                    }
                    @if (m.scheduledAt) {
                      · agendada {{ matchDayLabel(m) }} às {{ timeLabel(m.scheduledAt) }}
                    } @else if (m.court) {
                      · <strong class="quadra">{{ m.court }}</strong>
                    }
                  </div>
                  <div class="partida" [title]="matchTitle(m)">
                    @for (side of sides(m); track $index) {
                      <og-agenda-team class="equipe" [faces]="side.faces" [label]="side.label" [pending]="side.pending" [size]="22" />
                    } @empty {
                      {{ matchLabel(m) }}
                    }
                  </div>
                </button>
              }
            } @empty {
              <p class="og-empty">{{ filaEmptyLabel() }}</p>
            }
          </div>
          <div class="og-agenda-fila-hint">
            Clique numa partida da fila (ou num bloco da grade) e depois num horário livre pra agendar.
            @if (selectedMatch(); as sel) {
              @if (sel.koc) {
                Rodada King of the Court: {{ slotMinutesOf(sel) }} min (jogo + troca).
              } @else {
                Duração padrão: {{ durationMin() }} min.
              }
            } @else {
              Duração padrão: {{ durationMin() }} min.
            }
          </div>
        </og-card>
        }
        </div>
      }
    </div>
    @if (confirmingBulkRemove()) {
      <og-confirm-dialog
        title="Remover horário de {{ bulkSelectedIds().size }} partida(s)?"
        message="Elas voltam pra fila sem quadra nem horário. Partida em andamento ou já finalizada é ignorada automaticamente."
        confirmLabel="Remover horários"
        [destructive]="true"
        [busy]="busy()"
        (confirmed)="confirmBulkRemove()"
        (cancelled)="dismissBulkConfirm()"
      />
    }
    @if (autoApplying()) {
      <app-nx-processing-overlay title="Auto-agendando o dia…" description="Distribuindo as partidas elegíveis nos horários livres das quadras." />
    }
  `,
  styles: `
    :host {
      /* O box do host é do shell (regra .og-main > router-outlet + * em styles.scss), que faz
         dele uma coluna flex de altura limitada — é o que dá altura pro .og-content rolar por
         dentro. Aqui fica só o que é desta tela: a âncora do overlay de processamento. */
      position: relative;
    }

    .og-agenda-empty {
      display: flex;
      flex-direction: column;
      align-items: flex-start;
      gap: 10px;
      color: var(--nx-text-dim);
      font-family: var(--nx-font-ui);
      font-size: 13px;
    }
    .og-agenda-empty-title {
      margin: 0;
      color: var(--nx-text);
      font-family: var(--nx-font-display);
      font-weight: 700;
      font-size: 15px;
    }
    .og-agenda-empty-copy {
      margin: 0;
      max-width: 42rem;
      line-height: 1.45;
    }

    .og-agenda-layout {
      flex: 1;
      min-height: 0;
      display: grid;
      grid-template-columns: 1fr 300px;
      gap: 16px;
    }

    .og-agenda {
      display: flex;
      flex-direction: column;
      height: 100%;
      min-height: 0;
      /* Muitas quadras: a coluna tem largura mínima (abaixo dela o nome da equipe quebra
         em três, quatro linhas e o card não fecha) e a grade rola de lado, com o
         cabeçalho das quadras junto. */
      overflow-x: auto;
      scrollbar-width: thin;
    }
    .og-agenda-cols,
    .og-agenda-tray,
    .og-agenda-scroll {
      min-width: calc(52px + var(--og-agenda-courts, 1) * 184px);
    }

    /* Tablet: a coluna lateral de 300px comeria metade da grade num iPad em
       retrato (584px úteis). Empilha, e a grade — que é o trabalho da tela —
       fica com a largura inteira; a fila de partidas desce e rola com a página.
       Precisa vir DEPOIS das regras base acima: mesma especificidade, quem estiver por
       último no arquivo vence. Declarado antes, o bloco era descartado inteiro — o 70dvh
       saía como 3239px na medição. */
    @media (max-width: 1023.98px) {
      .og-agenda-layout {
        grid-template-columns: 1fr;
        grid-auto-rows: min-content;
        min-height: 0;
        overflow-y: auto;
        scrollbar-width: none;
      }

      .og-agenda {
        /* Sem altura de coluna pra dividir, a grade precisa de altura própria
           senão colapsa pro conteúdo e perde a rolagem interna das horas. */
        height: 70dvh;
      }
    }
    .og-agenda-cols {
      display: flex;
      padding-left: 52px;
      flex: none;
      padding-bottom: 10px;
    }
    .og-agenda-col-label {
      flex: 1;
      text-align: center;
      font-family: var(--nx-font-display);
      font-weight: 700;
      font-size: 13.5px;
      color: var(--nx-text);
    }
    /* Partidas que já têm quadra e ainda não têm horário: ficam na coluna da quadra,
       acima do eixo de horas — a quadra está decidida, a hora não. */
    .og-agenda-tray {
      position: relative;
      display: flex;
      flex: none;
      padding: 0 0 10px 52px;
    }
    /* Rótulo na canaleta das horas: aqui não há hora nenhuma. */
    .og-agenda-tray::before {
      content: 'sem hora';
      position: absolute;
      top: 6px;
      left: 0;
      width: 42px;
      text-align: right;
      font-family: var(--nx-font-mono);
      font-size: 9.5px;
      font-weight: 600;
      line-height: 1.2;
      color: var(--nx-text-mute);
    }
    .og-agenda-tray-col {
      flex: 1;
      min-width: 0;
      display: flex;
      flex-direction: column;
      gap: 4px;
      padding: 0 3px;
    }
    .og-agenda-tray-item {
      display: flex;
      align-items: baseline;
      gap: 6px;
      min-width: 0;
      padding: 5px 8px;
      border-radius: 6px;
      border: 1px dashed var(--nx-line-strong);
      background: var(--nx-surface-1);
      color: var(--nx-text);
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 11px;
      text-align: left;
      cursor: pointer;
    }
    .og-agenda-tray-item:disabled {
      cursor: default;
      opacity: 0.6;
    }
    .og-agenda-tray-item.selected {
      border-style: solid;
      border-color: var(--nx-orange-500);
      background: var(--nx-orange-tint);
    }
    .og-agenda-tray-item .num {
      flex: none;
      font-family: var(--nx-font-mono);
      font-size: 10px;
      color: var(--nx-text-mute);
    }
    .og-agenda-tray-item .nome {
      min-width: 0;
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }
    .og-agenda-col-label.off {
      color: var(--nx-text-mute);
      text-decoration: line-through;
    }
    .og-agenda-scroll {
      flex: 1;
      min-height: 0;
      overflow-y: auto;
      scrollbar-width: none;
    }
    .og-agenda-grid {
      position: relative;
      padding-left: 52px;
    }
    .og-agenda-hour-row {
      position: absolute;
      left: 0;
      right: 0;
      height: 56px;
    }
    .og-agenda-hour-label {
      position: absolute;
      top: -6px;
      left: 0;
      width: 42px;
      text-align: right;
      font-family: var(--nx-font-mono);
      font-size: 10.5px;
      font-weight: 600;
      color: var(--nx-text-dim);
    }
    .og-agenda-half-label {
      position: absolute;
      top: -6px;
      left: 0;
      width: 42px;
      text-align: right;
      font-family: var(--nx-font-mono);
      font-size: 9.5px;
      font-weight: 500;
      color: var(--nx-text-mute);
    }
    .og-agenda-hour-line {
      position: absolute;
      top: 0;
      left: 52px;
      right: 0;
      border-top: 1px dotted var(--nx-line);
    }
    .og-agenda-hour-line.solid {
      border-top-style: solid;
    }
    .og-agenda-quarter {
      position: absolute;
      left: 0;
      right: 0;
      border-top: 1px dotted transparent;
    }
    .og-agenda-quarter::after {
      content: '';
      position: absolute;
      top: -1px;
      left: 52px;
      right: 0;
      border-top: 1px dotted var(--nx-line);
      opacity: 0.55;
    }
    .og-agenda-quarter span {
      position: absolute;
      top: -6px;
      left: 0;
      width: 42px;
      text-align: right;
      font-family: var(--nx-font-mono);
      font-size: 9px;
      font-weight: 500;
      color: var(--nx-text-mute);
      opacity: 0.75;
    }

    /* Virada do dia. Sem essa marca o 00:00 no meio do eixo passa por um horário do
       próprio dia — a grade é de UMA jornada, que atravessa a meia-noite.
       Sem crase aqui: dentro do styles: inline ela fecha o template literal. */
    .og-agenda-midnight {
      position: absolute;
      left: 52px;
      right: 0;
      z-index: 0;
      border-top: 1px solid var(--nx-line-strong);
      pointer-events: none;
    }
    /* A data mora na canaleta das horas, logo abaixo do 00:00 — sobre a coluna
       ela cairia em cima dos cards. */
    .og-agenda-midnight span {
      position: absolute;
      top: 12px;
      left: -52px;
      width: 42px;
      text-align: right;
      font-family: var(--nx-font-mono);
      font-size: 9.5px;
      font-weight: 700;
      color: var(--nx-text-mute);
    }

    /* Estende o eixo pra madrugada uma hora por vez. Fica no pé da rolagem, onde
       o organizador já está quando a jornada encheu. */
    .og-agenda-extend {
      display: block;
      width: 100%;
      margin-top: 4px;
      padding: 9px 0;
      background: transparent;
      border: 1px dashed var(--nx-line-strong);
      border-radius: var(--nx-r-2);
      color: var(--nx-text-dim);
      font-family: var(--nx-font-ui);
      font-size: 11.5px;
      font-weight: 600;
      cursor: pointer;
      transition: color var(--nx-d-fast) var(--nx-ease-out), border-color var(--nx-d-fast) var(--nx-ease-out);
    }
    .og-agenda-extend:hover {
      color: var(--nx-text);
      border-color: var(--nx-orange-500);
    }
    .og-agenda-columns {
      position: absolute;
      top: 0;
      left: 52px;
      right: 0;
      bottom: 0;
      display: flex;
    }
    .og-agenda-column {
      flex: 1;
      position: relative;
      border-left: 1px solid var(--nx-line);
    }
    .og-agenda-column.off {
      opacity: 0.4;
      background: repeating-linear-gradient(135deg, transparent, transparent 6px, var(--nx-line) 6px, var(--nx-line) 7px);
    }
    .og-agenda-slot {
      position: absolute;
      left: 0;
      right: 0;
      background: transparent;
      border: none;
      padding: 0;
      cursor: default;
    }
    .og-agenda-slot.targetable {
      cursor: pointer;
    }
    .og-agenda-slot.targetable:hover {
      background: var(--nx-orange-tint);
      outline: 1px dashed var(--nx-orange-500);
      outline-offset: -1px;
    }
    .og-agenda-block {
      position: absolute;
      left: 3px;
      right: 3px;
      cursor: pointer;
      border-radius: 8px;
      padding: 5px 9px 7px;
      overflow: hidden;
      border-left: 3px solid;
      z-index: 1;
      /* Fundo sólido embaixo do tom do estado (que é background-image): as linhas da
         grade, do "agora" e da meia-noite passam POR TRÁS do card e não riscam o texto. */
      background-color: var(--nx-surface-1);
      display: flex;
      flex-direction: column;
      /* Do topo: o horário é a primeira linha e fica colado na linha da grade em que a
         partida começa. A escala do eixo dá ao card a altura que o conteúdo dele pede. */
      justify-content: flex-start;
      gap: 3px;
      transition: filter 140ms var(--nx-ease-out);
    }
    .og-agenda-block:hover {
      filter: brightness(1.25);
    }
    .og-agenda-block.confirmada {
      background-image: linear-gradient(rgba(43, 209, 126, 0.12), rgba(43, 209, 126, 0.12));
      border-color: rgba(43, 209, 126, 0.35);
      border-left-color: var(--nx-win);
    }
    .og-agenda-block.pendente {
      background-image: linear-gradient(rgba(244, 197, 67, 0.12), rgba(244, 197, 67, 0.12));
      border-color: rgba(244, 197, 67, 0.35);
      border-left-color: var(--nx-pending);
    }
    .og-agenda-block.ao-vivo {
      background-image: linear-gradient(rgba(255, 59, 48, 0.12), rgba(255, 59, 48, 0.12));
      border-color: rgba(255, 59, 48, 0.4);
      border-left-color: var(--nx-live);
    }
    .og-agenda-block .hora .vivo {
      margin-left: 6px;
      padding: 1px 5px;
      border-radius: 4px;
      background: var(--nx-live);
      color: #fff;
      font-family: var(--nx-font-ui);
      font-size: 9px;
      font-weight: 800;
      letter-spacing: 0.04em;
      text-transform: uppercase;
    }
    .og-agenda-block.selected {
      outline: 2px solid var(--nx-orange-500);
      outline-offset: 0;
    }
    .og-agenda-block.locked {
      cursor: default;
      opacity: 0.92;
    }
    .og-agenda-block.locked:hover {
      filter: none;
    }
    .og-agenda-block.foreign {
      opacity: 0.4;
    }
    .og-agenda-block.foreign:hover {
      opacity: 1;
    }
    /* Outro jogo de quem está na partida selecionada: é onde o horário novo NÃO pode cair. */
    .og-agenda-block.related {
      opacity: 1;
      outline: 2px dashed var(--nx-text);
      outline-offset: -1px;
    }
    .og-agenda-block.bulk-selected {
      outline: 2px solid var(--nx-orange-500);
      outline-offset: 0;
      background-image: linear-gradient(var(--nx-orange-tint), var(--nx-orange-tint));
    }
    .og-agenda-block.bulk-selected::after {
      content: '✓';
      position: absolute;
      top: 4px;
      right: 7px;
      font-family: var(--nx-font-ui);
      font-weight: 800;
      font-size: 11px;
      color: var(--nx-orange-500);
    }
    .og-agenda-block.preview {
      background-image: linear-gradient(var(--nx-orange-tint), var(--nx-orange-tint));
      border: 1px dashed var(--nx-orange-500);
      border-left: 3px dashed var(--nx-orange-500);
      cursor: default;
      pointer-events: none;
      z-index: 2;
    }
    .og-agenda-legend {
      flex: none;
      display: flex;
      gap: 14px;
      padding-top: 10px;
      font-family: var(--nx-font-ui);
      font-size: 11px;
      color: var(--nx-text-dim);
    }
    .og-agenda-legend span {
      display: inline-flex;
      align-items: center;
      gap: 5px;
    }
    .og-agenda-legend .dot {
      width: 9px;
      height: 9px;
      border-radius: 2px;
      background: rgba(244, 197, 67, 0.35);
      border: 1px solid var(--nx-pending);
    }
    .og-agenda-legend .dot.preview {
      background: var(--nx-orange-tint);
      border: 1px dashed var(--nx-orange-500);
    }
    .og-agenda-legend .dot.foreign {
      opacity: 0.4;
    }
    .og-agenda-legend .dot.related {
      background: transparent;
      border: 1.5px dashed var(--nx-text);
    }
    .og-agenda-block .partida {
      font-family: var(--nx-font-display);
      font-weight: 700;
      font-size: 12px;
      line-height: 1.25;
      color: var(--nx-text);
      overflow-wrap: anywhere;
    }
    .og-agenda-block .partida {
      flex: none;
      display: flex;
      flex-direction: column;
      gap: 4px;
    }
    .og-agenda-block .meta .cat,
    .og-agenda-fila-item .meta .cat {
      display: inline-flex;
      align-items: center;
      gap: 4px;
      color: var(--nx-text);
    }
    .og-agenda-block .meta .dot,
    .og-agenda-fila-item .meta .dot {
      width: 7px;
      height: 7px;
      border-radius: 50%;
      flex: none;
    }
    .og-agenda-day {
      gap: 7px;
    }
    .og-agenda-day .conta {
      font-family: var(--nx-font-mono);
      font-size: 10.5px;
      font-weight: 700;
      padding: 1px 6px;
      border-radius: 999px;
      background: var(--nx-surface-2);
      color: var(--nx-text-mute);
    }
    .og-agenda-day.active .conta {
      background: rgba(10, 10, 10, 0.16);
      color: var(--nx-text-on-orange);
    }
    /* Hora atual na jornada de hoje. Vermelho é o "ao vivo" do painel. */
    .og-agenda-now {
      position: absolute;
      left: 52px;
      right: 0;
      z-index: 0;
      border-top: 1.5px solid var(--nx-live);
      pointer-events: none;
    }
    .og-agenda-now span {
      position: absolute;
      top: -8px;
      left: -52px;
      width: 46px;
      text-align: right;
      font-family: var(--nx-font-mono);
      font-size: 9.5px;
      font-weight: 700;
      color: var(--nx-live);
      background: var(--nx-surface-0);
    }
    .og-agenda-ready {
      flex: none;
      margin-bottom: 10px;
      font-size: 12px;
    }
    .og-agenda-block .meta {
      /* Não encolhe: a altura do conteúdo é o que a escala do eixo mede pra dar ao card. */
      flex: none;
      font-family: var(--nx-font-ui);
      font-size: 10px;
      font-weight: 600;
      color: var(--nx-text-mute);
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }
    .og-agenda-block .hora {
      flex: none;
      font-family: var(--nx-font-mono);
      font-size: 11px;
      font-weight: 700;
      line-height: 1.2;
      color: var(--nx-text);
      white-space: nowrap;
    }
    .og-agenda-fila {
      flex: 1;
      min-height: 0;
      overflow-y: auto;
      scrollbar-width: none;
      display: flex;
      flex-direction: column;
      gap: 10px;
    }
    .og-agenda-fila-item {
      padding: 12px 14px;
      border-radius: var(--nx-r-3);
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line);
      cursor: pointer;
      text-align: left;
      transition: border-color 140ms var(--nx-ease-out);
    }
    .og-agenda-fila-item:hover {
      border-color: var(--nx-line-strong);
    }
    .og-agenda-fila-item.selected {
      border-color: var(--nx-orange-500);
      background: var(--nx-orange-tint);
    }
    .og-agenda-fila-item .partida {
      display: flex;
      flex-direction: column;
      gap: 6px;
      margin: 8px 0 0;
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 12.5px;
      line-height: 1.25;
      color: var(--nx-text);
    }
    .og-agenda-fila-item .meta {
      font-family: var(--nx-font-ui);
      font-size: 11px;
      color: var(--nx-text-dim);
    }
    .og-agenda-fila-item .meta {
      line-height: 1.45;
    }
    .og-agenda-fila-item .meta .vivo {
      color: var(--nx-live);
      font-weight: 700;
    }
    .og-agenda-block .meta .vaga,
    .og-agenda-fila-item .meta .vaga {
      color: var(--nx-pending);
      font-weight: 700;
    }
    /* Rei/Rainha da Praia: a fila separa os jogos por fase e rodada. */
    .og-agenda-fila-grupo {
      flex: none;
      margin: 6px 0 0;
      font-family: var(--nx-font-mono);
      font-size: 11px;
      font-weight: 600;
      line-height: 1.4;
      color: var(--nx-text-mute);
    }
    .og-agenda-fila-grupo:first-child {
      margin-top: 0;
    }
    .og-agenda-fila-item .meta .quadra {
      color: var(--nx-text);
      font-weight: 700;
    }
    .og-agenda-fila-item.bulk-item {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 10px;
      cursor: default;
    }
    .bulk-item-info {
      min-width: 0;
    }
    .og-bulk-remove-chip {
      flex: none;
      display: grid;
      place-items: center;
      width: 24px;
      height: 24px;
      border: none;
      border-radius: 999px;
      background: transparent;
      color: var(--nx-text-mute);
      cursor: pointer;
    }
    .og-bulk-remove-chip:hover {
      color: var(--nx-text);
      background: var(--nx-line);
    }
    .og-bulk-hint {
      margin: 0 0 10px;
      font-family: var(--nx-font-ui);
      font-size: 11.5px;
      line-height: 1.5;
      color: var(--nx-text-dim);
    }
    .og-agenda-fila-hint {
      margin-top: 12px;
      padding-top: 12px;
      border-top: 1px solid var(--nx-line);
      font-family: var(--nx-font-ui);
      font-size: 11.5px;
      color: var(--nx-text-dim);
      line-height: 1.5;
    }
    .og-empty {
      font-family: var(--nx-font-ui);
      font-size: 13px;
      color: var(--nx-text-mute);
      padding: 0;
      margin: 0;
    }

    .og-auto-fields {
      flex: 1;
      min-height: 0;
      overflow-y: auto;
      scrollbar-width: none;
      display: flex;
      flex-direction: column;
      gap: 14px;
    }
    .og-auto-field {
      display: flex;
      flex-direction: column;
      gap: 7px;
    }
    .og-auto-label {
      font-family: var(--nx-font-ui);
      font-size: 10.5px;
      font-weight: 700;
      letter-spacing: 0.06em;
      text-transform: uppercase;
      color: var(--nx-text-dim);
    }
    .og-auto-static {
      font-family: var(--nx-font-display);
      font-weight: 700;
      font-size: 13px;
      color: var(--nx-text);
    }
    .og-auto-chips {
      display: flex;
      flex-wrap: wrap;
      gap: 6px;
    }
    .og-auto-checks {
      display: flex;
      flex-direction: column;
      gap: 7px;
    }
    .og-auto-check {
      display: flex;
      align-items: center;
      gap: 8px;
      cursor: pointer;
      font-family: var(--nx-font-ui);
      font-size: 12.5px;
      color: var(--nx-text);
    }
    .og-auto-check input {
      accent-color: var(--nx-orange-500);
      width: 15px;
      height: 15px;
      cursor: pointer;
    }
    .og-auto-hint {
      margin: -3px 0 0;
      font-family: var(--nx-font-ui);
      font-size: 11px;
      line-height: 1.4;
      color: var(--nx-text-dim);
    }
    .og-auto-warn {
      margin: 0 0 8px;
      font-family: var(--nx-font-ui);
      font-size: 11.5px;
      line-height: 1.5;
      color: var(--nx-pending);
    }
    .og-auto-footer {
      flex: none;
      margin-top: 12px;
      padding-top: 12px;
      border-top: 1px solid var(--nx-line);
    }
    .og-auto-summary {
      margin: 0 0 10px;
      font-family: var(--nx-font-ui);
      font-size: 11.5px;
      line-height: 1.5;
      color: var(--nx-text-dim);
    }
    .og-auto-actions {
      display: flex;
      flex-wrap: wrap;
      gap: 8px;
    }
    .og-auto-skipped {
      margin: 0 0 10px;
      padding-left: 18px;
      font-family: var(--nx-font-ui);
      font-size: 11.5px;
      line-height: 1.6;
      color: var(--nx-text-dim);
    }

    /* ── Auto-agendamento no estreito: sheet em vez de coluna ──────────────────
       Empilhado, o painel caía DEPOIS da grade de 70dvh: pra chegar nos controles
       o organizador rolava a tela inteira, e aí perdia de vista a prévia que eles
       comandam. Vira um sheet sobre a grade, e "Ver na grade" o recolhe pra uma
       barra fina — a prévia tracejada volta a aparecer inteira sem perder o que
       já foi configurado. Fica abaixo do overlay de gravação (40) e da gaveta do
       shell (55/60): os dois têm de cobrir o sheet quando aparecem. */
    .og-auto-backdrop {
      position: fixed;
      inset: 0;
      z-index: 30;
      border: none;
      padding: 0;
      background: rgba(7, 7, 8, 0.6);
      backdrop-filter: blur(2px);
      cursor: pointer;
    }
    .og-auto-panel.sheet {
      position: fixed;
      z-index: 31;
      left: 0;
      right: 0;
      bottom: 0;
      max-height: 85dvh;
      border-radius: var(--nx-r-4) var(--nx-r-4) 0 0;
      border-bottom: none;
      box-shadow: 0 -20px 60px rgba(0, 0, 0, 0.5);
      padding-bottom: calc(20px + env(safe-area-inset-bottom, 0px));
    }
    .og-auto-close {
      display: grid;
      place-items: center;
      width: 32px;
      height: 32px;
      flex: none;
      border: none;
      border-radius: var(--nx-r-2);
      background: transparent;
      color: var(--nx-text-mute);
      cursor: pointer;
    }
    .og-auto-close:hover {
      color: var(--nx-text);
    }
    .og-auto-minibar {
      position: fixed;
      z-index: 31;
      left: 0;
      right: 0;
      bottom: 0;
      display: flex;
      align-items: center;
      gap: 12px;
      padding: 12px 16px calc(12px + env(safe-area-inset-bottom, 0px));
      background: var(--nx-surface-0);
      border-top: 1px solid var(--nx-line-strong);
      box-shadow: 0 -12px 32px rgba(0, 0, 0, 0.4);
    }
    .og-auto-minibar .og-auto-summary {
      flex: 1;
      min-width: 0;
      margin: 0;
    }
    .og-auto-minibar .og-auto-actions {
      flex: none;
      flex-wrap: nowrap;
    }
    /* A barra é fixa: sem esta folga ela cobre a última faixa de horário da grade. */
    .og-agenda-layout.with-minibar {
      padding-bottom: 88px;
    }
  `,
})
export class AgendamentoComponent {
  protected readonly ctx = inject(ChaveamentoContextService);
  private readonly agendaScroll = viewChild<ElementRef<HTMLElement>>('agendaScroll');
  private readonly teamFaces = inject(TeamFacesService);

  /** `?partida=`: a lista de jogos manda pra cá com a partida já escolhida ("Mudar horário"). */
  readonly partida = input<string>();

  protected readonly slotMin = SLOT_MIN;
  protected readonly busy = signal(false);
  /** Gravação do auto-agendamento em andamento — liga o overlay. */
  protected readonly autoApplying = signal(false);
  protected readonly feedback = signal<{ ok: boolean; message: string } | null>(null);
  protected readonly selectedMatchId = signal<string | null>(null);
  protected readonly selectedDayKey = signal<string>(dayKeyFromDate(new Date()));

  // ── Recorte (categoria, fase, busca, equipe em foco) ───────────────────────
  /** Categoria escolhida NA TELA — só vale quando a rota não fixa uma (agendamento
   *  do torneio inteiro). Na rota de categoria quem manda é o contexto. */
  private readonly categoryFilter = signal<string | null>(null);
  protected readonly roundFilter = signal<string | null>(null);
  protected readonly teamFilter = signal<string | null>(null);
  protected readonly query = signal('');
  /** Fila só com partidas de equipes já definidas. */
  protected readonly onlyReady = signal(false);
  /** Minutos da jornada selecionada em que o relógio está agora. */
  private readonly nowMin = signal(0);

  // ── Seleção em massa (remover agendamento de várias partidas de uma vez) ────
  protected readonly bulkMode = signal(false);
  protected readonly bulkSelectedIds = signal<ReadonlySet<string>>(new Set<string>());
  protected readonly confirmingBulkRemove = signal(false);

  // ── Painel de auto-agendamento ──────────────────────────────────────────────
  protected readonly autoOpen = signal(false);
  protected readonly autoLoading = signal(false);
  /** Largura em que o painel deixa de ser coluna lateral e vira sheet sobre a grade. */
  protected readonly narrow = signal(false);
  /** Sheet recolhido na barra fina — só existe no estreito. */
  protected readonly autoCollapsed = signal(false);
  /** Minutos do dia — o "começar a partir das", que vai como `dayStart`. */
  protected readonly autoStartMin = signal(0);
  protected readonly autoCourtIds = signal<readonly string[]>([]);
  protected readonly autoAvoidConflict = signal(true);
  protected readonly autoRespectDeps = signal(true);
  /** true = só a categoria selecionada; false = torneio inteiro. */
  protected readonly autoScopeCategory = signal(true);
  /** `matchOps.dynamicRescheduleEnabled` do torneio — config persistida (não um parâmetro
   *  desta execução do auto-agendamento), por isso é semeada na troca de torneio abaixo,
   *  não toda vez que o sheet abre como os dois checkboxes acima. */
  protected readonly autoDynamicReschedule = signal(false);
  protected readonly autoDynamicSaving = signal(false);
  private readonly autoSlotsSignal = signal<AutoScheduleSlot[]>([]);
  private readonly autoSkipped = signal<AutoScheduleSkip[]>([]);
  /** Descarta resposta de prévia que chega depois de outra mais nova. */
  private autoGeneration = 0;
  private autoDebounce: ReturnType<typeof setTimeout> | null = null;

  protected readonly headerSubtitle = computed(() => {
    const t = this.ctx.tournament();
    if (!t) return '';
    const cat = this.activeCategoryName();
    return cat ? `${t.name} · categoria ${cat}` : t.name;
  });

  protected readonly activeCategoryId = computed(() => this.ctx.selectedCategoryId() ?? this.categoryFilter());

  /** Nome e cor de cada categoria do torneio. A cor sai da posição na lista, então é a
   *  mesma em toda a tela e entre visitas. */
  private readonly categoryInfoById = computed(() => {
    const map = new Map<string, CategoryInfo>();
    (this.ctx.tournament()?.categories ?? []).forEach((c, i) => map.set(c.id, { name: c.name, tone: categoryTone(i) }));
    return map;
  });

  protected readonly activeCategoryName = computed(() => {
    const id = this.activeCategoryId();
    return id ? (this.categoryInfoById().get(id)?.name ?? null) : null;
  });

  private readonly filters = computed<AgendaFilters>(() => ({
    categoryId: this.activeCategoryId(),
    round: this.roundFilter(),
    teamId: this.teamFilter(),
    query: this.query(),
  }));

  /** Partidas dentro do recorte — a base da fila, dos contadores e do que fica aceso na grade. */
  private readonly matchesInScope = computed(() => {
    const filters = this.filters();
    const faces = this.teamFaces.facesByTeam();
    return this.ctx.matches().filter((m) => matchPassesFilters(m, filters, faces));
  });

  private readonly inScopeIds = computed(() => new Set(this.matchesInScope().map((m) => m.id)));

  /** Chips de categoria. Vazio quando a rota já fixa a categoria: ali o filtro seria
   *  uma segunda navegação brigando com o menu lateral. */
  protected readonly categoryOptions = computed<AgendaCategoryOption[]>(() => {
    if (this.ctx.selectedCategoryId() != null) return [];
    const pending = new Map<string, number>();
    for (const m of this.ctx.matches()) {
      // Em andamento já está em quadra: não é mais "falta agendar".
      if (!m.categoryId || m.scheduledAt || this.isFinished(m) || this.isLive(m) || m.status === 'canceled') continue;
      pending.set(m.categoryId, (pending.get(m.categoryId) ?? 0) + 1);
    }
    return [...this.categoryInfoById()].map(([id, info]) => ({ id, ...info, pending: pending.get(id) ?? 0 }));
  });

  /** Fases da categoria em vista (ou do torneio, sem categoria). */
  protected readonly rounds = computed(() => {
    const categoryId = this.activeCategoryId();
    return roundOptions(this.ctx.matches().filter((m) => !categoryId || m.categoryId === categoryId));
  });

  protected readonly hasExtraFilters = computed(
    () => this.roundFilter() != null || this.teamFilter() != null || this.query().trim().length > 0 || this.categoryFilter() != null,
  );

  protected readonly focusTeamLabel = computed<string | null>(() => {
    const teamId = this.teamFilter();
    if (!teamId) return null;
    for (const m of this.ctx.matches()) {
      if (m.teamAId === teamId) return m.team1Label.trim();
      if (m.teamBId === teamId) return m.team2Label.trim();
    }
    return 'equipe';
  });

  protected readonly progressSummary = computed(() => {
    const active = this.matchesInScope().filter((m) => m.status !== 'canceled');
    if (active.length === 0) return 'Nenhuma partida neste filtro';
    const scheduled = active.filter((m) => m.courtId && m.scheduledAt).length;
    return `${scheduled} de ${active.length} partidas com horário`;
  });

  /** Partidas agendadas por dia, dentro do recorte — o número no chip do dia. */
  private readonly dayCounts = computed(() => {
    const counts = new Map<string, number>();
    const keys = this.dayKeys();
    for (const m of this.matchesInScope()) {
      if (!m.courtId || !m.scheduledAt) continue;
      const key = keys.find((d) => matchBelongsToDay(m, d));
      if (key) counts.set(key, (counts.get(key) ?? 0) + 1);
    }
    return counts;
  });

  protected dayCount(dayKey: string): number {
    return this.dayCounts().get(dayKey) ?? 0;
  }

  protected categoryInfo(match: TournamentMatch): CategoryInfo | null {
    const map = this.categoryInfoById();
    // Torneio de categoria única: a etiqueta repetiria a mesma coisa em todo card.
    if (map.size < 2 || !match.categoryId) return null;
    return map.get(match.categoryId) ?? null;
  }

  protected setCategory(categoryId: string | null): void {
    this.categoryFilter.set(categoryId);
    // A fase é da categoria: "Grupo C" de uma não existe na outra.
    this.roundFilter.set(null);
    this.queueAutoPreview();
  }

  protected clearFilters(): void {
    this.categoryFilter.set(null);
    this.roundFilter.set(null);
    this.teamFilter.set(null);
    this.query.set('');
  }

  // ── Rei/Rainha da Praia ─────────────────────────────────────────────────────
  private readonly genderByCategory = computed(() => new Map((this.ctx.tournament()?.categories ?? []).map((c) => [c.id, c.gender])));

  private readonly kobNames = computed(() => kobShortAthleteNames(this.ctx.matches()));

  protected readonly scoreText = kobScoreText;

  /** Só jogos do formato à vista: as palavras da tela falam de atleta, não de equipe. */
  protected readonly onlyKobInScope = computed(() => {
    const categoryId = this.activeCategoryId();
    const rows = this.ctx.matches().filter((m) => !categoryId || m.categoryId === categoryId);
    return rows.length > 0 && rows.every((m) => m.kob);
  });

  protected isSlot(match: TournamentMatch): boolean {
    return isKobSlot(match);
  }

  /** "folga: Bia"; vazio quando ninguém folga (e nos outros formatos). */
  protected sitsOutText(match: TournamentMatch): string {
    return kobSitsOutText(match, this.kobNames());
  }

  private sideLabel(match: TournamentMatch, side: 'A' | 'B'): string {
    if (match.kob) return kobSideLabel(match, side, this.genderByCategory().get(match.categoryId ?? ''));
    return (side === 'A' ? match.team1Label : match.team2Label).trim();
  }

  /** Lados do Rei/Rainha da Praia: sem `teamId`, porque a dupla não é uma equipe inscrita. */
  private kobSides(match: TournamentMatch): readonly AgendaSide[] {
    const faces = this.teamFaces.facesByTeam();
    return (['A', 'B'] as const).map((side) => ({
      teamId: '',
      label: kobShortSideLabel(match, side, this.genderByCategory().get(match.categoryId ?? ''), this.kobNames()),
      faces: kobSideFaces(match, side, faces),
      pending: isKobSlot(match),
    }));
  }

  /** Os dois lados de cada duelo, com os rostos. Rodada King of the Court não tem
   *  lados — fica fora do mapa e a tela cai no rótulo único. */
  private readonly sidesByMatch = computed(() => {
    const faces = this.teamFaces.facesByTeam();
    const map = new Map<string, readonly AgendaSide[]>();
    for (const m of this.ctx.matches()) {
      if (m.koc) continue;
      if (m.kob) {
        map.set(m.id, this.kobSides(m));
        continue;
      }
      map.set(
        m.id,
        [
          { teamId: m.teamAId, label: m.team1Label.trim() },
          { teamId: m.teamBId, label: m.team2Label.trim() },
        ].map((side) => ({
          ...side,
          faces: side.teamId ? facesForTeam(faces, side.teamId, side.label) : [],
          pending: !side.teamId,
        })),
      );
    }
    return map;
  });

  private static readonly NO_SIDES: readonly AgendaSide[] = [];

  protected sides(match: TournamentMatch): readonly AgendaSide[] {
    return this.sidesById(match.id);
  }

  protected sidesById(matchId: string): readonly AgendaSide[] {
    return this.sidesByMatch().get(matchId) ?? AgendamentoComponent.NO_SIDES;
  }

  /** Mesmo deep-link do Grupos — só com torneio + categoria e enquanto não há jogos. */
  protected readonly seedsLink = computed<string[] | null>(() => {
    const tid = this.ctx.selectedTournamentId();
    const cid = this.ctx.selectedCategoryId();
    if (!tid || !cid) return null;
    if (this.ctx.matchesFiltered().length > 0) return null;
    return ['/painel/eventos', tid, 'categorias', cid, 'seeds'];
  });

  /** Quadras da grade. Sem torneio no contexto isto é `[]` — e uma grade sem coluna
   *  nenhuma nao tem onde clicar, entao o template corta antes, no estado
   *  "Torneio não está disponível". O caso real: `listMyTournaments` devolve vazio
   *  (sessão de conta apagada/sem acesso) enquanto as partidas, que são consultadas
   *  pelo tournamentId da rota numa coleção pública, continuam chegando. */
  protected readonly courts = computed(() => this.ctx.tournament()?.courts ?? []);

  protected readonly durationMin = computed(() => this.ctx.tournament()?.matchOps.defaultMatchDurationMin ?? 30);

  protected readonly startMin = computed(() => parseHHMM(this.ctx.tournament()?.matchOps.dayStart ?? '07:00'));
  /** Fim NOMINAL da jornada (`matchOps.dayEnd`) — é o que conta como "dentro da janela"
   *  no resumo do auto-agendamento. O eixo DESENHADO pode passar dele: ver `gridEnd`. */
  protected readonly endMin = computed(() => parseHHMM(this.ctx.tournament()?.matchOps.dayEnd ?? '24:00'));

  /** Dias do torneio (startAt..endAt na parede SP, máx. 14). Sem startAt, cai nos
   *  dayKeys das partidas + hoje — mesma regra do app (`tournamentDayKeys` /
   *  `tournamentDayKeysFromMatches`). */
  protected readonly dayKeys = computed<string[]>(() => {
    const t = this.ctx.tournament();
    const fromTournament = tournamentDayKeys(t?.startAt, t?.endAt);
    if (fromTournament.length > 0) return fromTournament;
    return tournamentDayKeysFromMatches(this.ctx.matches(), dayKeyFromDate(new Date()));
  });

  /** Barra fina no lugar do sheet — o painel segue aberto e configurado. */
  protected readonly autoMinibar = computed(() => this.autoOpen() && this.narrow() && this.autoCollapsed());

  constructor() {
    const destroyRef = inject(DestroyRef);

    const mq = window.matchMedia(COMPACT_QUERY);
    this.narrow.set(mq.matches);
    const onNarrowChange = (e: MediaQueryListEvent) => {
      this.narrow.set(e.matches);
      // Girar pra paisagem e voltar traria o painel recolhido de novo — o estado
      // não sobrevive à largura em que ele nem existe.
      if (!e.matches) this.autoCollapsed.set(false);
    };
    mq.addEventListener('change', onNarrowChange);
    destroyRef.onDestroy(() => mq.removeEventListener('change', onNarrowChange));

    // Grade ao vivo enquanto a tela está aberta: a partida que a mesa inicia (ou encerra)
    // aparece aqui sozinha. Antes a tela só lia as partidas ao abrir e depois de uma ação
    // dela mesma — o que acontecia na quadra só chegava com um recarregamento.
    const liveTournamentId = computed(() => this.ctx.tournament()?.id ?? null);
    effect((onCleanup) => {
      const tid = liveTournamentId();
      if (tid) onCleanup(this.ctx.watchMatchesLive(tid));
    });

    // Elencos (nome + foto) das equipes das partidas — sob demanda, o que já veio não volta.
    effect(() => this.teamFaces.ensure(this.ctx.matches().flatMap(matchTeamIds)));

    const tick = () => this.nowMin.set(minutesFromDayStart(new Date(), this.selectedDayKey()));
    effect(tick);
    const nowTimer = setInterval(tick, NOW_TICK_MS);
    destroyRef.onDestroy(() => clearInterval(nowTimer));

    // Ao trocar de torneio, aponta pro dia de hoje se estiver dentro do evento, senão pro 1º dia.
    // Abre a grade já na hora atual. Uma vez por torneio aberto: depois disso a rolagem é
    // do organizador, e o relógio andando (ou a partida chegando ao vivo) não a puxa de volta.
    // Em jornada que não é a de hoje não há "agora" — a grade segue abrindo no começo.
    // A escala do eixo muda quando entra uma partida curta (ou a prévia do auto-agendamento):
    // a rolagem acompanha, pra hora que estava no topo da grade continuar no topo.
    // Mede os cards a cada desenho, e também quando a coluna muda de largura ou a fonte
    // termina de carregar — as duas coisas mudam a quebra de linha sem passar pelo Angular.
    afterEveryRender({ read: () => this.measureCards() });
    if (typeof ResizeObserver !== 'undefined') {
      const resize = new ResizeObserver(() => this.measureCards());
      const watched = effect(() => {
        const scroller = this.agendaScroll()?.nativeElement;
        resize.disconnect();
        if (scroller) resize.observe(scroller);
      });
      destroyRef.onDestroy(() => {
        watched.destroy();
        resize.disconnect();
      });
    }
    void document.fonts?.ready.then(() => this.measureCards());

    let scrolledToNowFor: string | null = null;
    let lastAxis = this.axisScale();
    afterRenderEffect(() => {
      const scroller = this.agendaScroll()?.nativeElement;
      const tournamentId = this.ctx.tournament()?.id ?? null;
      const y = this.nowY();
      const axis = this.axisScale();
      const previous = lastAxis;
      lastAxis = axis;
      if (!scroller) return;
      if (tournamentId && y != null && scrolledToNowFor !== tournamentId) {
        scrolledToNowFor = tournamentId;
        scroller.scrollTop = Math.max(0, y - NOW_SCROLL_LEAD_PX);
        return;
      }
      if (scroller.scrollTop <= 0 || axis === previous) return;
      const topMinute = yToMinute(scroller.scrollTop, previous);
      scroller.scrollTop = Math.max(0, minuteToY(topMinute, axis));
    });

    let lastTournamentId: string | null = null;
    effect(() => {
      const t = this.ctx.tournament();
      if (!t || t.id === lastTournamentId) return;
      lastTournamentId = t.id;
      const keys = this.dayKeys();
      const today = dayKeyFromDate(new Date());
      this.selectedDayKey.set(keys.includes(today) ? today : (keys[0] ?? today));
      this.selectedMatchId.set(null);
      this.feedback.set(null);
      this.extraGridMin.set(0);
      this.clearFilters();
      this.autoDynamicReschedule.set(t.matchOps.dynamicRescheduleEnabled);
      this.closeAuto();
      this.exitBulkMode();
    });

    // Vem DEPOIS do efeito de troca de torneio, que limpa a seleção. Uma vez por partida:
    // depois disso a seleção é do organizador.
    let openedMatchId: string | null = null;
    effect(() => {
      const id = this.partida();
      if (!id || id === openedMatchId || !this.ctx.tournament()) return;
      const match = this.ctx.matches().find((m) => m.id === id);
      if (!match) return;
      openedMatchId = id;
      const dayKey = this.dayKeys().find((d) => match.scheduledAt != null && matchBelongsToDay(match, d));
      if (dayKey) this.selectedDayKey.set(dayKey);
      this.selectedMatchId.set(id);
    });
    destroyRef.onDestroy(() => this.cancelAutoDebounce());
  }

  protected readonly selectedMatch = computed(() => {
    const id = this.selectedMatchId();
    if (!id) return null;
    const match = this.ctx.matches().find((m) => m.id === id) ?? null;
    // Finalizada não fica selecionável pra reagendar/remover horário.
    return match && !this.isFinished(match) ? match : null;
  });

  /** Jogos com quadra + horário na JORNADA selecionada — que não é o mesmo que o dia de
   *  calendário do horário: a grade cheia transborda a meia-noite e o jogo das 00:30
   *  continua sendo da jornada anterior (é assim que o servidor grava o `dayKey`, e é
   *  nele que o reagendamento dinâmico se apoia). Partida que COMEÇOU sem horário (chamada
   *  pra quadra direto, ou aberta pela mesa) entra pela hora real de início — ver
   *  `gridPlacement`. Entram os de TODAS as categorias, sempre:
   *  eles ocupam quadra de verdade e o servidor conta com essa ocupação. Escondidos, o slot
   *  parecia livre e o clique só rendia "quadra ocupada"; o recorte apaga, não esconde. */
  private readonly placedOnDay = computed(() => {
    const opts = { dayKey: this.selectedDayKey(), dayStartMin: this.startMin(), fallbackDurMin: this.durationMin(), slotMin: SLOT_MIN };
    const placed: AgendaBloco[] = [];
    const inScope = this.inScopeIds();
    const now = this.nowMin();
    const latestNow = this.startMin() + GRID_MAX_SPAN_MIN;
    for (const match of this.ctx.matches()) {
      // Sem horário, a rodada KOTC em andamento dura o que a fase dela manda, não o padrão.
      const placement = gridPlacement(match, match.scheduledAt ? opts : { ...opts, fallbackDurMin: this.slotMinutesOf(match) });
      if (!placement) continue;
      // Em andamento: não há fim pra prometer. O card diz "desde" e cresce com o relógio
      // enquanto o jogo passa da duração prevista.
      const openEnded = placement.actual && this.isLive(match);
      const elapsed = now - placement.startMin;
      const durMin = openEnded && elapsed > placement.durMin && now < latestNow ? elapsed : placement.durMin;
      const drifted = placement.plannedStartMin != null && Math.abs(placement.plannedStartMin - placement.startMin) >= PLANNED_DRIFT_MIN;
      placed.push({
        match,
        startMin: placement.startMin,
        durMin,
        endMin: placement.startMin + durMin,
        foreign: !inScope.has(match.id),
        openEnded,
        plannedStartMin: drifted ? placement.plannedStartMin : null,
      });
    }
    return placed;
  });

  /** Tudo que está desenhado na grade da jornada — agendadas e as que começaram sem horário. */
  private readonly scheduledOnDay = computed(() => this.placedOnDay().map((b) => b.match));

  protected readonly blocks = computed(() => {
    const byCourt: Record<string, AgendaBloco[]> = {};
    for (const block of this.placedOnDay()) {
      byCourt[block.match.courtId] = [...(byCourt[block.match.courtId] ?? []), block];
    }
    return byCourt;
  });

  protected readonly hasDimmedBlocks = computed(() => Object.values(this.blocks()).some((list) => list.some((b) => b.foreign)));

  /** Outros jogos de quem está na partida selecionada. */
  private readonly selectedRelatedMatches = computed(() => {
    const sel = this.selectedMatch();
    if (!sel) return [];
    // Jogo já encerrado não disputa horário com ninguém.
    return relatedMatches(sel, this.ctx.matches(), this.teamFaces.facesByTeam()).filter((r) => !this.isFinished(r.match));
  });

  /** Os que já têm horário — acendem na grade pra mostrar onde o novo horário não cabe. */
  protected readonly relatedIds = computed<ReadonlySet<string>>(
    () => new Set(this.selectedRelatedMatches().filter((r) => r.match.scheduledAt).map((r) => r.match.id)),
  );

  protected readonly selectedRelated = computed<AgendaRelatedView[]>(() =>
    this.selectedRelatedMatches().map(({ match, sharedNames }) => {
      const category = this.categoryInfo(match)?.name;
      return {
        matchId: match.id,
        when: this.scheduleLabel(match) || 'Sem horário',
        title: this.matchLabel(match),
        meta: [this.previewMeta(match.id), category].filter(Boolean).join(' · '),
        shared: sharedNames.join(', '),
        scheduled: match.scheduledAt != null,
      };
    }),
  );

  /** "24/10 · 09:00 · Quadra 2"; vazio sem horário. */
  protected scheduleLabel(match: TournamentMatch): string {
    if (!match.scheduledAt) return '';
    return [this.matchDayLabel(match), this.timeLabel(match.scheduledAt), match.court].filter(Boolean).join(' · ');
  }

  /** Posição da linha do "agora" — nula fora da jornada desenhada (outro dia, ou
   *  antes/depois do eixo). */
  protected readonly nowY = computed<number | null>(() => {
    const now = this.nowMin();
    if (now <= this.startMin() || now >= this.gridEnd()) return null;
    return this.minToY(now);
  });

  // ── Auto-agendamento ────────────────────────────────────────────────────────

  protected readonly autoSlots = computed(() => this.autoSlotsSignal());

  private readonly matchById = computed(() => new Map(this.ctx.matches().map((m) => [m.id, m] as const)));

  /** Horários oferecidos em "começar a partir das" — mesma malha de 30min da grade. */
  protected readonly startOptions = computed(() => startTimeOptions(this.startMin(), this.endMin(), SLOT_MIN));

  protected readonly previewBlocks = computed(() =>
    this.autoOpen()
      ? previewBlocksByCourt(this.autoSlots(), { dayKey: this.selectedDayKey(), fallbackDurMin: this.durationMin() })
      : {},
  );

  // ── Eixo da grade ───────────────────────────────────────────────────────────

  /** Quanto o organizador esticou o eixo à mão ("+1 hora"). Zera na troca de dia e de
   *  torneio: é uma escolha sobre AQUELA jornada, não uma preferência da tela. */
  protected readonly extraGridMin = signal(0);

  /** Minuto em que termina o último bloco desenhado — agendado ou prévia. Passa de 1440
   *  quando a jornada atravessa a meia-noite. */
  private readonly lastBlockEndMin = computed(() => {
    let last = 0;
    for (const list of Object.values(this.blocks())) {
      for (const b of list) last = Math.max(last, b.startMin + b.durMin);
    }
    for (const list of Object.values(this.previewBlocks())) {
      for (const b of list) last = Math.max(last, b.startMin + b.durMin);
    }
    return last;
  });

  /** Fim do eixo desenhado: cresce além da jornada pra caber a madrugada. */
  protected readonly gridEnd = computed(() =>
    gridEndMin({
      dayStartMin: this.startMin(),
      dayEndMin: this.endMin(),
      lastBlockEndMin: this.lastBlockEndMin(),
      extraMin: this.extraGridMin(),
      slotMin: SLOT_MIN,
    }),
  );

  /** Altura de CADA minuto do eixo. A escala é por minuto: só amplia o trecho em que uma
   *  partida curta está em quadra, até ela ter a altura do card inteiro — o card nunca
   *  ganha altura que a partida não teve, nem encolhe o conteúdo pra caber. */
  /** Altura que o conteúdo de cada card pede, medida depois de desenhar. */
  private readonly cardHeights = signal<ReadonlyMap<string, number>>(new Map());

  /** Só grava quando a medida muda — é o que impede o ciclo medir → redesenhar → medir. */
  private measureCards(): void {
    const scroller = this.agendaScroll()?.nativeElement;
    if (!scroller) return;
    const next = measureCardHeights(scroller);
    if (!sameHeights(next, this.cardHeights())) this.cardHeights.set(next);
  }

  private readonly axisScale = computed(() => {
    const measured = this.cardHeights();
    const spans: AgendaSpan[] = this.placedOnDay().map((b) => ({ startMin: b.startMin, durMin: b.durMin, minPx: measured.get('m:' + b.match.id) }));
    for (const list of Object.values(this.previewBlocks())) {
      for (const p of list) spans.push({ startMin: p.startMin, durMin: p.durMin, minPx: measured.get('p:' + p.matchId) });
    }
    return agendaScale(spans, this.startMin(), this.rows() * SLOT_MIN);
  });

  protected readonly gridHeight = computed(() => this.minToY(this.startMin() + this.rows() * SLOT_MIN));

  protected slotTop(index: number): number {
    return this.minToY(this.startMin() + index * SLOT_MIN);
  }

  protected slotHeight(index: number): number {
    return this.slotTop(index + 1) - this.slotTop(index);
  }

  /** No slot ampliado a meia hora fica longe demais da seguinte: entra a marca do quarto. */
  protected hasQuarterMark(index: number): boolean {
    return this.slotHeight(index) >= QUARTER_MARKS_FROM_PX;
  }

  /** Onde o quarto de hora cai DENTRO do slot — a escala muda no meio dele. */
  protected quarterOffset(index: number): number {
    return this.minToY(this.startMin() + index * SLOT_MIN + SLOT_MIN / 2) - this.slotTop(index);
  }

  protected blockH(block: AgendaSpan): number {
    return blockHeightPx(block, this.axisScale());
  }

  protected readonly rows = computed(() => Math.max(1, Math.floor((this.gridEnd() - this.startMin()) / SLOT_MIN)));
  protected readonly rowIndexes = computed(() => Array.from({ length: this.rows() }, (_, i) => i));

  /** O "+1 hora" para ao completar 24h da abertura — dali em diante é o dia seguinte,
   *  que tem chip próprio. Some também sob o painel de auto-agendamento e na seleção em
   *  massa, onde não há agendamento manual pra fazer nos slots novos. */
  protected readonly canExtendGrid = computed(
    () => !this.autoOpen() && !this.bulkMode() && this.gridEnd() < this.startMin() + GRID_MAX_SPAN_MIN,
  );

  protected readonly showMidnightMark = computed(() => this.startMin() < 1440 && this.gridEnd() > 1440);

  /** Data do dia seguinte, na marca da virada. */
  protected readonly nextDayLabel = computed(() => this.dayLabel(dayKeyFromDate(spWallToDate(this.selectedDayKey(), 1440))));

  protected extendGrid(): void {
    this.extraGridMin.update((min) => min + 60);
  }

  /** Slots que o servidor jogou pra depois do fim da jornada: o auto-agendamento
   *  não consulta `matchOps.dayEnd`, então uma grade cheia transborda o dia. */
  private readonly autoOutOfWindow = computed(() => {
    const endMin = this.endMin();
    const dayKey = this.selectedDayKey();
    return this.autoSlots().filter((s) => minutesFromDayStart(new Date(s.start), dayKey) >= endMin).length;
  });

  /** O servidor devolveu partida em quadra que o organizador desmarcou — só
   *  acontece contra uma versão das functions anterior ao parâmetro `courtIds`,
   *  que ignora a seleção e agenda em todas as quadras. Sem esse guard a tela
   *  desenha a prévia errada como se estivesse certa. */
  protected readonly autoCourtsIgnored = computed(() => {
    const selected = new Set(this.autoCourtIds());
    if (selected.size === 0) return false;
    return this.autoSlots().some((slot) => !selected.has(slot.courtId));
  });

  protected readonly autoSummary = computed(() => {
    if (this.autoLoading()) return 'Calculando a grade…';
    if (this.autoCourtIds().length === 0) return 'Nenhuma quadra selecionada.';
    const total = this.autoSlots().length;
    if (total === 0) return 'Nenhuma partida elegível pra auto-agendar neste dia.';
    const parts = [`${total} partida(s) serão agendadas.`];
    const out = this.autoOutOfWindow();
    if (out > 0) parts.push(`${out} passa(m) do fim da jornada (${this.fmt(this.endMin())}).`);
    return parts.join(' ');
  });

  /** Puladas na gravação (quadra ocupada / descanso insuficiente) — o servidor só
   *  preenche isso no apply, nunca na prévia. */
  protected readonly skippedDetail = computed(() =>
    this.autoSkipped().map((s) => ({
      matchId: s.matchId,
      label: this.previewMeta(s.matchId),
      reason: s.reason,
    })),
  );

  protected isCourtSelected(courtId: string): boolean {
    return this.autoCourtIds().includes(courtId);
  }

  /** Rótulo único da prévia quando a partida não tem lados (rodada KOTC). */
  protected previewLabel(matchId: string): string {
    const match = this.matchById().get(matchId);
    return match ? this.matchLabel(match) : 'Partida';
  }

  /** Rodada KOTC não tem confronto: mostrar "A definir vs A definir" na fila de
   *  agendamento não diz NADA sobre o que se está agendando. O que identifica a
   *  rodada é a fase (já no `round`) e o tamanho do elenco. */
  protected matchLabel(m: TournamentMatch): string {
    const round = m.koc;
    if (round) {
      const size = round.teamIds.length;
      if (size > 0) return size === 1 ? '1 dupla' : `${size} duplas`;
      // Sem elenco, o que descreve a rodada são as VAGAS — é o que a torna
      // pré-reservável. Aqui só o número; de ONDE vem cada uma vai na linha de
      // apoio da fila, que é onde o organizador decide.
      const slots = round.qualifierSlots.length;
      if (slots > 0) return slots === 1 ? '1 vaga' : `${slots} vagas`;
      return 'Elenco a definir';
    }
    // Nome inteiro: o organizador precisa ler a equipe pra agendar, e "Fulan… vs
    // Beltr…" não diz quem é. O card da grade quebra a linha e cresce no hover.
    return `${this.sideLabel(m, 'A')} vs ${this.sideLabel(m, 'B')}`;
  }

  protected matchTitle(m: TournamentMatch): string {
    const round = m.koc;
    if (round) {
      const detail = round.teamIds.length > 0 ?
        `${round.teamIds.length} duplas` :
        round.qualifierSlots.join(' · ') || 'elenco a definir';
      return `${m.round ?? 'Rodada'} · ${detail}`;
    }
    return `${this.sideLabel(m, 'A')} vs ${this.sideLabel(m, 'B')}`;
  }

  /** Minutos que a partida ocupa na grade. A rodada KOTC tem a sua no snapshot
   *  (`configuredDurationSec`, que varia por fase) e some a troca — a mesma
   *  conta que o servidor IMPÕE ao gravar, pra prévia e grade não mentirem. */
  /** De onde vem cada vaga ("1º Rodada 1 · 2º Rodada 2"), vazio quando o elenco
   *  já existe ou quando a rodada ainda não tem nem vagas. */
  protected kocSlotsLabel(m: TournamentMatch): string {
    const round = m.koc;
    if (!round || round.teamIds.length > 0) return '';
    return round.qualifierSlots.join(' · ');
  }

  protected slotMinutesOf(m: TournamentMatch): number {
    const sec = m.koc?.configuredDurationSec ?? 0;
    if (sec <= 0) return this.durationMin();
    return Math.ceil(sec / 60) + KOC_CHANGEOVER_MIN;
  }

  protected previewMeta(matchId: string): string {
    const match = this.matchById().get(matchId);
    if (!match) return '#—';
    const parts = [`#${match.matchNumber || '—'}`];
    if (match.round) parts.push(match.round);
    const rest = this.sitsOutText(match);
    if (rest) parts.push(rest);
    return parts.join(' · ');
  }

  protected openAuto(): void {
    const t = this.ctx.tournament();
    if (!t || this.busy() || this.bulkMode()) return;
    this.selectedMatchId.set(null);
    this.feedback.set(null);
    this.autoSkipped.set([]);
    this.autoSlotsSignal.set([]);
    this.autoCourtIds.set(this.courts().map((c) => c.id));
    this.autoStartMin.set(this.startMin());
    this.autoAvoidConflict.set(true);
    this.autoRespectDeps.set(true);
    this.autoScopeCategory.set(this.activeCategoryId() != null);
    this.autoCollapsed.set(false);
    this.autoOpen.set(true);
    void this.runAutoPreview();
  }

  protected closeAuto(): void {
    this.cancelAutoDebounce();
    this.autoGeneration++;
    this.autoOpen.set(false);
    this.autoCollapsed.set(false);
    this.autoLoading.set(false);
    this.autoSlotsSignal.set([]);
  }

  /** "Ver na grade" — sai da frente da prévia sem perder a configuração. */
  protected collapseAuto(): void {
    this.autoCollapsed.set(true);
  }

  protected expandAuto(): void {
    this.autoCollapsed.set(false);
  }

  /** Esc fecha só o sheet: no desktop o painel é uma coluna, não um modal. */
  protected onEscape(): void {
    if (this.narrow() && this.autoOpen()) this.closeAuto();
  }

  protected selectDay(dayKey: string): void {
    if (this.selectedDayKey() === dayKey) return;
    this.selectedDayKey.set(dayKey);
    this.extraGridMin.set(0);
    this.queueAutoPreview();
  }

  protected setAutoStart(min: number): void {
    this.autoStartMin.set(min);
    this.queueAutoPreview();
  }

  protected toggleCourt(courtId: string): void {
    this.autoCourtIds.update((ids) => (ids.includes(courtId) ? ids.filter((id) => id !== courtId) : [...ids, courtId]));
    this.queueAutoPreview();
  }

  protected setAutoScope(onlyCategory: boolean): void {
    if (this.autoScopeCategory() === onlyCategory) return;
    this.autoScopeCategory.set(onlyCategory);
    this.queueAutoPreview();
  }

  protected toggleAvoidConflict(): void {
    this.autoAvoidConflict.update((v) => !v);
    this.queueAutoPreview();
  }

  protected toggleRespectDeps(): void {
    this.autoRespectDeps.update((v) => !v);
    this.queueAutoPreview();
  }

  /** Ao contrário dos dois acima, não mexe na prévia — é uma config persistida do
   *  torneio, gravada na hora via `updateMatchOpsSettings`. Otimista: marca já e
   *  reverte se o servidor recusar (sem stream local pra confirmar). */
  protected async toggleDynamicReschedule(): Promise<void> {
    const t = this.ctx.tournament();
    if (!t || this.autoDynamicSaving()) return;
    const next = !this.autoDynamicReschedule();
    this.autoDynamicReschedule.set(next);
    this.autoDynamicSaving.set(true);
    this.feedback.set(null);
    try {
      await updateMatchOpsSettings({ tournamentId: t.id, dynamicRescheduleEnabled: next });
    } catch (e) {
      this.autoDynamicReschedule.set(!next);
      this.feedback.set({ ok: false, message: (e as Error).message || 'Falha ao salvar o reagendamento dinâmico.' });
    } finally {
      this.autoDynamicSaving.set(false);
    }
  }

  protected recalcAuto(): void {
    this.cancelAutoDebounce();
    void this.runAutoPreview();
  }

  private cancelAutoDebounce(): void {
    if (this.autoDebounce == null) return;
    clearTimeout(this.autoDebounce);
    this.autoDebounce = null;
  }

  /** Recalcula a prévia após um respiro — mexer nos chips/checkboxes dispara uma
   *  chamada por mudança sem isso. */
  private queueAutoPreview(): void {
    if (!this.autoOpen()) return;
    this.cancelAutoDebounce();
    this.autoLoading.set(true);
    this.autoDebounce = setTimeout(() => {
      this.autoDebounce = null;
      void this.runAutoPreview();
    }, 300);
  }

  /** Parâmetros compartilhados por prévia e gravação — a grade só bate se as duas
   *  chamadas mandarem exatamente a mesma configuração. */
  private autoParams(tournamentId: string) {
    return {
      tournamentId,
      dayKey: this.selectedDayKey(),
      avoidAthleteConflict: this.autoAvoidConflict(),
      respectBracketDeps: this.autoRespectDeps(),
      dayStart: formatHHMM(this.autoStartMin()),
      courtIds: this.autoCourtIds(),
      categoryId: this.autoScopeCategory() ? this.activeCategoryId() : null,
    };
  }

  private async runAutoPreview(): Promise<void> {
    const t = this.ctx.tournament();
    if (!t || !this.autoOpen()) return;
    if (this.autoCourtIds().length === 0) {
      this.autoSlotsSignal.set([]);
      this.autoLoading.set(false);
      return;
    }
    const generation = ++this.autoGeneration;
    this.autoLoading.set(true);
    this.feedback.set(null);
    this.autoSkipped.set([]);
    try {
      const result = await autoScheduleTournamentDay({ ...this.autoParams(t.id), preview: true });
      if (generation !== this.autoGeneration) return;
      this.autoSlotsSignal.set(result.slots ?? []);
    } catch (e) {
      if (generation !== this.autoGeneration) return;
      this.autoSlotsSignal.set([]);
      this.feedback.set({ ok: false, message: (e as Error).message || 'Falha ao calcular a grade.' });
    } finally {
      if (generation === this.autoGeneration) this.autoLoading.set(false);
    }
  }

  protected async applyAuto(): Promise<void> {
    const t = this.ctx.tournament();
    if (!t || this.busy() || this.autoSlots().length === 0) return;
    this.cancelAutoDebounce();
    this.busy.set(true);
    this.autoApplying.set(true);
    this.feedback.set(null);
    this.autoSkipped.set([]);
    try {
      const result = await autoScheduleTournamentDay({ ...this.autoParams(t.id), preview: false });
      const skipped = result.skipped ?? [];
      const applied = result.applied ?? Math.max(0, (result.slots ?? []).length - skipped.length);
      this.autoSkipped.set(skipped);
      this.feedback.set({
        ok: applied > 0,
        message:
          applied > 0
            ? `${applied} partida(s) agendadas automaticamente.${skipped.length > 0 ? ` ${skipped.length} pulada(s):` : ''}`
            : 'Nenhuma partida foi agendada — todas foram puladas por conflito:',
      });
      await this.ctx.reloadMatches();
      this.closeAuto();
    } catch (e) {
      this.feedback.set({ ok: false, message: (e as Error).message || 'Falha no auto-agendamento.' });
    } finally {
      this.busy.set(false);
      this.autoApplying.set(false);
    }
  }

  /** Fila: jogos sem horário OU agendados em outro dia/sem quadra — nada some, a não
   *  ser pelo recorte que o organizador escolheu. */
  protected readonly fila = computed<TournamentMatch[]>(() => {
    const onGrid = new Set(this.scheduledOnDay().map((m) => m.id));
    const onlyReady = this.onlyReady();
    return this.matchesInScope()
      .filter((m) => !onGrid.has(m.id) && !this.isFinished(m) && m.status !== 'canceled' && (!onlyReady || isReadyToSchedule(m)))
      .sort((a, b) => a.matchNumber - b.matchNumber);
  });

  /** A fila como a tela a desenha: jogos do Rei/Rainha da Praia por fase e rodada. */
  protected readonly filaGroups = computed(() => kobScheduleGroups(this.fila(), (m) => this.categoryInfo(m)?.name ?? null));

  /** Partidas do recorte com quadra definida e ainda sem horário, por quadra. */
  protected readonly courtOnly = computed(() => {
    const byCourt: Record<string, TournamentMatch[]> = {};
    for (const m of this.fila()) {
      if (!m.courtId || m.scheduledAt) continue;
      (byCourt[m.courtId] ??= []).push(m);
    }
    return byCourt;
  });

  protected readonly hasCourtOnly = computed(() => Object.keys(this.courtOnly()).length > 0);

  protected readonly filaTitle = computed(() => {
    const n = this.fila().length;
    return n > 0 ? `Fila de partidas (${n})` : 'Fila de partidas';
  });

  protected readonly filaEmptyLabel = computed(() =>
    this.hasExtraFilters() || this.onlyReady() ? 'Nenhuma partida neste filtro' : 'Nenhuma partida aguardando horário',
  );

  /** Partidas marcadas no modo de seleção em massa — sobrevive à troca de dia
   *  de propósito, pra dar pra juntar seleção de dias diferentes numa só remoção. */
  protected readonly bulkSelectedMatches = computed<TournamentMatch[]>(() => {
    const ids = this.bulkSelectedIds();
    return this.ctx
      .matches()
      .filter((m) => ids.has(m.id))
      .sort((a, b) => a.matchNumber - b.matchNumber);
  });

  /** Em andamento agora (mesa aberta, chamada pra quadra ou primeiro ponto lançado). */
  protected isLive(match: TournamentMatch): boolean {
    return match.status === 'in_progress';
  }

  /** Partida encerrada — sem reagendar/remover horário. Placar sozinho só vale como
   *  "encerrada" FORA do andamento (doc antigo que ficou com resultado e sem status): a
   *  mesa ponto a ponto grava o set em curso desde o primeiro ponto, e por essa leitura
   *  toda partida ao vivo com placar saía verde na grade e sumia da fila. */
  protected isFinished(match: TournamentMatch): boolean {
    if (match.status === 'completed') return true;
    return match.score != null && match.status !== 'in_progress';
  }

  protected toggleSelectQueue(matchId: string): void {
    const match = this.ctx.matches().find((m) => m.id === matchId);
    if (match && this.isFinished(match)) return;
    this.selectedMatchId.update((cur) => (cur === matchId ? null : matchId));
    this.feedback.set(null);
  }

  protected toggleSelectBlock(match: TournamentMatch): void {
    if (this.isFinished(match) || this.autoOpen()) return;
    this.selectedMatchId.update((cur) => (cur === match.id ? null : match.id));
    this.feedback.set(null);
  }

  protected async scheduleAt(courtId: string, startMinOfDay: number): Promise<void> {
    const match = this.selectedMatch();
    if (!match || this.isFinished(match) || this.busy() || this.autoOpen()) return;
    const dayKey = this.selectedDayKey();
    const start = spWallToDate(dayKey, startMinOfDay);
    const end = new Date(start.getTime() + this.slotMinutesOf(match) * 60000);
    this.busy.set(true);
    this.feedback.set(null);
    try {
      const result = await scheduleMatch({ matchId: match.id, courtId, scheduleTime: start, scheduleEndTime: end, dayKey });
      const warnings = result.warnings ?? [];
      this.feedback.set({
        ok: true,
        message: warnings.length > 0 ? `Agendado com aviso: ${warnings.map((w) => w.message).join(' ')}` : `Partida agendada às ${this.wall(startMinOfDay)}.`,
      });
      this.selectedMatchId.set(null);
      await this.ctx.reloadMatches();
    } catch (e) {
      this.feedback.set({ ok: false, message: (e as Error).message || 'Falha ao agendar.' });
    } finally {
      this.busy.set(false);
    }
  }

  /** Define (ou tira) só a quadra de uma partida sem horário. A seleção fica: o passo
   *  seguinte natural é clicar no horário, e a quadra já escolhida não some com isso. */
  protected async assignCourt(match: TournamentMatch, courtId: string | null): Promise<void> {
    if (this.busy() || this.isFinished(match) || match.scheduledAt) return;
    this.busy.set(true);
    this.feedback.set(null);
    try {
      await assignMatchCourt({ matchId: match.id, courtId });
      const name = this.courts().find((c) => c.id === courtId)?.name;
      this.feedback.set({
        ok: true,
        message: name ? `${name} definida — as atletas já veem a quadra. Falta o horário.` : 'Quadra removida da partida.',
      });
      await this.ctx.reloadMatches();
    } catch (e) {
      this.feedback.set({ ok: false, message: (e as Error).message || 'Falha ao definir a quadra.' });
    } finally {
      this.busy.set(false);
    }
  }

  protected async unschedule(match: TournamentMatch): Promise<void> {
    if (this.busy() || this.isFinished(match)) return;
    this.busy.set(true);
    this.feedback.set(null);
    try {
      await unscheduleMatch(match.id);
      this.feedback.set({ ok: true, message: 'Horário removido — partida de volta à fila.' });
      this.selectedMatchId.set(null);
      await this.ctx.reloadMatches();
    } catch (e) {
      this.feedback.set({ ok: false, message: (e as Error).message || 'Falha ao remover horário.' });
    } finally {
      this.busy.set(false);
    }
  }

  protected toggleBulkMode(): void {
    if (this.busy() || this.autoOpen() || !this.ctx.tournament()) return;
    if (this.bulkMode()) {
      this.exitBulkMode();
      return;
    }
    this.selectedMatchId.set(null);
    this.feedback.set(null);
    this.bulkSelectedIds.set(new Set());
    this.bulkMode.set(true);
  }

  protected exitBulkMode(): void {
    this.bulkMode.set(false);
    this.bulkSelectedIds.set(new Set());
    this.confirmingBulkRemove.set(false);
  }

  /** Roteia o clique no bloco pro fluxo certo: seleção em massa ou o
   *  select-pra-reagendar/remover de sempre. */
  protected onBlockClick(match: TournamentMatch): void {
    if (this.bulkMode()) {
      this.toggleBulkSelect(match);
      return;
    }
    this.toggleSelectBlock(match);
  }

  protected toggleBulkSelect(match: TournamentMatch): void {
    if (!this.bulkMode() || this.isFinished(match) || this.busy() || this.autoOpen()) return;
    this.bulkSelectedIds.update((ids) => {
      const next = new Set(ids);
      if (next.has(match.id)) next.delete(match.id);
      else next.add(match.id);
      return next;
    });
  }

  protected openBulkConfirm(): void {
    if (this.bulkSelectedIds().size === 0 || this.busy()) return;
    this.confirmingBulkRemove.set(true);
  }

  protected dismissBulkConfirm(): void {
    this.confirmingBulkRemove.set(false);
  }

  protected async confirmBulkRemove(): Promise<void> {
    const ids = Array.from(this.bulkSelectedIds());
    if (ids.length === 0 || this.busy()) return;
    this.confirmingBulkRemove.set(false);
    this.busy.set(true);
    this.feedback.set(null);
    const results = await Promise.allSettled(ids.map((id) => unscheduleMatch(id)));
    this.feedback.set(this.bulkResultFeedback(results));
    this.exitBulkMode();
    await this.ctx.reloadMatches();
    this.busy.set(false);
  }

  /** Pura — separa a contagem/mensagem da chamada de rede pra dar pra testar sem
   *  depender da callable de verdade (mesmo pulo dos testes do auto-agendamento). */
  protected bulkResultFeedback(results: readonly PromiseSettledResult<unknown>[]): { ok: boolean; message: string } {
    const failed = results.filter((r) => r.status === 'rejected').length;
    const ok = results.length - failed;
    if (failed === 0) return { ok: true, message: `${ok} partida(s) voltaram pra fila.` };
    const failPart = failed === 1 ? '1 falhou' : `${failed} falharam`;
    if (ok === 0) {
      return { ok: false, message: `Nenhuma partida foi removida — ${failPart} (verifique se está em andamento ou já finalizada).` };
    }
    return { ok: true, message: `${ok} removida(s), ${failPart} (verifique se está em andamento ou já finalizada).` };
  }

  protected minToY(min: number): number {
    return minuteToY(min, this.axisScale());
  }

  /** Contagem da jornada — `24:00` é o fim do dia, não meia-noite. Fica pro que é
   *  contagem mesmo (o fim nominal no resumo); rótulo de horário na tela usa `wall`. */
  protected fmt(min: number): string {
    return formatHHMM(min);
  }

  /** Rótulo de horário na tela: o relógio vira na meia-noite (1440 → `00:00`). */
  protected wall(min: number): string {
    return wallClockLabel(min);
  }

  /** Dia da JORNADA da partida — o gravado, não o de calendário do horário. É o dia
   *  cujo chip a mostra na grade, então é o que a fila precisa dizer. */
  protected matchDayLabel(match: TournamentMatch): string {
    const dayKey = match.dayKey.trim() || (match.scheduledAt ? dayKeyFromDate(match.scheduledAt) : '');
    return this.dayLabel(dayKey);
  }

  protected dayLabel(dayKey: string): string {
    const [y, m, d] = dayKey.split('-').map(Number);
    if (!y || !m || !d) return dayKey;
    return `${String(d).padStart(2, '0')}/${String(m).padStart(2, '0')}`;
  }

  protected timeLabel(date: Date): string {
    return this.wall(minutesFromDayStart(date, dayKeyFromDate(date)));
  }
}
