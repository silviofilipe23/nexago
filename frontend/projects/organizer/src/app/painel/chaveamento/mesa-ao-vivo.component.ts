import { ChangeDetectionStrategy, Component, DestroyRef, computed, effect, inject, input, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { deleteField, serverTimestamp } from 'firebase/firestore';
import type { PillTone } from '../data/mock-data';
import { compactTeamLabel, initialsOf, truncateName } from '../data/mock-data';
import {
  applyBestOfChange,
  buildMedicalTimeoutEndWrite,
  buildMedicalTimeoutStartWrite,
  buildPointWrite,
  buildTechnicalTimeoutEndWrite,
  buildTechnicalTimeoutStartWrite,
  canCallTechnicalTimeout,
  countTechnicalTimeout,
  EMPTY_TECHNICAL_TIMEOUT_COUNTS,
  TECHNICAL_TIMEOUT_SECONDS,
  TECHNICAL_TIMEOUTS_PER_SET,
  technicalTimeoutRemainingSeconds,
  type TechnicalTimeoutCounts,
  buildUndoWrite,
  GAMES_UNDO_BLOCKED_MESSAGE,
  canReduceBestOf,
  courtLeftSide,
  elapsedSecondsFromStart,
  formatElapsedMmSs,
  formatMedicalTimeoutMmSs,
  hasUsedMedicalTimeout,
  lastUndoablePoint,
  liveSetToMap,
  medicalTimeoutRemainingSeconds,
  needsServingPlayer,
  needsStartingServe,
  recordPointTransaction,
  servingPlayerFields,
  servingTeamFields,
  setPointHint,
  setRulesLabel,
  setsWonOf,
  updateMatchFields,
  watchLiveMatch,
  watchPointEvents,
  type LiveMatch,
  type LivePointEvent,
  type MatchDisplayStatus,
  type PointWrite,
  type MatchSide,
  type MedicalTimeoutSlot,
  type RosterSizes,
  rosterSizeFromMemberUids,
  swappedServingPlayerSlots,
  withRosterSizes,
} from '@nexago/live-scoring';
import {
  courtSwitchInterval,
  effectiveScoringProfile,
  gamesLiveHint,
  gamesPointLabels,
  isAutoTechnicalTimeoutDue,
  isCourtSwitchDue,
  isSuperTiebreakSet,
  isTiebreakInProgress,
  setsWonBy,
  setTargetLabel,
} from '@nexago/sports';
import { isKingOfCourtMatchType, kocIsExpired, kocMatchPhaseLabel, kocRemainingLabel, normalizeMatchType } from '../data/koc';
import { isKingOfBeachMatchType } from '../data/kob';
import { organizerFirestore } from '../data/firestore';
import { organizerLiveScoringContext } from '../data/live-scoring-context';
import { liveCourtChangePayload } from '../data/match-court-change';
import { formatCourtLabel } from '../data/schedule-format';
import { fetchProfileNames, fetchTeamsByIds, teamMemberIds } from '../data/teams-repository';
import { AuthService } from '../../auth/auth.service';
import { saveBroadcastControl } from '../data/broadcast-control-repository';
import { environment } from '../../../environments/environment';
import { revertMatchToScheduled, scheduleMatch, updateLiveMatchScore, validateMatchResult } from '../data/organizer-ops.service';
import { OgAvatarComponent } from '../ui/avatar.component';
import { OgCardComponent } from '../ui/card.component';
import { OgConfirmDialogComponent } from '../ui/confirm-dialog.component';
import { OgPageHeaderComponent } from '../ui/page-header.component';
import { OgPillComponent } from '../ui/pill.component';
import { NxPageLoadingComponent } from '../../shared/loading/nx-page-loading.component';
import { NxSpinnerComponent } from '../../shared/loading/nx-spinner.component';
import { ChaveamentoContextService } from './chaveamento-context.service';
import {
  kobAriaNames,
  kobBusyTeamIds,
  kobPointsPerWin,
  kobProfilesFromFaces,
  kobShortAthleteNames,
  kobShortSideLabel,
  kobSideLabel,
  kobSidePlayers,
  kobWinText,
  type KobSidePlayer,
} from './kob-match-view';
import { OgKobSidePlayersComponent } from './kob-side-players.component';
import { MesaKocComponent } from './mesa-koc.component';
import { TeamFacesService } from './team-faces.service';

const STATUS_TONE: Record<MatchDisplayStatus, PillTone> = { scheduled: 'orange', in_progress: 'red', completed: 'green', canceled: 'dim' };
const STATUS_LABEL: Record<MatchDisplayStatus, string> = { scheduled: 'Agendada', in_progress: 'Ao vivo', completed: 'Encerrada', canceled: 'Cancelada' };

const TIME = new Intl.DateTimeFormat('pt-BR', { hour: '2-digit', minute: '2-digit', timeZone: 'America/Sao_Paulo' });

interface SetChipView {
  label: string;
  score: string | null;
  state: 'closed' | 'current' | 'upcoming';
}

interface FeedRowView {
  key: string;
  time: string;
  label: string;
  score: string;
  undo: boolean;
}

/** Posições do elenco (1..N) — individual só tem a 1; dupla, 1 e 2; equipe, até 5. */
function rosterSlots(size: number): MedicalTimeoutSlot[] {
  const n = Math.min(Math.max(Math.trunc(size), 1), 5);
  return Array.from({ length: n }, (_, i) => (i + 1) as MedicalTimeoutSlot);
}

/** Um atleta no seletor do tempo médico: quem é, de que lado, e se a cota dele já foi usada. */
interface MedicalOptionView {
  side: MatchSide;
  slot: MedicalTimeoutSlot;
  playerName: string;
  teamLabel: string;
  used: boolean;
}

/** Mesa ao vivo ponto a ponto — mesma função da mesa I1 do app
 *  (`organizer_match_live_table_page.dart`), com as MESMAS escritas: cada ponto roda a
 *  transação `recordPointTransaction` (sets/currentSetIndex/status/servingTeamId/resultA/B +
 *  evento em `pointEvents`), então a partida marcada aqui aparece ponto a ponto no app e no
 *  portal do atleta. O START é explícito e usa `updateLiveMatchScore` zerado: o servidor seta
 *  `In Progress` + `matchStartedAt` e atualiza `tournaments.liveMatchesNow` — a partida fica
 *  "ao vivo" pros atletas antes do primeiro ponto. O ponto que fecha a partida grava
 *  `Completed` + `winnerId` e o avanço de chave dispara sozinho no servidor. A tela é dirigida
 *  pelo doc em tempo real (`onSnapshot`), como no app — sem estado local de placar. */
/** O que a mesa mostra numa partida de games (spec multiesporte, 2b2). Exportada para teste. */
export interface MesaGamesView {
  mainA: string;
  mainB: string;
  gamesA: number;
  gamesB: number;
  rulesLabel: string;
  hint: string | null;
  tiebreak: boolean;
}

/** Visão de games da partida, ou `null` numa partida de pontos (que segue a tela de sempre). */
export function mesaGamesView(m: LiveMatch): MesaGamesView | null {
  const profile = effectiveScoringProfile(m.scoringProfile, m.bestOf);
  if (profile.kind !== 'sets_games') return null;
  const idx = Math.min(Math.max(m.currentSetIndex, 0), profile.bestOf - 1);
  const state = { sets: m.sets, currentSetIndex: m.currentSetIndex, currentGame: m.currentGame ?? { a: 0, b: 0 }, servingTeamId: m.servingTeamId };
  const labels = gamesPointLabels(state, profile);
  const set = m.sets[idx] ?? { a: 0, b: 0 };
  const tiebreak = isTiebreakInProgress(state, profile);
  const normalTiebreak = tiebreak && !isSuperTiebreakSet(profile, idx);
  return {
    mainA: labels.a,
    mainB: labels.b,
    gamesA: set.a,
    gamesB: set.b,
    rulesLabel: `${setTargetLabel(profile, idx)}${normalTiebreak ? ` · tie-break até ${profile.tiebreakTo}` : ''}`,
    hint: gamesLiveHint(state, profile, { teamAId: m.teamAId, teamBId: m.teamBId }),
    tiebreak,
  };
}

@Component({
  selector: 'og-mesa-ao-vivo',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [RouterLink, OgPageHeaderComponent, OgCardComponent, OgAvatarComponent, OgPillComponent, OgConfirmDialogComponent, NxPageLoadingComponent, NxSpinnerComponent, MesaKocComponent, OgKobSidePlayersComponent],
  providers: [TeamFacesService],
  template: `
    <og-page-header title="Mesa ao vivo" [subtitle]="headerSubtitle()">
      @if (isKingOfCourt()) {
        @if (status() === 'in_progress') {
          <span class="og-mesa-koc-live">
            <span class="og-mesa-koc-live-dot" aria-hidden="true"></span>
            Rodada ao vivo
          </span>
          @if (kocHeaderClock(); as clock) {
            <span class="og-mesa-koc-clock">{{ clock }}</span>
          }
        } @else if (kocCourtBadge(); as badge) {
          <span class="og-mesa-koc-badge" [class.done]="status() === 'completed'">{{ badge }}</span>
        }
        <a class="og-ghost-btn" [href]="'/telao/' + id()" target="_blank" rel="noopener">Abrir telão</a>
        @if (overlayHref(); as href) {
          <a class="og-ghost-btn" [href]="href" target="_blank" rel="noopener" title="Browser Source do OBS">Abrir overlay</a>
        }
        @if (isKocFinal()) {
          <button
            type="button"
            class="og-mini-btn og-mini-btn-primary"
            title="Liga o visual Grande final na transmissão do torneio (tela Transmissão)"
            (click)="ligarModoFinal()"
          >
            Final
          </button>
        }
        <a class="og-ghost-btn" [routerLink]="['/painel/eventos', id(), 'categorias', catId(), 'jogos']">Voltar</a>
      } @else {
        <a class="og-ghost-btn og-mesa-hdr-act" [routerLink]="['/painel/eventos', id(), 'categorias', catId(), 'jogos']">Voltar</a>
        @if (overlayHref(); as href) {
          <a class="og-ghost-btn og-mesa-hdr-act" [href]="href" target="_blank" rel="noopener" title="Browser Source do OBS">Abrir overlay</a>
        }
        @if (!isKobSlot()) {
          <a class="og-ghost-btn og-mesa-hdr-act" [routerLink]="['/painel/eventos', id(), 'categorias', catId(), 'placar', matchId()]">Placar completo</a>
        }
      }
    </og-page-header>

    <div class="og-wizard-body">
      <div class="og-wizard-col" [class.og-mesa-koc-wrap]="isKingOfCourt()">
        @if (!liveLoaded()) {
          <og-card><app-nx-page-loading title="Carregando partida…" subtitle="Conectando à mesa ao vivo" /></og-card>
        } @else if (!match()) {
          <og-card><p class="og-mesa-empty">Partida não encontrada — abra pela lista de jogos.</p></og-card>
        } @else if (isKingOfCourt()) {
          <!-- Rodada KOTC: mesa própria. A checagem vem ANTES de teamsReady(),
               que exige os dois lados definidos — a rodada não tem lados, então
               cairia no aviso de "aguardando as duas equipes" para sempre. -->
          <og-mesa-koc [id]="id()" [matchId]="matchId()" [catId]="catId()" />
        } @else if (isKobSlot()) {
          <og-card kicker="Vaga" [title]="slotTitle()">
            <p class="og-mesa-empty">A mesa abre quando a fase anterior terminar e a próxima for gerada: só então este jogo tem atletas. Até lá, só o horário e a quadra podem mudar.</p>
          </og-card>
        } @else if (!teamsReady()) {
          <og-card kicker="Mesa ao vivo" title="Aguardando as duas equipes">
            <p class="og-mesa-empty">A mesa só abre quando os dois lados da partida estiverem definidos na chave.</p>
          </og-card>
        } @else {
          <og-card class="og-mesa-scorecard">
            <div class="og-mesa-top">
              <div class="og-mesa-status">
                @if (status() === 'in_progress') {
                  <span class="og-dot og-dot-red og-dot-pulse"></span>
                }
                <og-pill [tone]="statusTone()">{{ statusLabel() }}</og-pill>
                <span class="og-mesa-meta">{{ metaLine() }}</span>
              </div>
              <span class="og-mesa-clock" aria-label="Tempo de partida">{{ elapsed() }}</span>
            </div>

            <div class="og-mesa-strip" role="list" aria-label="Sets">
              @for (chip of setStrip(); track chip.label) {
                <span class="og-mesa-set" role="listitem" [attr.data-state]="chip.state">
                  <span class="lbl">{{ chip.label }}</span>
                  <span class="val">{{ chip.score ?? '—' }}</span>
                </span>
              }
            </div>

            @if (askingServe()) {
              <div class="og-mesa-ask">
                <span class="og-mesa-ask-lbl">Quem começa sacando?</span>
                @for (side of SIDES; track side) {
                  <button
                    type="button"
                    class="og-mesa-askbtn"
                    [disabled]="saving()"
                    [attr.aria-label]="'Saque inicial para ' + sideLabel(side)"
                    (click)="chooseServe(side)"
                  >
                    {{ short(side, 22) }}
                  </button>
                }
              </div>
            }

            <!-- O andar de baixo do saque: qual ATLETA da dupla vai à linha. Não bloqueia o
                 ponto — o placar é o que não pode esperar. -->
            @if (askingServingPlayer(); as asking) {
              <div class="og-mesa-ask">
                <span class="og-mesa-ask-lbl">Quem saca por {{ short(asking.side, 20) }}?</span>
                @for (option of asking.players; track option.slot) {
                  <button
                    type="button"
                    class="og-mesa-askbtn"
                    [disabled]="saving()"
                    [attr.aria-label]="'Saque de ' + option.playerName"
                    (click)="chooseServingPlayer(option.slot)"
                  >
                    {{ truncate(option.playerName, 22) }}
                  </button>
                }
              </div>
            }

            <!-- As duplas aparecem do lado em que estão na areia: o lado que o árbitro escolheu
                 ("Trocar lado") com as trocas da regra contando dali — a mesma conta do telão. -->
            <div class="og-mesa-board" [class.pairs]="isKob()">
              @for (side of boardSides(); track side; let first = $first) {
                @if (!first) {
                  <div class="og-mesa-center">
                    <span class="og-mesa-sets">{{ winsOf(boardSides()[0]) }}<em>×</em>{{ winsOf(boardSides()[1]) }}</span>
                    <span class="og-mesa-sets-lbl">sets</span>
                  </div>
                }
                <div class="og-mesa-side">
                  @if (isKob()) {
                    <og-kob-side-players [players]="kobPlayers()[side]" [servingSlot]="servingSide() === side ? servingPlayerSlot() : 0" />
                  }
                  <button type="button" class="og-mesa-point" [disabled]="!canScore()" [attr.aria-label]="'Ponto para ' + sideAria(side)" (click)="point(side)">
                    @if (!isKob()) {
                      <span class="og-mesa-team">
                        <og-avatar [initials]="initialsOf(sideLabel(side))" [size]="34" />
                        <span class="og-mesa-name" [title]="sideLabel(side)">{{ truncate(sideLabel(side), 22) }}</span>
                        <!-- Telefone: o botão tem ~150px e o nome cortado em 22 letras virava "Ana S…"
                             justo onde o mesário confirma o lado. Lá vai o nome inteiro, em até 2 linhas. -->
                        <span class="og-mesa-name-full">{{ sideLabel(side) }}</span>
                        @if (servingSide() === side) {
                          <span class="og-mesa-serve" title="No saque">{{ serveBadge() }}</span>
                        }
                      </span>
                    }
                    <span class="og-mesa-score">{{ mainScoreOf(side) }}</span>
                    @if (gamesView(); as g) {
                      <span class="og-mesa-sets-lbl">{{ side === 'A' ? g.gamesA : g.gamesB }} games</span>
                    }
                    @if (canScore()) {
                      <span class="og-mesa-plus">+1 ponto</span>
                    }
                  </button>
                  <button
                    type="button"
                    class="og-ghost-btn og-mesa-minus"
                    [attr.aria-label]="'Tirar ponto de ' + sideAria(side)"
                    [disabled]="!canUndoSide(side)"
                    (click)="undoSide(side)"
                  >
                    −1
                  </button>
                  @if (status() === 'in_progress') {
                    <span class="og-mesa-to" [attr.aria-label]="'Tempos técnicos usados por ' + sideLabel(side)">
                      <b>tempo</b>
                      @for (i of technicalSlots; track i) {
                        <i [class.used]="technicalCounts()[side] > i"></i>
                      }
                    </span>
                  }
                </div>
              }
            </div>

            <div class="og-mesa-rules">
              <span>{{ rulesLabel() }}</span>
              @if (hint(); as h) {
                <og-pill tone="yellow">{{ h }}</og-pill>
              }
            </div>
            @if (courtSwitch(); as sw) {
              <p class="og-mesa-switch" role="status" [class.due]="sw.due">
                @if (sw.due) {
                  <strong>⇄ Troca de quadra!</strong> {{ sw.total }} pontos no set{{ isKob() ? '. Os dois lados trocam de quadra.' : ' — as duplas trocam de lado.' }}
                } @else if (isKob()) {
                  {{ kobCourtNote(sw.interval, sw.total) }}
                } @else {
                  Troca de quadra a cada {{ sw.interval }} pontos
                }
              </p>
            }

            @if (status() === 'in_progress') {
              <!-- No celular/tablet o placar + botões de ponto ocupam a 1ª tela;
                   sem esta faixa o "voltar ponto" ficava na carta de ações abaixo
                   da dobra. Sticky no polegar, igual à mesa KOTC. -->
              <div class="og-mesa-undo-bar">
                <button
                  type="button"
                  class="og-mini-btn og-mesa-undo"
                  [disabled]="saving() || lastPoint() === null"
                  (click)="undoLast()"
                >
                  @if (busyKey() === 'undo') {
                    <app-nx-spinner [size]="12" />
                  }
                  Voltar ponto
                </button>
              </div>
            }
          </og-card>

          @if (status() === 'scheduled') {
            <og-card kicker="Início" title="Partida ainda não iniciada" class="og-mesa-start-card">
              <p class="og-mesa-hint">Ao iniciar, a partida fica <strong>ao vivo</strong> no portal e no app dos atletas, com o placar acompanhando ponto a ponto.</p>
              <!-- O lado das duplas se escolhe antes do apito: a mesa e o telão de LED mostram cada
                   uma do lado em que está na areia desde o primeiro ponto. -->
              <div class="og-mesa-sides-pick">
                <span class="og-mesa-hint">À esquerda: <strong>{{ sideLabel(boardSides()[0]) }}</strong></span>
                <button type="button" class="og-mini-btn" [disabled]="saving()" (click)="swapSides()">⇄ Trocar lado</button>
              </div>
              <button type="button" class="og-mini-btn og-mini-btn-primary og-mesa-start" [disabled]="saving()" (click)="start()">
                @if (busyKey() === 'start') {
                  <app-nx-spinner [size]="14" tone="dark" />
                }
                {{ busyKey() === 'start' ? 'Iniciando…' : 'Iniciar partida' }}
              </button>
            </og-card>
          }

          @if (status() === 'completed') {
            <og-card kicker="Fim de jogo" title="Partida encerrada">
              <div class="og-banner win">{{ kobResultText() || 'Vitória de ' + winnerLabel() + ' — a chave avança automaticamente.' }}</div>
              <button type="button" class="og-ghost-btn" style="margin-top:12px" [disabled]="saving()" (click)="validate()">
                @if (busyKey() === 'validate') {
                  <app-nx-spinner [size]="12" />
                }
                {{ busyKey() === 'validate' ? 'Validando…' : 'Validar resultado' }}
              </button>
            </og-card>
          }

          @if (status() === 'in_progress') {
            <og-card kicker="Mesa" title="Ações">
              <div class="og-mesa-actions">
                <!-- "Voltar ponto" mora na faixa sticky do placar — aqui só as
                     ações secundárias, pra não competir com o alvo do toque. -->
                <button type="button" class="og-mini-btn" [disabled]="saving()" (click)="swapSides()">⇄ Trocar lado</button>
                <button type="button" class="og-mini-btn" [disabled]="saving()" (click)="swapServe()">{{ isKob() ? 'Trocar saque' : 'Saque dupla' }}</button>
                <button type="button" class="og-mini-btn" [disabled]="saving() || servingPlayerSlot() === 0 || servingRosterIsIndividual()" (click)="swapServingPlayer()">Saque atleta</button>
                <button type="button" class="og-mini-btn" [disabled]="saving() || !canOpenTechnical()" (click)="openTechnicalPicker()">Tempo técnico</button>
                <button type="button" class="og-mini-btn og-mesa-medical" [disabled]="saving() || !canOpenMedical()" (click)="openMedicalPicker()">Tempo médico</button>
                <button type="button" class="og-mini-btn og-mesa-revert" [disabled]="saving()" (click)="askRevert()">Tirar do ao vivo</button>
                <div class="og-filter-bar og-mesa-format">
                  @for (option of [1, 3]; track option) {
                    <button type="button" class="og-chip" [class.active]="bestOf() === option" [disabled]="saving()" (click)="setFormat(option)">
                      {{ option === 1 ? 'Set único' : 'MD3' }}
                    </button>
                  }
                </div>
              </div>
            </og-card>
          }

          <!-- Quadra com problema, ou outra liberou antes: a mesa troca a quadra da partida
               sem sair da tela — antes ou durante o jogo. Mesma callable do Agendamento. -->
          @if ((status() === 'scheduled' || status() === 'in_progress') && courts().length > 0) {
            <og-card kicker="Quadra" [title]="courtTitle()" class="og-mesa-court-card">
              <div class="og-filter-bar og-mesa-courts" role="group" aria-label="Quadra da partida">
                @for (c of courts(); track c.id) {
                  <button
                    type="button"
                    class="og-chip og-mesa-court-chip"
                    [class.active]="currentCourtId() === c.id"
                    [attr.aria-pressed]="currentCourtId() === c.id"
                    [disabled]="saving()"
                    (click)="askCourtChange(c.id)"
                  >
                    {{ c.name }}
                    @if (liveCourtIds().has(c.id)) {
                      <span class="og-mesa-court-live" title="Outra partida ao vivo nesta quadra">ao vivo</span>
                    }
                  </button>
                }
              </div>
              <p class="og-mesa-hint og-mesa-court-hint">
                Toque numa quadra pra mudar a partida de lugar. O horário continua o mesmo; telão, overlay e app dos atletas passam a mostrar a quadra nova.
              </p>
            </og-card>
          }

          @if (feedback(); as fb) {
            <div class="og-banner" [class.win]="fb.ok">{{ fb.message }}</div>
          }

          <!-- Telefone: os atalhos do cabeçalho (que ali some) descem pro pé da mesa. "Voltar"
               não vem junto — a seta da barra superior já faz isso. -->
          <div class="og-mesa-links">
            <a class="og-mesa-link" [routerLink]="['/painel/eventos', id(), 'categorias', catId(), 'placar', matchId()]">Placar completo</a>
            @if (overlayHref(); as href) {
              <a class="og-mesa-link" [href]="href" target="_blank" rel="noopener">Abrir overlay</a>
            }
          </div>

          @if (feed().length > 0) {
            <og-card kicker="Ponto a ponto" title="Últimos lances" pad="sm" class="og-mesa-feed-card">
              <ul class="og-mesa-feed">
                @for (row of feed(); track row.key) {
                  <li [class.undo]="row.undo">
                    <span class="t">{{ row.time }}</span>
                    <span class="l">{{ row.label }}</span>
                    <span class="s">{{ row.score }}</span>
                  </li>
                }
              </ul>
            </og-card>
          }
        }
      </div>
    </div>

    <!-- Tempo médico: o atendimento vem do DOC, então o overlay cobre a mesa em TODAS as
         superfícies ao mesmo tempo e a contagem é a mesma em todas (derivada do carimbo do
         servidor, sem escrita durante os 5 minutos). -->
    @if (medical(); as m) {
      <div class="og-mesa-medical-overlay" role="dialog" aria-live="polite">
        <div class="og-mesa-medical-box">
          <span class="og-mesa-medical-kicker">TEMPO MÉDICO · 5 MINUTOS</span>
          <strong class="og-mesa-medical-name">{{ m.playerName }}</strong>
          <span class="og-mesa-medical-team">{{ m.teamLabel }}</span>
          <span class="og-mesa-medical-clock" [class.over]="m.ended">{{ m.clock }}</span>
          @if (m.ended) {
            <span class="og-mesa-medical-done">ATENDIMENTO ENCERRADO</span>
          }
          <button type="button" class="og-mini-btn og-mini-btn-primary" [disabled]="saving()" (click)="endMedical()">Encerrar atendimento</button>
        </div>
      </div>
    } @else if (medicalPickerOpen()) {
      <div class="og-mesa-medical-overlay" role="dialog">
        <div class="og-mesa-medical-box">
          <span class="og-mesa-medical-kicker">QUEM VAI SER ATENDIDO?</span>
          <span class="og-mesa-medical-team">Atendimento de 5 minutos — um por atleta na partida.</span>
          <div class="og-mesa-medical-list">
            @for (option of medicalOptions(); track option.side + option.slot) {
              <button type="button" class="og-mesa-medical-opt" [disabled]="option.used || saving()" (click)="startMedical(option)">
                <span class="badge">{{ option.side }}</span>
                <span class="who">
                  <b>{{ option.playerName }}</b>
                  <i>{{ short(option.side, 24) }}</i>
                </span>
                <span class="state">{{ option.used ? 'já usou' : 'disponível' }}</span>
              </button>
            }
          </div>
          <button type="button" class="og-mini-btn" (click)="cancelMedicalPicker()">Cancelar</button>
        </div>
      </div>
    } @else if (technicalView(); as t) {
      <!-- Tempo técnico: a cota é só desta tela; o minuto em andamento vai pro doc pro overlay de
           transmissão entrar sozinho. Não trava o ponto no doc — a mesa só cobre a tela. -->
      <div class="og-mesa-medical-overlay" role="dialog" aria-live="polite">
        <div class="og-mesa-medical-box">
          <span class="og-mesa-medical-kicker">{{ t.auto ? 'TEMPO TÉCNICO AUTOMÁTICO' : 'TEMPO TÉCNICO · ' + t.number + 'º DO SET' }}</span>
          <strong class="og-mesa-medical-name">{{ t.teamLabel }}</strong>
          <span class="og-mesa-medical-clock" [class.over]="t.ended">{{ t.clock }}</span>
          @if (t.ended) {
            <span class="og-mesa-medical-done">TEMPO ENCERRADO</span>
          }
          <button type="button" class="og-mini-btn og-mini-btn-primary" (click)="endTechnical()">Encerrar tempo</button>
        </div>
      </div>
    } @else if (technicalPickerOpen()) {
      <div class="og-mesa-medical-overlay" role="dialog" (click)="cancelTechnicalPicker()">
        <div class="og-mesa-medical-box" (click)="$event.stopPropagation()">
          <span class="og-mesa-medical-kicker">QUEM PEDIU TEMPO TÉCNICO?</span>
          <span class="og-mesa-medical-team">1 minuto — {{ technicalPerSet }} por {{ isKob() ? 'lado' : 'equipe' }} em cada set.</span>
          <div class="og-mesa-medical-list">
            @for (side of technicalSides; track side) {
              <button type="button" class="og-mesa-medical-opt" [disabled]="!canCallTechnical(side)" (click)="startTechnical(side)">
                <span class="badge">{{ side }}</span>
                <span class="who">
                  <b>{{ short(side, 24) }}</b>
                  <i>{{ technicalCounts()[side] }} de {{ technicalPerSet }} usados</i>
                </span>
                <span class="state">{{ canCallTechnical(side) ? 'disponível' : 'esgotado' }}</span>
              </button>
            }
          </div>
          <button type="button" class="og-mini-btn" (click)="cancelTechnicalPicker()">Cancelar</button>
        </div>
      </div>
    }

    @if (courtPending(); as c) {
      <og-confirm-dialog
        [title]="'Trocar para ' + c.name + '?'"
        [message]="courtChangeMessage()"
        confirmLabel="Trocar quadra"
        [busy]="saving()"
        [error]="courtError()"
        (confirmed)="changeCourt()"
        (cancelled)="dismissCourtChange()"
      />
    }

    @if (confirmingRevert()) {
      <og-confirm-dialog
        title="Tirar a partida do ao vivo?"
        [message]="revertMessage()"
        confirmLabel="Tirar do ao vivo"
        [destructive]="true"
        [busy]="saving()"
        [error]="revertError()"
        (confirmed)="revert()"
        (cancelled)="dismissRevert()"
      />
    }
  `,
  styles: `
    .og-mesa-top {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 12px;
    }
    .og-mesa-status {
      display: flex;
      align-items: center;
      gap: 8px;
      min-width: 0;
    }
    .og-mesa-meta {
      font-family: var(--nx-font-ui);
      font-size: 12px;
      color: var(--nx-text-dim);
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }
    .og-mesa-clock {
      font-family: var(--nx-font-mono);
      font-weight: 700;
      font-size: 18px;
      color: var(--nx-orange-500);
    }
    .og-mesa-strip {
      display: flex;
      gap: 8px;
      margin-top: 14px;
    }
    .og-mesa-set {
      display: flex;
      flex-direction: column;
      align-items: center;
      gap: 2px;
      padding: 6px 12px;
      border-radius: var(--nx-r-2);
      border: 1px solid var(--nx-line);
      background: var(--nx-surface-0);
    }
    .og-mesa-set .lbl {
      font-family: var(--nx-font-mono);
      font-size: 9px;
      font-weight: 600;
      letter-spacing: 0.12em;
      text-transform: uppercase;
      color: var(--nx-text-dim);
    }
    .og-mesa-set .val {
      font-family: var(--nx-font-mono);
      font-weight: 700;
      font-size: 13px;
      color: var(--nx-text);
    }
    .og-mesa-set[data-state='current'] {
      border-color: var(--nx-orange-500);
    }
    .og-mesa-set[data-state='current'] .lbl {
      color: var(--nx-orange-500);
    }
    .og-mesa-set[data-state='upcoming'] .val {
      color: var(--nx-text-mute);
    }
    .og-mesa-medical {
      border-color: color-mix(in srgb, var(--nx-live) 40%, transparent);
      color: var(--nx-live);
    }
    .og-mesa-to {
      display: flex;
      align-items: center;
      justify-content: center;
      gap: 5px;
      font-family: var(--nx-font-mono);
      font-size: 10px;
      letter-spacing: 0.1em;
      text-transform: uppercase;
      color: var(--nx-text-mute);
    }
    .og-mesa-to i {
      width: 8px;
      height: 8px;
      border-radius: 50%;
      border: 1px solid var(--nx-text-mute);
    }
    .og-mesa-to i.used {
      background: var(--nx-text-mute);
    }
    .og-mesa-medical-overlay {
      position: fixed;
      inset: 0;
      z-index: 60;
      display: grid;
      place-items: center;
      padding: 20px;
      background: rgba(0, 0, 0, 0.72);
      backdrop-filter: blur(10px);
    }
    .og-mesa-medical-box {
      display: flex;
      flex-direction: column;
      align-items: center;
      gap: 10px;
      width: min(420px, 100%);
      padding: 24px 20px;
      border-radius: var(--nx-r-3);
      border: 1px solid var(--nx-line);
      background: var(--nx-surface-1);
      text-align: center;
    }
    .og-mesa-medical-kicker {
      font-family: var(--nx-font-mono);
      font-size: 11px;
      font-weight: 700;
      letter-spacing: 0.12em;
      color: var(--nx-live);
    }
    .og-mesa-medical-name {
      font-family: var(--nx-font-ui);
      font-size: 22px;
      color: var(--nx-text);
    }
    .og-mesa-medical-team {
      font-family: var(--nx-font-ui);
      font-size: 12px;
      color: var(--nx-text-dim);
    }
    .og-mesa-medical-clock {
      font-family: var(--nx-font-mono);
      font-size: 56px;
      font-weight: 700;
      line-height: 1;
      color: var(--nx-text);
    }
    .og-mesa-medical-clock.over {
      color: var(--nx-live);
    }
    .og-mesa-medical-done {
      font-family: var(--nx-font-mono);
      font-size: 12px;
      font-weight: 700;
      letter-spacing: 0.1em;
      color: var(--nx-win);
    }
    .og-mesa-medical-list {
      display: flex;
      flex-direction: column;
      gap: 8px;
      width: 100%;
    }
    .og-mesa-medical-opt {
      display: flex;
      align-items: center;
      gap: 10px;
      /* Alvo de mesário na areia. */
      min-height: 52px;
      padding: 8px 12px;
      border-radius: var(--nx-r-2);
      border: 1px solid var(--nx-line);
      background: var(--nx-surface-0);
      color: var(--nx-text);
      cursor: pointer;
      text-align: left;
    }
    .og-mesa-medical-opt:disabled {
      opacity: 0.45;
      cursor: default;
    }
    .og-mesa-medical-opt .badge {
      display: grid;
      place-items: center;
      width: 24px;
      height: 24px;
      border-radius: 7px;
      background: var(--nx-orange-500);
      color: #fff;
      font-family: var(--nx-font-mono);
      font-size: 12px;
      font-weight: 700;
    }
    .og-mesa-medical-opt .who {
      display: flex;
      flex-direction: column;
      min-width: 0;
      flex: 1;
    }
    .og-mesa-medical-opt .who b {
      font-family: var(--nx-font-ui);
      font-size: 14px;
      overflow: hidden;
      text-overflow: ellipsis;
      white-space: nowrap;
    }
    .og-mesa-medical-opt .who i {
      font-family: var(--nx-font-mono);
      font-style: normal;
      font-size: 10px;
      color: var(--nx-text-dim);
    }
    .og-mesa-medical-opt .state {
      font-family: var(--nx-font-mono);
      font-size: 10px;
      color: var(--nx-text-dim);
    }
    .og-mesa-ask {
      display: flex;
      align-items: center;
      gap: 10px;
      flex-wrap: wrap;
      margin-top: 14px;
      padding: 10px 12px;
      border-radius: var(--nx-r-2);
      border: 1px solid color-mix(in srgb, var(--nx-orange-500) 32%, var(--nx-line));
      background: color-mix(in srgb, var(--nx-orange-500) 7%, transparent);
    }
    .og-mesa-ask-lbl {
      font-family: var(--nx-font-mono);
      font-size: 10px;
      font-weight: 600;
      letter-spacing: 0.12em;
      text-transform: uppercase;
      color: var(--nx-orange-500);
    }
    /* Alvo de mesário na quadra: 40px de altura mesmo numa faixa temporária. */
    .og-mesa-askbtn {
      min-height: 40px;
      padding: 0 14px;
      border-radius: var(--nx-r-2);
      border: 1px solid color-mix(in srgb, var(--nx-orange-500) 42%, var(--nx-line));
      background: var(--nx-surface-0);
      color: var(--nx-text);
      font-family: var(--nx-font-display);
      font-weight: 700;
      font-size: 13px;
      cursor: pointer;
      transition: border-color var(--nx-d-fast) var(--nx-ease-out);
    }
    .og-mesa-askbtn:not(:disabled):hover {
      border-color: var(--nx-orange-500);
    }
    .og-mesa-askbtn:disabled {
      opacity: 0.5;
      pointer-events: none;
    }
    .og-mesa-board {
      display: flex;
      align-items: stretch;
      gap: 14px;
      margin-top: 16px;
    }
    /* Rei/Rainha da Praia: os atletas ficam em cima, o botão é só o placar. */
    .og-mesa-board.pairs .og-mesa-point {
      min-height: 168px;
      justify-content: center;
    }
    @media (max-width: 640px) {
      .og-mesa-board.pairs {
        flex-direction: column;
      }
    }
    .og-mesa-sides-pick {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 12px;
      flex-wrap: wrap;
      margin-bottom: 14px;
    }
    .og-mesa-sides-pick .og-mesa-hint {
      margin: 0;
    }
    .og-mesa-side {
      flex: 1;
      display: flex;
      flex-direction: column;
      gap: 8px;
      min-width: 0;
    }
    .og-mesa-point {
      display: flex;
      flex-direction: column;
      align-items: center;
      gap: 10px;
      padding: 18px 12px 14px;
      border-radius: var(--nx-r-3);
      border: 1px solid var(--nx-line);
      background: var(--nx-surface-0);
      cursor: pointer;
      transition: border-color var(--nx-d-fast) var(--nx-ease-out);
    }
    .og-mesa-point:not(:disabled):hover {
      border-color: var(--nx-orange-500);
    }
    .og-mesa-point:disabled {
      cursor: default;
    }
    .og-mesa-team {
      display: flex;
      align-items: center;
      justify-content: center;
      gap: 8px;
      width: 100%;
      min-width: 0;
    }
    .og-mesa-name {
      font-family: var(--nx-font-display);
      font-weight: 700;
      font-size: 14px;
      color: var(--nx-text);
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }
    .og-mesa-serve {
      font-family: var(--nx-font-mono);
      font-size: 8.5px;
      font-weight: 700;
      letter-spacing: 0.14em;
      color: var(--nx-orange-500);
      border: 1px solid var(--nx-orange-500);
      border-radius: var(--nx-r-pill);
      padding: 2px 7px;
    }
    .og-mesa-score {
      font-family: var(--nx-font-display);
      font-weight: 800;
      font-size: 56px;
      line-height: 1;
      color: var(--nx-text);
      font-variant-numeric: tabular-nums;
    }
    .og-mesa-plus {
      font-family: var(--nx-font-mono);
      font-size: 10.5px;
      font-weight: 600;
      letter-spacing: 0.1em;
      text-transform: uppercase;
      color: var(--nx-orange-500);
    }
    .og-mesa-minus {
      align-self: center;
      min-width: 64px;
      justify-content: center;
    }
    .og-mesa-minus:disabled {
      opacity: 0.4;
      pointer-events: none;
    }
    .og-mesa-undo-bar {
      display: flex;
      margin-top: 14px;
      padding-top: 12px;
      border-top: 1px solid var(--nx-line);
    }
    .og-mesa-undo {
      flex: 1;
      justify-content: center;
      min-height: 44px;
    }
    .og-mesa-center {
      display: flex;
      flex-direction: column;
      align-items: center;
      justify-content: center;
      gap: 2px;
      min-width: 74px;
    }
    .og-mesa-sets {
      font-family: var(--nx-font-display);
      font-weight: 800;
      font-size: 24px;
      color: var(--nx-orange-500);
    }
    .og-mesa-sets em {
      font-style: normal;
      color: var(--nx-text-dim);
      font-size: 16px;
      margin: 0 4px;
    }
    .og-mesa-sets-lbl {
      font-family: var(--nx-font-mono);
      font-size: 10px;
      letter-spacing: 0.14em;
      text-transform: uppercase;
      color: var(--nx-text-dim);
    }
    .og-mesa-rules {
      display: flex;
      align-items: center;
      gap: 10px;
      margin-top: 14px;
      font-family: var(--nx-font-mono);
      font-size: 11px;
      color: var(--nx-text-dim);
    }
    .og-mesa-switch {
      margin: 8px 0 0;
      font-family: var(--nx-font-ui);
      font-size: 12px;
      color: var(--nx-text-dim);
    }
    .og-mesa-switch.due {
      padding: 10px 12px;
      border-radius: 10px;
      font-size: 14px;
      color: var(--nx-text);
      background: color-mix(in srgb, var(--nx-brand, #f5b301) 22%, transparent);
      border: 1px solid var(--nx-brand, #f5b301);
    }
    .og-mesa-hint {
      font-family: var(--nx-font-ui);
      font-size: 12.5px;
      color: var(--nx-text-mute);
      margin: 0 0 12px;
    }
    .og-mesa-courts {
      flex-wrap: wrap;
    }
    .og-mesa-court-chip {
      gap: 6px;
      min-height: 40px;
    }
    .og-mesa-court-live {
      font-family: var(--nx-font-mono);
      font-size: 10px;
      font-weight: 600;
      letter-spacing: 0.08em;
      text-transform: uppercase;
      color: var(--nx-live);
    }
    .og-mesa-court-hint {
      margin: 10px 0 0;
    }
    .og-mesa-start {
      min-height: 44px;
      padding-inline: 22px;
    }
    .og-mesa-actions {
      display: flex;
      align-items: center;
      gap: 10px;
      flex-wrap: wrap;
    }
    .og-mesa-revert {
      color: var(--nx-live);
      border-color: color-mix(in srgb, var(--nx-live) 45%, var(--nx-line));
    }
    .og-mesa-format {
      margin-left: auto;
    }
    .og-mesa-feed {
      list-style: none;
      margin: 0;
      padding: 0;
      display: flex;
      flex-direction: column;
    }
    .og-mesa-feed li {
      display: flex;
      align-items: center;
      gap: 12px;
      padding: 7px 2px;
      border-bottom: 1px solid var(--nx-line);
      font-family: var(--nx-font-ui);
      font-size: 12.5px;
      color: var(--nx-text);
    }
    .og-mesa-feed li:last-child {
      border-bottom: none;
    }
    .og-mesa-feed li.undo {
      color: var(--nx-text-dim);
    }
    .og-mesa-feed .t {
      font-family: var(--nx-font-mono);
      font-size: 11px;
      color: var(--nx-text-dim);
      width: 44px;
    }
    .og-mesa-feed .l {
      flex: 1;
      min-width: 0;
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }
    .og-mesa-feed .s {
      font-family: var(--nx-font-mono);
      font-weight: 700;
      font-size: 12px;
    }
    .og-mesa-empty {
      font-family: var(--nx-font-ui);
      font-size: 13px;
      color: var(--nx-text-mute);
      margin: 0;
    }
    .og-mesa-koc-wrap {
      max-width: none;
      width: 100%;
    }
    .og-mesa-koc-badge {
      display: inline-flex;
      align-items: center;
      padding: 6px 12px;
      border-radius: 999px;
      border: 1px solid color-mix(in srgb, var(--nx-orange-500) 55%, transparent);
      color: var(--nx-orange-500);
      font-family: var(--nx-font-mono);
      font-size: 11px;
      font-weight: 700;
      letter-spacing: 0.08em;
      text-transform: uppercase;
      white-space: nowrap;
    }
    .og-mesa-koc-badge.done {
      border-color: color-mix(in srgb, var(--nx-win) 55%, transparent);
      color: var(--nx-win);
    }
    .og-mesa-koc-live {
      display: inline-flex;
      align-items: center;
      gap: 8px;
      padding: 6px 12px;
      border-radius: 999px;
      border: 1px solid color-mix(in srgb, var(--nx-live) 55%, transparent);
      color: var(--nx-live);
      font-size: 11px;
      font-weight: 800;
      letter-spacing: 0.08em;
      text-transform: uppercase;
      white-space: nowrap;
    }
    .og-mesa-koc-live-dot {
      width: 7px;
      height: 7px;
      border-radius: 50%;
      background: var(--nx-live);
      box-shadow: 0 0 8px color-mix(in srgb, var(--nx-live) 70%, transparent);
      animation: og-mesa-koc-dot 1.4s ease-in-out infinite;
    }
    @keyframes og-mesa-koc-dot {
      0%,
      100% {
        opacity: 1;
      }
      50% {
        opacity: 0.35;
      }
    }
    .og-mesa-koc-clock {
      font-family: var(--nx-font-mono);
      font-size: 28px;
      font-weight: 800;
      line-height: 1;
      letter-spacing: -0.02em;
      font-variant-numeric: tabular-nums;
    }
    @media (prefers-reduced-motion: reduce) {
      .og-mesa-koc-live-dot {
        animation: none;
      }
    }
    @media (max-width: 640px) {
      .og-mesa-board {
        gap: 8px;
      }
      .og-mesa-score {
        font-size: 42px;
      }
      .og-mesa-center {
        min-width: 52px;
      }
    }

    /* iPad na quadra: "ponto" é o toque mais repetido do evento inteiro e o mais
       caro de errar. Cresce por ponteiro grosso, e não por largura, porque o
       tablet deitado tem 1180px — pela régua da janela seria desktop. */
    @media (pointer: coarse) {
      .og-mesa-point {
        min-height: 132px;
        justify-content: center;
        padding: 20px 12px;
      }
      .og-mesa-minus {
        min-width: 72px;
        min-height: 44px;
      }
    }

    /* Celular e tablet (inclui iPad deitado, que passa de 1024px): a faixa de
       voltar ponto gruda no polegar enquanto o mesário marca — sem isto o
       botão some abaixo da dobra do placar. */
    @media (max-width: 1023.98px), (pointer: coarse) {
      .og-mesa-undo-bar {
        position: sticky;
        bottom: 0;
        z-index: 20;
        margin: 12px -20px -20px;
        padding: 12px 20px calc(12px + env(safe-area-inset-bottom, 0px));
        border-top: 1px solid var(--nx-line);
        background: color-mix(in srgb, var(--nx-surface-0) 94%, transparent);
        backdrop-filter: blur(10px);
        -webkit-backdrop-filter: blur(10px);
      }
      .og-mesa-undo {
        min-height: 48px;
        font-weight: 700;
      }
    }

    .og-mesa-name-full,
    .og-mesa-links {
      display: none;
    }

    /* ── Telefone (mesa de duelo; a KOTC tem o modo quadra dela) ──
       O placar ganha largura (card com 14px de respiro em vez de 20), o botão de ponto
       mostra o nome inteiro, a partida agendada põe "Iniciar" antes do placar, e as ações
       viram grade com o destrutivo separado no fim. Os atalhos do cabeçalho descem pro pé. */
    @media (max-width: 640px) {
      .og-mesa-hdr-act {
        display: none;
      }
      .og-mesa-scorecard {
        padding: 14px;
      }
      .og-mesa-undo-bar {
        margin: 12px -14px -14px;
        padding: 12px 14px calc(12px + env(safe-area-inset-bottom, 0px));
        border-radius: 0 0 var(--nx-r-4) var(--nx-r-4);
      }
      .og-mesa-meta {
        font-size: 12.5px;
      }
      .og-mesa-strip {
        margin-top: 12px;
      }
      .og-mesa-set {
        flex: 1;
        flex-direction: row;
        justify-content: space-between;
        gap: 8px;
        padding: 6px 10px;
      }
      .og-mesa-board {
        gap: 8px;
        margin-top: 12px;
      }
      .og-mesa-center {
        min-width: 40px;
        padding-bottom: 52px;
      }
      .og-mesa-board.pairs .og-mesa-center {
        padding-bottom: 0;
      }
      .og-mesa-sets {
        font-size: 20px;
      }
      .og-mesa-sets em {
        font-size: 13px;
        margin: 0 2px;
      }
      /* flex:1 — o lado com o selo de saque não pode ficar mais alto que o outro, senão
         os "−1" desalinham. */
      .og-mesa-point {
        flex: 1;
        min-height: 168px;
        padding: 14px 8px;
        justify-content: space-between;
        gap: 8px;
      }
      .og-mesa-team {
        flex-direction: column;
        gap: 6px;
      }
      .og-mesa-team og-avatar,
      .og-mesa-name {
        display: none;
      }
      .og-mesa-name-full {
        display: block;
        font-family: var(--nx-font-display);
        font-weight: 700;
        font-size: 13.5px;
        line-height: 1.25;
        color: var(--nx-text);
        text-align: center;
        overflow-wrap: anywhere;
      }
      .og-mesa-score {
        font-size: 56px;
      }
      .og-mesa-minus {
        align-self: stretch;
        min-height: 44px;
        border: 1px solid var(--nx-line-strong);
        background: var(--nx-surface-1);
        color: var(--nx-text);
        font-size: 15px;
      }
      .og-mesa-ask {
        display: grid;
        grid-template-columns: repeat(2, minmax(0, 1fr));
        gap: 8px;
      }
      .og-mesa-ask-lbl {
        grid-column: 1 / -1;
      }
      .og-mesa-askbtn {
        min-height: 48px;
        padding: 0 8px;
      }
      .og-mesa-start-card {
        order: -1;
        border-color: rgba(255, 106, 26, 0.3);
        background: var(--nx-orange-tint);
      }
      .og-mesa-start {
        width: 100%;
        min-height: 52px;
        justify-content: center;
        font-size: 16px;
      }
      .og-mesa-actions {
        display: grid;
        grid-template-columns: repeat(2, minmax(0, 1fr));
        gap: 8px;
      }
      .og-mesa-actions > .og-mini-btn {
        min-height: 48px;
        justify-content: center;
        font-size: 14px;
      }
      .og-mesa-medical {
        grid-column: 1 / -1;
      }
      .og-mesa-format {
        grid-column: 1 / -1;
        display: grid;
        grid-template-columns: repeat(2, minmax(0, 1fr));
        gap: 4px;
        margin-left: 0;
        padding: 3px;
        border-radius: 12px;
        border: 1px solid var(--nx-line);
        background: var(--nx-bg);
      }
      .og-mesa-format .og-chip {
        height: 42px;
        border: none;
        border-radius: 9px;
        font-size: 14px;
      }
      /* O destrutivo desce pro fim da grade, sozinho na linha. */
      .og-mesa-actions > .og-mesa-revert {
        order: 10;
        grid-column: 1 / -1;
        margin-top: 6px;
        background: color-mix(in srgb, var(--nx-live) 6%, transparent);
      }
      .og-mesa-links {
        display: grid;
        grid-auto-flow: column;
        grid-auto-columns: minmax(0, 1fr);
        gap: 8px;
      }
      .og-mesa-link {
        min-height: 48px;
        display: grid;
        place-items: center;
        border-radius: 12px;
        border: 1px solid var(--nx-line-strong);
        color: var(--nx-text);
        text-decoration: none;
        font-family: var(--nx-font-display);
        font-weight: 600;
        font-size: 14px;
      }
    }
  `,
})
export class MesaAoVivoComponent {
  protected readonly ctx = inject(ChaveamentoContextService);
  private readonly auth = inject(AuthService);
  private readonly destroyRef = inject(DestroyRef);
  private readonly scoring = organizerLiveScoringContext();
  protected readonly initialsOf = initialsOf;
  protected readonly truncate = truncateName;

  readonly id = input<string>('');
  readonly catId = input<string>('');
  readonly matchId = input<string>('');

  /** Rodada King of the Court — a mesa de duelo delega para `og-mesa-koc`, o que
   *  mantém válido todo link existente para `ao-vivo/:matchId`. */
  protected readonly isKingOfCourt = computed(() =>
    isKingOfCourtMatchType(this.match()?.matchType ?? ''),
  );

  /** Badge do protótipo: "QUADRA 3 · PRONTA" / "AO VIVO" / "ENCERRADA". */
  protected readonly kocCourtBadge = computed(() => {
    const m = this.match();
    if (!m || !this.isKingOfCourt()) return null;
    const court = formatCourtLabel(m.courtName) || 'Quadra';
    const status =
      m.status === 'in_progress' ? 'Ao vivo' : m.status === 'completed' ? 'Encerrada' : 'Pronta';
    return `${court} · ${status}`;
  });

  /** Relógio do header KOTC — lê o match do contexto (mesmo doc que a mesa). */
  protected readonly kocHeaderClock = computed(() => {
    if (!this.isKingOfCourt() || this.status() !== 'in_progress') return null;
    const clock = this.cachedRow()?.koc?.clock;
    if (!clock) return null;
    this.now(); // tick a cada 1s
    return kocIsExpired(clock, this.now()) ? 'TEMPO!' : kocRemainingLabel(clock, this.now());
  });

  /** Browser Source do OBS. Em KOTC com quadra, segue a quadra (a rodada muda sozinha);
   *  no duelo (e sem quadra) aponta pra partida. */
  protected readonly overlayHref = computed(() => {
    const mid = this.matchId().trim();
    if (!mid) return '';
    if (this.isKingOfCourt()) {
      const tid = this.id().trim();
      const courtId = (this.cachedRow()?.courtId ?? '').trim();
      if (tid && courtId) {
        return `/overlay/${encodeURIComponent(tid)}/quadra/${encodeURIComponent(courtId)}`;
      }
    }
    return `/overlay/${encodeURIComponent(mid)}`;
  });

  protected readonly isKocFinal = computed(
    () => normalizeMatchType(this.match()?.matchType ?? '') === 'koc final',
  );

  /** Liga o visual Grande final em todos os overlays abertos deste torneio. */
  /** Liga o visual Grande final no controle da transmissão — chega no OBS, que tem navegador
   *  próprio (o localStorage + BroadcastChannel de antes só alcançava abas deste navegador). */
  protected ligarModoFinal(): void {
    const tid = this.id().trim();
    const uid = this.auth.user()?.uid;
    if (!tid || !uid) return;
    void saveBroadcastControl(tid, { finalMode: 'on' }, uid);
  }

  // ── Rei/Rainha da Praia: cada lado é uma dupla montada só para este jogo ─────────────────
  private readonly teamFaces = inject(TeamFacesService);
  protected readonly isKob = computed(() => isKingOfBeachMatchType(this.match()?.matchType ?? ''));
  /** Fase ainda não gerada: a partida existe na agenda, mas não tem quem jogue. */
  protected readonly isKobSlot = computed(() => this.isKob() && !this.teamsReady());
  /** Chave de lado já pedida de novo ao contexto, pra não recarregar em laço. */
  private rosterReloadKey = '';

  private readonly kobCategory = computed(() => {
    const row = this.cachedRow();
    return row?.kob ? (this.ctx.tournament()?.categories.find((c) => c.id === row.categoryId) ?? null) : null;
  });

  /** Os dois atletas de cada lado, com nome e foto, na posição que o saque usa (1 e 2). */
  protected readonly kobPlayers = computed<Record<MatchSide, KobSidePlayer[]>>(() => {
    const row = this.cachedRow();
    if (!row?.kob) return { A: [], B: [] };
    const profiles = kobProfilesFromFaces(this.teamFaces.facesByTeam());
    return { A: kobSidePlayers(row, 'A', profiles), B: kobSidePlayers(row, 'B', profiles) };
  });

  protected readonly slotTitle = computed(() => `${this.teamALabel()} × ${this.teamBLabel()}`);

  /** Resultado no lugar do "a chave avança": quanto cada atleta soma. Vazio nos outros formatos. */
  private kobWinTextFor(winnerId: string | null | undefined): string {
    const m = this.match();
    const row = this.cachedRow();
    if (!this.isKob() || !m || !winnerId) return '';
    const side: MatchSide = winnerId === m.teamAId ? 'A' : 'B';
    if (!row) return `Vitória de ${this.sideLabel(side)}.`;
    const category = this.kobCategory();
    return kobWinText(row, side, category?.gender, kobPointsPerWin(category));
  }

  protected readonly kobResultText = computed(() => this.kobWinTextFor(this.match()?.winnerId));

  /** "Saque de Letícia. Troca de quadra em 3 pontos." */
  protected kobCourtNote(interval: number, total: number): string {
    const left = interval - (total % interval);
    const change = `Troca de quadra em ${left} ${left === 1 ? 'ponto' : 'pontos'}.`;
    const side = this.servingSide();
    const slot = this.servingPlayerSlot();
    if (side == null || slot < 1) return change;
    return `Saque de ${this.playerName(side, slot).split(/\s+/)[0]}. ${change}`;
  }

  private readonly kobNames = computed(() => kobShortAthleteNames(this.ctx.matches()));

  /** Nome curto do lado: no Rei/Rainha encurta cada atleta, sem cortar o segundo fora. */
  protected short(side: MatchSide, max: number): string {
    const row = this.cachedRow();
    if (row?.kob) return kobShortSideLabel(row, side, this.kobCategory()?.gender, this.kobNames());
    const label = this.sideLabel(side);
    return this.isKob() ? compactTeamLabel(label) : truncateName(label, max);
  }

  protected sideAria(side: MatchSide): string {
    return this.isKob() ? kobAriaNames(this.sideLabel(side)) : this.sideLabel(side);
  }

  /** O elenco vem da linha do contexto. Se a fase foi gerada com a mesa aberta, a linha ainda é a
   *  da vaga (ou a do elenco anterior): recarrega uma vez, pra nunca mostrar o nome errado. */
  private syncKobRoster(m: LiveMatch): void {
    const row = this.cachedRow();
    if (!row) return;
    this.teamFaces.ensure(kobBusyTeamIds(row));
    const key = `${m.id}:${m.teamAId}:${m.teamBId}`;
    if ((row.teamAId === m.teamAId && row.teamBId === m.teamBId) || this.rosterReloadKey === key) return;
    this.rosterReloadKey = key;
    void this.ctx.reloadMatches();
  }

  private readonly live = signal<LiveMatch | null>(null);
  protected readonly liveLoaded = signal(false);
  private readonly events = signal<LivePointEvent[]>([]);
  private readonly now = signal(Date.now());

  protected readonly saving = signal(false);
  protected readonly busyKey = signal<string | null>(null);
  protected readonly feedback = signal<{ ok: boolean; message: string } | null>(null);
  protected readonly confirmingRevert = signal(false);
  protected readonly revertError = signal<string | null>(null);

  /** Nomes dos DOIS atletas de cada dupla, na ordem de `player1Id`/`player2Id` — é essa ordem
   *  que o doc da partida usa pra dizer quem está sacando (ver `serving-player.ts`). O cache de
   *  rótulos do contexto só traz o nome da dupla inteira, então a mesa hidrata os atletas. */
  /** Nomes do elenco por equipe, na ordem de posição (1 = titular / player1). O tamanho da
   *  lista é o elenco: 1 individual, 2 dupla, 3–5 equipe (multiesporte fase 4b2). */
  private readonly playersByTeam = signal<ReadonlyMap<string, readonly string[]>>(new Map());
  /** Elenco por equipe pelo `memberUids` GRAVADO (`rosterSizeFromMemberUids`): a dupla
   *  procurando parceiro (mesmo uid duas vezes) segue dupla, não vira individual. */
  private readonly rosterByTeam = signal<ReadonlyMap<string, number>>(new Map());
  /** Atletas por lado — o que faz saque e tempo médico seguirem o elenco, não a regra da dupla. */
  protected readonly rosterSizes = computed<RosterSizes>(() => {
    const m = this.match();
    const sizeOf = (teamId: string | undefined) => (teamId ? this.rosterByTeam().get(teamId) : undefined) ?? 2;
    return { A: sizeOf(m?.teamAId), B: sizeOf(m?.teamBId) };
  });
  private readonly hydratedTeams = new Set<string>();

  protected readonly medicalPickerOpen = signal(false);

  /** Tempo técnico: a cota é só da sessão (igual ao app); o minuto em andamento vai pro doc. */
  protected readonly technicalSlots = Array.from({ length: TECHNICAL_TIMEOUTS_PER_SET }, (_, i) => i);
  protected readonly technicalSides = ['A', 'B'] as const;
  protected readonly technicalPerSet = TECHNICAL_TIMEOUTS_PER_SET;
  protected readonly technicalCounts = signal<TechnicalTimeoutCounts>(EMPTY_TECHNICAL_TIMEOUT_COUNTS);
  protected readonly technicalPickerOpen = signal(false);
  /** `side: null` = o automático do 21º ponto (não gasta cota). */
  private readonly technicalRun = signal<{ side: 'A' | 'B' | null; number: number; startedAt: Date } | null>(null);
  /** Sets em que o automático já abriu nesta sessão (`matchId:setIndex`): desfazer o 21º ponto e
   *  marcar de novo não reabre o minuto. */
  private readonly autoTechnicalFired = new Set<string>();

  constructor() {
    // Set novo (ou outra partida) começa com a cota zerada e sem contagem na tela.
    effect(() => {
      this.matchId();
      this.currentSetIdx();
      this.technicalCounts.set(EMPTY_TECHNICAL_TIMEOUT_COUNTS);
      this.technicalRun.set(null);
      this.technicalPickerOpen.set(false);
    });

    // A mesa é dirigida pelo doc em tempo real: troca de matchId refaz as assinaturas.
    effect((onCleanup) => {
      const id = this.matchId();
      this.live.set(null);
      this.liveLoaded.set(false);
      this.events.set([]);
      this.feedback.set(null);
      if (!id) {
        this.liveLoaded.set(true);
        return;
      }
      const unsubMatch = watchLiveMatch(
        this.scoring,
        id,
        (m) => {
          this.live.set(m);
          this.liveLoaded.set(true);
        },
        () => this.liveLoaded.set(true),
      );
      const unsubEvents = watchPointEvents(this.scoring, id, (events) => this.events.set(events));
      onCleanup(() => {
        unsubMatch();
        unsubEvents();
      });
    });

    // Os nomes dos atletas chegam depois do doc: a mesa abre com "Atleta 1/2" e troca sozinha.
    effect(() => {
      const m = this.live();
      if (!m) return;
      if (isKingOfBeachMatchType(m.matchType)) {
        this.syncKobRoster(m);
        return;
      }
      void this.hydratePlayers([m.teamAId, m.teamBId]);
    });

    const timer = setInterval(() => this.now.set(Date.now()), 1000);
    this.destroyRef.onDestroy(() => clearInterval(timer));
  }

  protected readonly match = computed(() => this.live());
  protected readonly status = computed<MatchDisplayStatus>(() => this.match()?.status ?? 'scheduled');
  protected readonly statusTone = computed(() => STATUS_TONE[this.status()]);
  protected readonly statusLabel = computed(() => STATUS_LABEL[this.status()]);
  protected readonly bestOf = computed(() => this.match()?.bestOf ?? 3);

  protected readonly teamsReady = computed(() => {
    const m = this.match();
    return m != null && m.teamAId.length > 0 && m.teamBId.length > 0;
  });

  /** Nome resolvido da dupla: cache do contexto (join com `teams`) → descrição do slot → id. */
  private readonly cachedRow = computed(() => this.ctx.matches().find((m) => m.id === this.matchId()) ?? null);
  protected readonly teamALabel = computed(() => this.kobLabel('A') ?? this.cachedRow()?.team1Label ?? this.match()?.teamADescription ?? 'Dupla A');
  protected readonly teamBLabel = computed(() => this.kobLabel('B') ?? this.cachedRow()?.team2Label ?? this.match()?.teamBDescription ?? 'Dupla B');

  private kobLabel(side: MatchSide): string | null {
    const row = this.cachedRow();
    return row?.kob ? kobSideLabel(row, side, this.kobCategory()?.gender) : null;
  }

  protected readonly winnerLabel = computed(() => {
    const m = this.match();
    if (!m?.winnerId) return '—';
    return m.winnerId === m.teamAId ? this.teamALabel() : this.teamBLabel();
  });

  private readonly currentSetIdx = computed(() => {
    const m = this.match();
    if (!m) return 0;
    return Math.min(Math.max(m.currentSetIndex, 0), m.bestOf - 1);
  });

  protected readonly currentSet = computed(() => {
    const m = this.match();
    return m?.sets[this.currentSetIdx()] ?? { a: 0, b: 0 };
  });

  protected readonly wins = computed(() => {
    const m = this.match();
    // Perfil efetivo: sem carimbo é a regra histórica, o mesmo de `setsWonOf`.
    return m ? setsWonBy(m.sets, effectiveScoringProfile(m.scoringProfile, m.bestOf)) : { a: 0, b: 0 };
  });

  /** Partida de games: placar do game (0/15/30/40/AD ou tie-break), games, regras e dica. */
  protected readonly gamesView = computed(() => {
    const m = this.match();
    return m ? mesaGamesView(m) : null;
  });

  protected readonly setStrip = computed<SetChipView[]>(() => {
    const m = this.match();
    if (!m) return [];
    const idx = this.currentSetIdx();
    return Array.from({ length: m.bestOf }, (_, i) => {
      const s = m.sets[i];
      const state: SetChipView['state'] = i === idx && m.status === 'in_progress' ? 'current' : s && (s.a > 0 || s.b > 0) ? 'closed' : 'upcoming';
      return { label: `Set ${i + 1}`, score: s ? `${s.a}·${s.b}` : null, state };
    });
  });

  protected readonly rulesLabel = computed(() => this.gamesView()?.rulesLabel ?? setRulesLabel(this.currentSetIdx(), this.bestOf()));

  protected readonly hint = computed(() => {
    if (this.status() !== 'in_progress') return null;
    const games = this.gamesView();
    if (games) return games.hint;
    const s = this.currentSet();
    return setPointHint(s.a, s.b, this.currentSetIdx(), this.bestOf());
  });

  /** Troca de quadra por pontos (vôlei de praia: a cada 7; decisivo, a cada 5). `due` = acabou de
   *  chegar no múltiplo — calculado do placar, então desfazer o ponto apaga o aviso. */
  protected readonly courtSwitch = computed(() => {
    const m = this.match();
    if (!m || m.status !== 'in_progress') return null;
    const profile = effectiveScoringProfile(m.scoringProfile, m.bestOf);
    const idx = this.currentSetIdx();
    const interval = courtSwitchInterval(profile, idx);
    if (interval === null) return null;
    const s = this.currentSet();
    return { interval, total: s.a + s.b, due: isCourtSwitchDue(profile, idx, s) };
  });

  protected readonly elapsed = computed(() => {
    const m = this.match();
    if (!m?.matchStartedAt) return '00:00';
    return formatElapsedMmSs(elapsedSecondsFromStart(m.matchStartedAt, new Date(this.now())));
  });

  protected readonly servingSide = computed<'A' | 'B' | null>(() => {
    const m = this.match();
    if (!m || !m.servingTeamId) return null;
    if (m.servingTeamId === m.teamAId) return 'A';
    if (m.servingTeamId === m.teamBId) return 'B';
    return null;
  });

  protected readonly SIDES = ['A', 'B'] as const;

  /** Dupla à esquerda agora: o lado gravado pelo árbitro (`courtSides`) com as trocas da regra
   *  contando dali; sem lado gravado, a regra a partir de A. Mesma conta do telão de LED. */
  private readonly leftSide = computed<MatchSide>(() => {
    const m = this.match();
    if (!m) return 'A';
    const idx = this.currentSetIdx();
    const s = this.currentSet();
    const interval = courtSwitchInterval(effectiveScoringProfile(m.scoringProfile, m.bestOf), idx);
    return courtLeftSide(idx, s.a + s.b, interval, m.courtSides ?? null);
  });

  protected readonly boardSides = computed<readonly [MatchSide, MatchSide]>(() =>
    this.leftSide() === 'A' ? ['A', 'B'] : ['B', 'A'],
  );

  protected winsOf(side: MatchSide): number {
    return side === 'A' ? this.wins().a : this.wins().b;
  }

  /** Número grande do lado: o ponto do game (games) ou os pontos do set. */
  protected mainScoreOf(side: MatchSide): string | number {
    const g = this.gamesView();
    if (g) return side === 'A' ? g.mainA : g.mainB;
    return side === 'A' ? this.currentSet().a : this.currentSet().b;
  }

  /** "Trocar lado": inverte as duplas na mesa e no telão. Grava o lado novo com o placar do
   *  instante, pra as trocas seguintes da regra continuarem contando a partir daqui. */
  protected async swapSides(): Promise<void> {
    const m = this.match();
    if (!m || this.saving() || m.status === 'completed') return;
    const s = this.currentSet();
    this.saving.set(true);
    try {
      await updateMatchFields(this.scoring, m.id, {
        courtSides: { setIndex: this.currentSetIdx(), leftSide: this.boardSides()[1], total: s.a + s.b },
      });
    } catch (e) {
      this.feedback.set({ ok: false, message: (e as Error).message || 'Falha ao trocar o lado.' });
    } finally {
      this.saving.set(false);
    }
  }

  protected sideLabel(side: 'A' | 'B'): string {
    return side === 'A' ? this.teamALabel() : this.teamBLabel();
  }

  private async hydratePlayers(teamIds: readonly string[]): Promise<void> {
    const ids = teamIds.filter((id) => id.length > 0 && !this.hydratedTeams.has(id));
    if (ids.length === 0) return;
    for (const id of ids) this.hydratedTeams.add(id);
    const projectId = environment.firebase.projectId;
    if (!projectId) return;
    try {
      const db = organizerFirestore();
      const teams = await fetchTeamsByIds(db, projectId, ids);
      const names = await fetchProfileNames(db, [...teams.values()].flatMap((t) => teamMemberIds(t)));
      this.playersByTeam.update((current) => {
        const next = new Map(current);
        for (const [teamId, team] of teams) next.set(teamId, teamMemberIds(team).map((uid) => names.get(uid) ?? ''));
        return next;
      });
      this.rosterByTeam.update((current) => {
        const next = new Map(current);
        for (const [teamId, team] of teams) next.set(teamId, rosterSizeFromMemberUids(team.memberUids));
        return next;
      });
    } catch {
      // Sem nome a mesa ainda funciona (mostra "Atleta 1/2") — libera pra tentar de novo.
      for (const id of ids) this.hydratedTeams.delete(id);
    }
  }

  /** Nome do atleta pela POSIÇÃO na dupla (1 ou 2). Cai em "Atleta N" enquanto o join não
   *  chegou ou o perfil não tem nome — o que importa na mesa é a posição, que é o que o doc
   *  guarda. */
  protected playerName(side: MatchSide, slot: number): string {
    if (this.isKob()) return this.kobPlayers()[side][slot - 1]?.name ?? `Atleta ${slot}`;
    const m = this.match();
    const teamId = side === 'A' ? m?.teamAId : m?.teamBId;
    const pair = teamId ? this.playersByTeam().get(teamId) : undefined;
    const name = pair?.[slot - 1]?.trim() ?? '';
    return name || `Atleta ${slot}`;
  }

  protected readonly servingPlayerSlot = computed(() => this.match()?.servingPlayerSlot ?? 0);
  /** Individual no saque: não há outro atleta para trocar. */
  protected readonly servingRosterIsIndividual = computed(() => {
    const side = this.servingSide();
    return side != null && this.rosterSizes()[side] === 1;
  });

  /** "SAQUE" ou "SAQUE · BRUNO" — primeiro nome só, pra caber no selo do painel. */
  protected readonly serveBadge = computed(() => {
    const side = this.servingSide();
    const slot = this.servingPlayerSlot();
    if (side == null || slot < 1) return 'SAQUE';
    const first = this.playerName(side, slot).split(/\s+/)[0] ?? '';
    return first ? `SAQUE · ${first.toUpperCase()}` : 'SAQUE';
  });

  /** A faixa "Quem saca por…?" — mesma regra (`needsServingPlayer`) das outras duas mesas. */
  protected readonly askingServingPlayer = computed<{ side: MatchSide; players: { slot: MedicalTimeoutSlot; playerName: string }[] } | null>(() => {
    const m = this.match();
    const side = this.servingSide();
    if (!m || side == null) return null;
    const roster = this.rosterSizes()[side];
    if (!needsServingPlayer({ servingTeamId: m.servingTeamId, servingPlayerSlot: m.servingPlayerSlot, status: m.status, teamAId: m.teamAId, teamBId: m.teamBId, servingRosterSize: roster })) return null;
    return {
      side,
      players: rosterSlots(roster).map((slot) => ({ slot, playerName: this.playerName(side, slot) })),
    };
  });

  /** Os quatro atletas da partida, com a cota de atendimento de cada um. */
  protected readonly medicalOptions = computed<MedicalOptionView[]>(() => {
    const m = this.match();
    if (!m) return [];
    return (['A', 'B'] as const).flatMap((side) =>
      rosterSlots(this.rosterSizes()[side]).map((slot) => ({
        side,
        slot,
        playerName: this.playerName(side, slot),
        teamLabel: this.sideLabel(side),
        used: hasUsedMedicalTimeout(m.medicalTimeoutPlayers, side, slot),
      })),
    );
  });

  protected readonly canOpenMedical = computed(() => this.match()?.medicalTimeout == null && this.medicalOptions().some((o) => !o.used));

  /** O atendimento em andamento — a contagem é DERIVADA de `startedAt`, o `now` de 1 s só
   *  repinta. */
  protected readonly medical = computed<{ playerName: string; teamLabel: string; clock: string; ended: boolean } | null>(() => {
    const m = this.match();
    const active = m?.medicalTimeout;
    if (!m || !active) return null;
    const remaining = medicalTimeoutRemainingSeconds(active, new Date(this.now()));
    return {
      playerName: active.playerName || this.playerName(active.side, active.playerSlot),
      teamLabel: this.sideLabel(active.side),
      clock: formatMedicalTimeoutMmSs(remaining),
      ended: remaining <= 0,
    };
  });

  /** A pergunta de abertura do saque — mesma regra (`needsStartingServe`) da mesa do portal do
   *  atleta e da mesa I1 do app, pra que as três perguntem na mesma janela. */
  protected readonly askingServe = computed(() => {
    const m = this.match();
    if (!m) return false;
    return needsStartingServe({ servingTeamId: m.servingTeamId, status: m.status, teamAId: m.teamAId, teamBId: m.teamBId });
  });

  /** Atendimento em andamento PARA a partida: nada de ponto ou desfazer enquanto ele roda —
   *  nas três mesas, porque a guarda sai do doc, não da tela. */
  protected readonly canScore = computed(() => !this.saving() && this.status() === 'in_progress' && this.teamsReady() && this.match()?.medicalTimeout == null);

  /** Último ponto ainda "vivo" (replay de `pointEvents` casando undo com ponto) — alvo do
   *  desfazer. O app usa o último evento `point` cru; o replay evita desfazer duas vezes o
   *  mesmo lado quando o mesário aperta desfazer em sequência. */
  protected readonly lastPoint = computed(() => lastUndoablePoint(this.events()));

  protected canUndoSide(side: 'A' | 'B'): boolean {
    return this.canScore() && this.lastPoint()?.side === side;
  }

  protected readonly metaLine = computed(() => {
    const m = this.match();
    if (!m) return '';
    const parts = [m.courtName ? (/quadra/i.test(m.courtName) ? m.courtName : `Quadra ${m.courtName}`) : null, m.scheduleTime ? TIME.format(m.scheduleTime) : null];
    return parts.filter((p): p is string => p != null).join(' · ');
  });

  protected readonly headerSubtitle = computed(() => {
    const m = this.match();
    if (m && this.isKingOfCourt()) {
      // A rodada (bateria, chave, plano) vive na linha do repositório, não no
      // doc ao vivo — a mesma de onde sai o relógio do cabeçalho. Sem ela o
      // cabeçalho dizia "Rodada 9" (número GLOBAL) enquanto o telão da quadra
      // dizia "Chave 4 · Bateria 3": duas telas lado a lado sem como casar.
      const phase = kocMatchPhaseLabel(m, this.cachedRow()?.koc);
      return m.status === 'completed' ? `${phase} · Final` : phase;
    }
    const t = this.ctx.tournament();
    const row = this.cachedRow();
    return [t?.name, row?.round ?? null].filter((p): p is string => Boolean(p)).join(' · ');
  });

  protected readonly feed = computed<FeedRowView[]>(() => {
    const nameOf = (side: 'A' | 'B' | null): string => (side ? this.short(side, 20) : '—');
    return [...this.events()]
      .reverse()
      .slice(0, 12)
      .map((e) => ({
        key: e.id,
        time: e.ts ? TIME.format(e.ts) : '—',
        label: e.type === 'undo-point' ? `Ponto desfeito (${nameOf(e.side)})` : `Ponto ${nameOf(e.side)}`,
        score: `${e.scoreA}-${e.scoreB}`,
        undo: e.type === 'undo-point',
      }));
  });

  /** START explícito: `updateLiveMatchScore` zerado — servidor seta In Progress +
   *  matchStartedAt + liveMatchesNow. A partir daqui a mesa libera o ponto a ponto. */
  protected async start(): Promise<void> {
    const m = this.match();
    if (!m || this.saving() || m.status !== 'scheduled' || !this.teamsReady()) return;
    this.saving.set(true);
    this.busyKey.set('start');
    this.feedback.set(null);
    try {
      await updateLiveMatchScore({ matchId: m.id, setsA: 0, setsB: 0, currentGamesA: 0, currentGamesB: 0 });
      this.feedback.set({ ok: true, message: 'Partida iniciada — já aparece ao vivo para os atletas.' });
      await this.ctx.reloadMatches();
    } catch (e) {
      this.feedback.set({ ok: false, message: (e as Error).message || 'Falha ao iniciar a partida.' });
    } finally {
      this.saving.set(false);
      this.busyKey.set(null);
    }
  }

  /** Placar já lançado: define se o diálogo avisa que algo será descartado. */
  private readonly hasScore = computed(() => this.match()?.sets.some((s) => s.a > 0 || s.b > 0) ?? false);

  protected readonly revertMessage = computed(() => {
    const base = 'A partida volta para "Agendada" e sai do ao vivo no portal e no app dos atletas. Horário, quadra e check-in continuam como estão.';
    if (!this.hasScore()) return `${base} Nenhum ponto foi marcado ainda.`;
    const w = this.wins();
    const s = this.currentSet();
    return `${base} O placar já lançado (${w.a}×${w.b} em sets, ${s.a}-${s.b} no set atual) e o histórico ponto a ponto serão descartados — não dá para recuperar.`;
  });

  protected askRevert(): void {
    if (this.saving() || this.status() !== 'in_progress') return;
    this.revertError.set(null);
    this.confirmingRevert.set(true);
  }

  protected dismissRevert(): void {
    if (this.saving()) return;
    this.confirmingRevert.set(false);
  }

  /** Inverso do START: o servidor devolve o doc para `Scheduled`, limpa o placar ao vivo e o
   *  histórico ponto a ponto, e recalcula `liveMatchesNow`. A mesa reage sozinha pelo snapshot —
   *  o card "Iniciar partida" volta a aparecer, pronto pra recomeçar do zero. */
  protected async revert(): Promise<void> {
    const m = this.match();
    if (!m || this.saving() || m.status !== 'in_progress') return;
    this.saving.set(true);
    this.busyKey.set('revert');
    this.revertError.set(null);
    this.feedback.set(null);
    try {
      await revertMatchToScheduled(m.id);
      this.confirmingRevert.set(false);
      this.feedback.set({ ok: true, message: 'Partida tirada do ao vivo — voltou para agendada, no mesmo horário e quadra.' });
      await this.ctx.reloadMatches();
    } catch (e) {
      this.revertError.set((e as Error).message || 'Falha ao tirar a partida do ao vivo.');
    } finally {
      this.saving.set(false);
      this.busyKey.set(null);
    }
  }

  /** Quadras reais do torneio (`courts` do doc) — as mesmas do Agendamento e do Placar. */
  protected readonly courts = computed(() => this.ctx.tournament()?.courts ?? []);
  /** Quadra da partida pelo doc ao vivo; partida antiga sem `courtId` cai na linha do cache. */
  protected readonly currentCourtId = computed(() => this.match()?.courtId ?? this.cachedRow()?.courtId ?? '');
  protected readonly courtTitle = computed(() => {
    const id = this.currentCourtId();
    const name = this.courts().find((c) => c.id === id)?.name ?? this.match()?.courtName;
    return formatCourtLabel(name) || 'Sem quadra definida';
  });
  /** Quadras com OUTRA partida ao vivo — só um aviso no chip; quem recusa conflito é o servidor. */
  protected readonly liveCourtIds = computed(
    () => new Set(this.ctx.matches().filter((m) => m.status === 'in_progress' && m.id !== this.matchId() && m.courtId).map((m) => m.courtId)),
  );

  protected readonly courtPending = signal<{ id: string; name: string } | null>(null);
  protected readonly courtError = signal<string | null>(null);

  protected readonly courtChangeMessage = computed(() => {
    const c = this.courtPending();
    if (!c) return '';
    const live = this.status() === 'in_progress' ? 'O placar continua de onde está. ' : '';
    const busy = this.liveCourtIds().has(c.id) ? ` Atenção: a ${c.name} tem outra partida ao vivo agora.` : '';
    return `A partida passa para a ${c.name}. ${live}O horário não muda; telão, overlay e app dos atletas passam a mostrar a quadra nova.${busy}`;
  });

  protected askCourtChange(courtId: string): void {
    if (this.saving() || courtId === this.currentCourtId()) return;
    const name = formatCourtLabel(this.courts().find((c) => c.id === courtId)?.name) || courtId;
    this.courtError.set(null);
    this.courtPending.set({ id: courtId, name });
  }

  protected dismissCourtChange(): void {
    if (this.saving()) return;
    this.courtPending.set(null);
  }

  /** Reusa `scheduleMatch` com a janela que a partida já tem (ou a do início real, na partida
   *  que a mesa iniciou sem horário). O servidor recusa sobreposição na quadra nova e devolve
   *  aviso de descanso curto; a tela se atualiza sozinha pelo snapshot do doc. */
  protected async changeCourt(): Promise<void> {
    const m = this.match();
    const target = this.courtPending();
    if (!m || !target || this.saving()) return;
    const durationMin = this.ctx.tournament()?.matchOps.defaultMatchDurationMin ?? 30;
    const payload = liveCourtChangePayload({ ...m, courtId: this.currentCourtId() }, target.id, durationMin);
    if (!payload) {
      this.courtPending.set(null);
      return;
    }
    this.saving.set(true);
    this.busyKey.set(`court:${target.id}`);
    this.courtError.set(null);
    this.feedback.set(null);
    try {
      const result = await scheduleMatch(payload);
      const warnings = result.warnings ?? [];
      this.courtPending.set(null);
      this.feedback.set({
        ok: true,
        message:
          warnings.length > 0
            ? `Partida na ${target.name} — aviso: ${warnings.map((w) => w.message).join(' ')}`
            : `Partida na ${target.name}.`,
      });
      await this.ctx.reloadMatches();
    } catch (e) {
      this.courtError.set((e as Error).message || 'Falha ao trocar a quadra.');
    } finally {
      this.saving.set(false);
      this.busyKey.set(null);
    }
  }

  /** Mesma escrita do `_point` do app: transação com sets/currentSetIndex/status/saque +
   *  evento `point`. O ponto final grava Completed+winnerId (avanço automático no servidor).
   *
   *  O placar sai do doc lido DENTRO da transação (`buildPointWrite`), não do snapshot da tela:
   *  o listener só recebe a versão nova depois da transação resolver, e dois toques dentro
   *  dessa janela gravavam o mesmo placar duas vezes. */
  protected async point(side: 'A' | 'B'): Promise<void> {
    const m = this.match();
    if (!m || !this.canScore()) return;

    this.saving.set(true);
    this.feedback.set(null);
    try {
      const written = await recordPointTransaction(this.scoring, { matchId: m.id, build: (fresh) => buildPointWrite(withRosterSizes(fresh, this.rosterSizes()), side) });
      this.maybeStartAutoTechnical(m, written);
      const winnerId = written?.result.winnerId ?? null;
      if (winnerId != null) {
        this.feedback.set({
          ok: true,
          message: this.isKob()
            ? `Partida encerrada. ${this.kobWinTextFor(winnerId)}`
            : `Partida encerrada — vitória de ${winnerId === m.teamAId ? this.teamALabel() : this.teamBLabel()}. A chave avança automaticamente.`,
        });
        await this.ctx.reloadMatches();
      }
    } catch (e) {
      this.feedback.set({ ok: false, message: (e as Error).message || 'Falha ao marcar o ponto.' });
    } finally {
      this.saving.set(false);
    }
  }

  protected undoSide(side: 'A' | 'B'): void {
    const last = this.lastPoint();
    if (!last) return;
    if (last.side !== side) {
      this.feedback.set({ ok: false, message: this.isKob() ? 'O último ponto não foi deste lado.' : 'O último ponto não foi desta dupla.' });
      return;
    }
    void this.undoLast();
  }

  /** Mesma escrita do `_undoLastPoint` do app: reverte o ponto no set do último evento e grava
   *  o evento `undo-point`; `winnerId`/`matchEndedAt` são apagados por segurança. */
  protected async undoLast(): Promise<void> {
    const m = this.match();
    const last = this.lastPoint();
    if (!m || !last || this.saving() || m.status === 'completed') return;

    const side = last.side ?? 'A';

    this.saving.set(true);
    this.busyKey.set('undo');
    this.feedback.set(null);
    try {
      const written = await recordPointTransaction(this.scoring, {
        matchId: m.id,
        build: (fresh) => buildUndoWrite(withRosterSizes(fresh, this.rosterSizes()), side, last.setIndex, last.prev, last),
      });
      if (!written) this.feedback.set({ ok: false, message: GAMES_UNDO_BLOCKED_MESSAGE });
    } catch (e) {
      this.feedback.set({ ok: false, message: (e as Error).message || 'Falha ao desfazer o ponto.' });
    } finally {
      this.saving.set(false);
      this.busyKey.set(null);
    }
  }

  /** Abre o saque na dupla escolhida. Não inicia a partida nem marca ponto: grava só o campo,
   *  como o "Trocar saque" — daí em diante o rally resolve sozinho. */
  protected async chooseServe(side: 'A' | 'B'): Promise<void> {
    const m = this.match();
    if (!m || this.saving() || !this.askingServe()) return;
    const teamId = side === 'A' ? m.teamAId : m.teamBId;
    if (!teamId) return;
    this.saving.set(true);
    try {
      await updateMatchFields(this.scoring, m.id, servingTeamFields(withRosterSizes(m, this.rosterSizes()), teamId));
    } catch (e) {
      this.feedback.set({ ok: false, message: (e as Error).message || 'Falha ao definir quem começa sacando.' });
    } finally {
      this.saving.set(false);
    }
  }

  /** Espelha `_swapServe` do app. */
  protected async swapServe(): Promise<void> {
    const m = this.match();
    if (!m || this.saving() || m.status === 'completed') return;
    const current = m.servingTeamId.trim();
    const next = current === '' || current === m.teamBId ? m.teamAId : m.teamBId;
    if (!next) return;
    this.saving.set(true);
    try {
      await updateMatchFields(this.scoring, m.id, servingTeamFields(withRosterSizes(m, this.rosterSizes()), next));
    } catch (e) {
      this.feedback.set({ ok: false, message: (e as Error).message || 'Falha ao trocar o saque.' });
    } finally {
      this.saving.set(false);
    }
  }

  /** Declara qual atleta da dupla no saque vai à linha. Daí em diante o rodízio resolve sozinho
   *  a cada virada de saque — espelha `_chooseServingPlayer` da mesa do app. */
  protected async chooseServingPlayer(slot: MedicalTimeoutSlot): Promise<void> {
    const m = this.match();
    const side = this.servingSide();
    if (!m || side == null || this.saving() || m.status === 'completed') return;
    this.saving.set(true);
    try {
      await updateMatchFields(this.scoring, m.id, servingPlayerFields(withRosterSizes(m, this.rosterSizes()), side, slot));
    } catch (e) {
      this.feedback.set({ ok: false, message: (e as Error).message || 'Falha ao definir o sacador.' });
    } finally {
      this.saving.set(false);
    }
  }

  /** Troca o sacador DENTRO da dupla no saque — o conserto de mão pro caso em que o rodízio
   *  saiu do lugar (um desfazer que caiu numa virada de saque, por exemplo). */
  protected async swapServingPlayer(): Promise<void> {
    // Mesma regra do elenco que o ponto usa: dupla alterna, equipe roda, individual não troca.
    const m = this.match();
    const side = this.servingSide();
    if (!m || side == null || this.servingPlayerSlot() === 0 || this.rosterSizes()[side] === 1) return;
    const next = swappedServingPlayerSlots({
      slots: m.servingPlayerSlots,
      servingTeamId: m.servingTeamId,
      teamAId: m.teamAId,
      teamBId: m.teamBId,
      rosterSizes: this.rosterSizes(),
    })[side];
    if (next === 0) return;
    await this.chooseServingPlayer(next as MedicalTimeoutSlot);
  }

  /** Contagem na tela — derivada do carimbo local; o `now` de 1 s só redesenha. */
  protected readonly technicalView = computed<{ auto: boolean; teamLabel: string; number: number; clock: string; ended: boolean } | null>(() => {
    const run = this.technicalRun();
    if (!run) return null;
    const remaining = technicalTimeoutRemainingSeconds({ startedAt: run.startedAt, durationSec: TECHNICAL_TIMEOUT_SECONDS }, new Date(this.now()));
    return {
      auto: run.side == null,
      teamLabel: run.side == null ? '21 pontos no set' : this.sideLabel(run.side),
      number: run.number,
      clock: formatMedicalTimeoutMmSs(remaining),
      ended: remaining <= 0,
    };
  });

  protected readonly canOpenTechnical = computed(
    () =>
      this.status() === 'in_progress' &&
      this.teamsReady() &&
      this.technicalRun() == null &&
      this.match()?.medicalTimeout == null &&
      (canCallTechnicalTimeout(this.technicalCounts(), 'A') || canCallTechnicalTimeout(this.technicalCounts(), 'B')),
  );

  protected canCallTechnical(side: 'A' | 'B'): boolean {
    return canCallTechnicalTimeout(this.technicalCounts(), side);
  }

  protected openTechnicalPicker(): void {
    if (!this.canOpenTechnical()) return;
    this.technicalPickerOpen.set(true);
  }

  protected cancelTechnicalPicker(): void {
    this.technicalPickerOpen.set(false);
  }

  /** Chamado é chamado: a cota sai na escolha, mesmo que a mesa encerre antes do minuto. A
   *  gravação no doc é best-effort e fora do `saving`: falha de rede não trava o ponto a ponto,
   *  e a contagem na tela segue valendo. */
  protected startTechnical(side: 'A' | 'B'): void {
    const m = this.match();
    if (!m || !this.canCallTechnical(side)) return;
    const counts = countTechnicalTimeout(this.technicalCounts(), side);
    this.technicalPickerOpen.set(false);
    this.technicalCounts.set(counts);
    this.technicalRun.set({ side, number: counts[side], startedAt: new Date() });
    void recordPointTransaction(this.scoring, { matchId: m.id, build: (fresh) => buildTechnicalTimeoutStartWrite(fresh, { side }) }).catch(() => undefined);
  }

  /** Tempo técnico automático (opção do torneio, vôlei de praia): o ponto que leva a soma do set
   *  a 21 abre o minuto sozinho, uma vez por set, sem gastar a cota das duplas. Mesma gravação
   *  best-effort do chamado manual. */
  private maybeStartAutoTechnical(m: LiveMatch, written: PointWrite | null): void {
    if (!written || written.result.winnerId != null || !this.ctx.tournament()?.autoTechnicalTimeout) return;
    if (this.technicalRun() != null || m.medicalTimeout != null) return;
    const idx = written.result.currentSetIndex;
    const set = written.result.sets[idx];
    const key = `${m.id}:${idx}`;
    if (!set || this.autoTechnicalFired.has(key)) return;
    if (!isAutoTechnicalTimeoutDue(effectiveScoringProfile(m.scoringProfile, m.bestOf), idx, set)) return;
    this.autoTechnicalFired.add(key);
    this.technicalPickerOpen.set(false);
    this.technicalRun.set({ side: null, number: 0, startedAt: new Date() });
    void recordPointTransaction(this.scoring, { matchId: m.id, build: (fresh) => buildTechnicalTimeoutStartWrite(fresh, { auto: true }) }).catch(() => undefined);
  }

  protected endTechnical(): void {
    const m = this.match();
    this.technicalRun.set(null);
    if (!m) return;
    void recordPointTransaction(this.scoring, { matchId: m.id, build: buildTechnicalTimeoutEndWrite }).catch(() => undefined);
  }

  protected openMedicalPicker(): void {
    if (!this.canOpenMedical()) return;
    this.medicalPickerOpen.set(true);
  }

  protected cancelMedicalPicker(): void {
    this.medicalPickerOpen.set(false);
  }

  /** Abre o atendimento no doc: a partida PARA em todas as superfícies e a cota daquele atleta
   *  some. Passa pela transação do ponto porque o chamado também vira evento na timeline — é o
   *  que sobra de auditoria depois que o atendimento termina e o campo sai do doc. */
  protected async startMedical(option: MedicalOptionView): Promise<void> {
    const m = this.match();
    if (!m || this.saving() || option.used) return;
    this.medicalPickerOpen.set(false);
    this.saving.set(true);
    this.feedback.set(null);
    try {
      const written = await recordPointTransaction(this.scoring, {
        matchId: m.id,
        build: (fresh) => buildMedicalTimeoutStartWrite(fresh, { side: option.side, playerSlot: option.slot, playerName: option.playerName }),
      });
      if (written == null) this.feedback.set({ ok: false, message: 'Não foi possível abrir o tempo médico — o atleta já usou o dele nesta partida.' });
    } catch (e) {
      this.feedback.set({ ok: false, message: (e as Error).message || 'Falha ao abrir o tempo médico.' });
    } finally {
      this.saving.set(false);
    }
  }

  /** Encerra o atendimento (com ou sem os 5 minutos cheios). A cota do atleta NÃO volta. */
  protected async endMedical(): Promise<void> {
    const m = this.match();
    if (!m || this.saving()) return;
    this.saving.set(true);
    try {
      await recordPointTransaction(this.scoring, { matchId: m.id, build: buildMedicalTimeoutEndWrite });
    } catch (e) {
      this.feedback.set({ ok: false, message: (e as Error).message || 'Falha ao encerrar o tempo médico.' });
    } finally {
      this.saving.set(false);
    }
  }

  /** Espelha `_changeFormat` do app (Set único ↔ MD3), com o mesmo guard de não descartar
   *  sets já pontuados. */
  protected async setFormat(newBestOf: number): Promise<void> {
    const m = this.match();
    if (!m || this.saving() || m.status === 'completed' || newBestOf === m.bestOf) return;
    // Troca de formato é regra de pontos (`applyBestOfChange`); em games só antes do 1º ponto.
    const game = m.currentGame ?? { a: 0, b: 0 };
    if (this.gamesView() && (m.sets.some((s) => s.a > 0 || s.b > 0) || game.a + game.b > 0)) {
      this.feedback.set({ ok: false, message: 'Em partida de games o formato só muda antes do primeiro ponto.' });
      return;
    }
    if (newBestOf < m.bestOf && !canReduceBestOf(m.sets, newBestOf)) {
      this.feedback.set({ ok: false, message: `Não dá para mudar para ${newBestOf === 1 ? 'set único' : 'MD3'}: há sets já pontuados.` });
      return;
    }

    const result = applyBestOfChange({ sets: m.sets, newBestOf, teamAId: m.teamAId, teamBId: m.teamBId });
    const wins = setsWonOf(result.sets, newBestOf);

    this.saving.set(true);
    this.feedback.set(null);
    try {
      await updateMatchFields(this.scoring, m.id, {
        bestOf: newBestOf,
        sets: result.sets.map(liveSetToMap),
        currentSetIndex: result.currentSetIndex,
        status: result.completed ? 'Completed' : 'In Progress',
        resultA: `${wins.a}`,
        resultB: `${wins.b}`,
        ...(result.completed ? { winnerId: result.winnerId, matchEndedAt: serverTimestamp() } : { winnerId: deleteField(), matchEndedAt: deleteField() }),
      });
      if (result.completed) await this.ctx.reloadMatches();
    } catch (e) {
      this.feedback.set({ ok: false, message: (e as Error).message || 'Falha ao trocar o formato.' });
    } finally {
      this.saving.set(false);
    }
  }

  protected async validate(): Promise<void> {
    const m = this.match();
    if (!m || this.saving()) return;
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
}
