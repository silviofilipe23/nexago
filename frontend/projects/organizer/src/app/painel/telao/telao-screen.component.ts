import { ChangeDetectionStrategy, Component, computed, DestroyRef, effect, inject, signal } from '@angular/core';
import { ActivatedRoute } from '@angular/router';
import { resolveCourtNames, type TournamentMatch } from '../data/matches-repository';
import { formatCourtLabel, spDayLabel, spTimeLabel } from '../data/schedule-format';
import { shareQrSvgDataUrl } from '../data/share-qr';
import { effectiveTelaoConfig } from '../data/tournaments-repository';
import { publicTournamentUrl } from '../../publico/public-link';
import { OgPulseDirective } from './og-pulse.directive';
import { fallbackTeamDisplay, TelaoDataService } from './telao-data.service';
import { TelaoCourtCardComponent } from './telao-court-card.component';
import { TelaoVotacaoComponent } from './telao-votacao.component';
import { TelaoFinalModeComponent } from './telao-final-mode.component';
import { finalKindOf, finalShowcaseOf, hasOtherLiveCourts } from './telao-final-mode';
import { TelaoKocModeComponent } from './telao-koc-mode.component';
import { TelaoLedSoloComponent } from './telao-led-solo.component';
import { kocShowcaseOf } from './telao-koc-mode';
import { isKingOfCourtMatchType, kocCardTitle } from '../data/koc';
import { callOf, courtNowOf, courtPageCount, courtPageOf, ROTATE_INTERVAL_MS, teamShortLabel, upcomingQueue } from './telao-selectors';

/** Rodízio do modo GRANDE FINAL quando outras quadras também estão jogando: a final segura a
 *  tela por mais tempo, mas a grade volta pra quem joga fora da quadra decisiva acompanhar. */
const FINAL_TAKEOVER_MS = 30_000;
const FINAL_GRID_MS = 20_000;

const CLOCK_FMT = new Intl.DateTimeFormat('pt-BR', { hour: '2-digit', minute: '2-digit', second: '2-digit', timeZone: 'America/Sao_Paulo' });
const HEADER_DAY_FMT = new Intl.DateTimeFormat('pt-BR', { weekday: 'long', day: '2-digit', month: 'short', timeZone: 'America/Sao_Paulo' });

interface TelaoQueueRow {
  id: string;
  time: string;
  day: string | null;
  court: string;
  /** Confronto clássico; vazio quando a linha é rodada KOTC (`title` sozinho). */
  a: string;
  b: string;
  /** Nome da rodada KOTC no lugar de "A definir vs A definir". */
  title: string | null;
  meta: string;
}

/** A arte do telão (canvas lógico 1920×1080, escalada pelo `TelaoStageComponent`): header com
 *  relógio, grade de quadras, fila de próximos jogos e barra de chamada. Só LÊ o
 *  `TelaoDataService` provido pela página host (TV ou preview da config). */
@Component({
  selector: 'og-telao-screen',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [TelaoVotacaoComponent, TelaoCourtCardComponent, TelaoFinalModeComponent, TelaoKocModeComponent, TelaoLedSoloComponent, OgPulseDirective],
  host: { class: 'og-telao' },
  template: `
    @if (votacaoOnly) {
      <og-telao-votacao />
    } @else if (finalTakeover(); as fm) {
      <og-telao-final-mode
        [match]="fm.match"
        [kind]="fm.kind"
        [state]="fm.state"
        [teamA]="finalTeamA()"
        [teamB]="finalTeamB()"
        [eventLine]="finalEventLine()"
        [categoryLine]="finalCategoryLine()"
        [courtLabel]="finalCourtLabel()"
        [clock]="clock()"
        [streakA]="finalStreak().a"
        [streakB]="finalStreak().b"
      />
    } @else if (kocTakeover(); as koc) {
      <og-telao-koc-mode
        [match]="koc.match"
        [eventLine]="kocEventLine()"
        [locationLine]="kocLocationLine()"
        [clock]="clockShort()"
        [nowMs]="now()"
        [teamsById]="teams()"
        [roundTotal]="kocRoundTotal()"
      />
    } @else if (ledSolo(); as solo) {
      <og-telao-led-solo
        [categoryName]="solo.categoryName"
        [match]="solo.match"
        [teamA]="solo.teamA"
        [teamB]="solo.teamB"
        [nowMs]="now()"
        [lances]="solo.lances"
        [gold]="solo.gold"
      />
    } @else {
    <header class="og-telao-head">
      <span class="og-telao-brand">
        <span class="og-telao-brand-name">nexa<em>GO</em></span>
        <span class="og-telao-brand-kicker">Ao vivo</span>
      </span>
      <span class="og-telao-title">
        <span class="og-telao-event">{{ tournament()?.name ?? 'Carregando…' }}</span>
        <span class="og-telao-sub">{{ headerSub() }}</span>
      </span>
      <span class="og-telao-clock">{{ clock() }}</span>
    </header>

    <div class="og-telao-body" [class.no-queue]="!showQueue()">
      <div
        class="og-telao-grid"
        [class.single-row]="courtCards().length === 2"
        [class.solo]="courtCards().length === 1"
        [ogPulse]="pageIndex()"
      >
        @for (card of courtCards(); track card.court.id) {
          <og-telao-court-card
            [courtName]="card.courtName"
            [kind]="card.kind"
            [match]="card.match"
            [categoryLabel]="card.categoryLabel"
            [teamA]="card.teamA"
            [teamB]="card.teamB"
            [showAvatars]="showAvatars()"
            [streakA]="card.streakA"
            [streakB]="card.streakB"
            [teamsById]="teams()"
            [nowMs]="now()"
          />
        } @empty {
          <div class="og-telao-empty">{{ error() ? 'Sem conexão — reconectando…' : 'Carregando telão…' }}</div>
        }
      </div>

      @if (showQueue()) {
        <aside class="og-telao-queue">
          <header class="og-telao-queue-head">
            <span class="og-telao-queue-title">Próximos jogos</span>
            <span class="og-telao-queue-kicker">Fique por perto</span>
          </header>
          @for (row of queueRows(); track row.id; let first = $first) {
            <div class="og-telao-queue-item" [class.first]="first">
              <span class="og-telao-queue-when">
                <span class="og-telao-queue-time">{{ row.time }}</span>
                <span class="og-telao-queue-court">{{ row.day ? row.day + ' · ' : '' }}{{ row.court }}</span>
              </span>
              <span class="og-telao-queue-body">
                @if (row.title) {
                  <span class="og-telao-queue-teams">{{ row.title }}</span>
                } @else {
                  <span class="og-telao-queue-teams">{{ row.a }} <em>vs</em> {{ row.b }}</span>
                }
                <span class="og-telao-queue-meta">{{ row.meta }}{{ first ? ' · apresentar-se à quadra' : '' }}</span>
              </span>
            </div>
          } @empty {
            <div class="og-telao-queue-empty">Sem jogos agendados por enquanto.</div>
          }
          <span class="og-telao-queue-flex"></span>
          <footer class="og-telao-queue-foot">Acompanhe seu jogo e receba chamadas no app <strong>nexaGO</strong></footer>
        </aside>
      }
    </div>

    @if (cfg()?.showCall || publicQr()) {
      <footer class="og-telao-bar">
        @if (cfg()?.showCall) {
          @if (call(); as c) {
            <span class="og-telao-bar-pill">Chamada</span>
            <span class="og-telao-bar-text" [ogPulse]="c.id">
              @if (c.title) {
                <strong>{{ c.title }}</strong>&ngsp;— apresentar-se à {{ c.court }} até
              } @else {
                <strong>{{ c.a }}</strong>&ngsp;<em>vs</em>&ngsp;<strong>{{ c.b }}</strong>&ngsp;— apresentar-se à {{ c.court }} até
              }
              <span class="og-telao-bar-deadline">{{ c.deadline }}</span>
            </span>
          }
        }
        <span class="og-telao-bar-flex"></span>
        @if (publicQr(); as qr) {
          <span class="og-telao-bar-qr">
            <img class="og-telao-bar-qr-img" [src]="qr" alt="QR do link de acompanhamento do torneio" />
            <span class="og-telao-bar-qr-text">Acompanhe&ngsp;no celular</span>
          </span>
        }
        <span class="og-telao-bar-status" [class.error]="error()">
          {{ error() ? 'Reconectando…' : 'Atualizado em tempo real' }}
          <span class="og-dot" [class.og-dot-red]="error()" [class.og-dot-pulse]="!error()"></span>
        </span>
      </footer>
    }
    }
  `,
  styles: `
    :host {
      display: flex;
      flex-direction: column;
      position: relative;
      width: 1920px;
      height: 1080px;
      background: var(--nx-bg);
      color: var(--nx-text);
      font-family: var(--nx-font-ui);
      padding: 36px 44px 0;
      gap: 26px;
      overflow: hidden;
    }
    .og-telao-head {
      display: flex;
      align-items: center;
      gap: 28px;
      flex: none;
    }
    .og-telao-brand {
      display: flex;
      flex-direction: column;
      gap: 2px;
      padding-right: 28px;
      border-right: 1px solid var(--nx-line);
    }
    .og-telao-brand-name {
      font-family: var(--nx-font-display);
      font-weight: 800;
      font-size: 30px;
    }
    .og-telao-brand-name em {
      font-style: normal;
      color: var(--nx-orange-500);
    }
    .og-telao-brand-kicker {
      font-family: var(--nx-font-mono);
      font-size: 12px;
      letter-spacing: 0.22em;
      text-transform: uppercase;
      color: var(--nx-text-dim);
    }
    .og-telao-title {
      display: flex;
      flex-direction: column;
      gap: 4px;
      min-width: 0;
    }
    .og-telao-event {
      font-family: var(--nx-font-display);
      font-weight: 800;
      font-size: 34px;
      line-height: 1.1;
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }
    .og-telao-sub {
      font-family: var(--nx-font-mono);
      font-size: 15px;
      letter-spacing: 0.16em;
      text-transform: uppercase;
      color: var(--nx-text-dim);
    }
    .og-telao-clock {
      margin-left: auto;
      font-family: var(--nx-font-mono);
      font-weight: 700;
      font-size: 52px;
      font-variant-numeric: tabular-nums;
      letter-spacing: 0.06em;
    }
    .og-telao-body {
      flex: 1;
      display: grid;
      grid-template-columns: 1fr 400px;
      gap: 26px;
      min-height: 0;
    }
    .og-telao-body.no-queue {
      grid-template-columns: 1fr;
    }
    .og-telao-grid {
      display: grid;
      grid-template-columns: repeat(2, 1fr);
      grid-template-rows: repeat(2, 1fr);
      gap: 22px;
      min-height: 0;
    }
    .og-telao-grid.single-row {
      grid-template-rows: 1fr;
    }
    /* Uma quadra só: o card estica na área inteira da grade (não fica num
       canto de 2×2 vazio). */
    .og-telao-grid.solo {
      grid-template-columns: 1fr;
      grid-template-rows: 1fr;
    }
    .og-telao-grid > * {
      min-height: 0;
      min-width: 0;
    }
    /* Rotação automática: crossfade da grade ao trocar a página de quadras. */
    .og-telao-grid.og-pulse-run {
      animation: og-telao-fade 300ms var(--nx-ease-out);
    }
    .og-telao-empty {
      grid-column: 1 / -1;
      display: flex;
      align-items: center;
      justify-content: center;
      color: var(--nx-text-dim);
      font-size: 24px;
    }
    .og-telao-queue {
      display: flex;
      flex-direction: column;
      gap: 14px;
      background: var(--nx-surface-0);
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-4);
      padding: 24px;
      min-height: 0;
      overflow: hidden;
    }
    .og-telao-queue-head {
      display: flex;
      align-items: baseline;
      gap: 12px;
    }
    .og-telao-queue-title {
      font-family: var(--nx-font-display);
      font-weight: 800;
      font-size: 24px;
      text-transform: uppercase;
      letter-spacing: 0.02em;
    }
    .og-telao-queue-kicker {
      font-family: var(--nx-font-mono);
      font-size: 12px;
      letter-spacing: 0.18em;
      text-transform: uppercase;
      color: var(--nx-text-dim);
    }
    .og-telao-queue-item {
      display: flex;
      gap: 16px;
      align-items: center;
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-3);
      padding: 14px 16px;
      /* Jogo novo na fila entra deslizando (itens existentes são reusados pelo track). */
      animation: og-telao-rise 240ms var(--nx-ease-out);
      transition:
        border-color var(--nx-d-base) var(--nx-ease-out),
        background-color var(--nx-d-base) var(--nx-ease-out);
    }
    .og-telao-queue-item.first {
      border-color: rgba(255, 106, 26, 0.55);
      background: var(--nx-orange-tint);
    }
    .og-telao-queue-when {
      display: flex;
      flex-direction: column;
      align-items: center;
      gap: 2px;
      flex: none;
      min-width: 74px;
    }
    .og-telao-queue-time {
      font-family: var(--nx-font-mono);
      font-weight: 700;
      font-size: 22px;
      color: var(--nx-orange-400);
      font-variant-numeric: tabular-nums;
    }
    .og-telao-queue-court {
      font-family: var(--nx-font-mono);
      font-size: 11px;
      letter-spacing: 0.12em;
      text-transform: uppercase;
      color: var(--nx-text-dim);
    }
    .og-telao-queue-body {
      display: flex;
      flex-direction: column;
      gap: 3px;
      min-width: 0;
    }
    .og-telao-queue-teams {
      font-weight: 700;
      font-size: 18px;
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }
    .og-telao-queue-teams em {
      font-style: normal;
      color: var(--nx-text-dim);
      font-weight: 500;
    }
    .og-telao-queue-meta {
      font-size: 13px;
      color: var(--nx-text-mute);
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }
    .og-telao-queue-empty {
      color: var(--nx-text-dim);
      font-size: 15px;
      padding: 10px 2px;
    }
    .og-telao-queue-flex {
      flex: 1;
    }
    .og-telao-queue-foot {
      border-top: 1px solid var(--nx-line);
      padding-top: 14px;
      font-size: 14px;
      color: var(--nx-text-mute);
      text-align: center;
    }
    .og-telao-bar {
      flex: none;
      display: flex;
      align-items: center;
      gap: 18px;
      border-top: 1px solid var(--nx-line);
      margin: 0 -44px;
      padding: 20px 44px 22px;
    }
    .og-telao-bar-pill {
      font-family: var(--nx-font-mono);
      font-size: 14px;
      font-weight: 700;
      letter-spacing: 0.14em;
      text-transform: uppercase;
      color: var(--nx-text-on-orange);
      background: var(--nx-orange-500);
      border-radius: var(--nx-r-pill);
      padding: 8px 18px;
    }
    .og-telao-bar-text {
      font-size: 22px;
      color: var(--nx-text);
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }
    .og-telao-bar-text em {
      font-style: normal;
      color: var(--nx-text-dim);
    }
    .og-telao-bar-deadline {
      font-family: var(--nx-font-mono);
      font-weight: 700;
      color: var(--nx-orange-400);
    }
    .og-telao-bar-flex {
      flex: 1;
    }
    .og-telao-bar-status {
      display: inline-flex;
      align-items: center;
      gap: 10px;
      font-family: var(--nx-font-mono);
      font-size: 13px;
      letter-spacing: 0.16em;
      text-transform: uppercase;
      color: var(--nx-text-dim);
    }
    .og-telao-bar-status .og-dot {
      background: var(--nx-win);
    }
    .og-telao-bar-status.error {
      color: var(--nx-pending);
    }
    .og-telao-bar-status.error .og-dot {
      background: var(--nx-live);
    }
    .og-telao-bar-qr {
      display: inline-flex;
      align-items: center;
      gap: 12px;
      margin-right: 24px;
    }
    .og-telao-bar-qr-img {
      width: 96px;
      height: 96px;
      border-radius: 8px;
      background: #fff;
      padding: 4px;
    }
    .og-telao-bar-qr-text {
      max-width: 140px;
      font-size: 20px;
      line-height: 1.15;
      color: var(--nx-text-mute);
    }
    /* Nova chamada: o texto da barra entra deslizando de baixo. */
    .og-telao-bar-text.og-pulse-run {
      animation: og-telao-rise 260ms var(--nx-ease-out);
    }
    @keyframes og-telao-fade {
      from {
        opacity: 0.2;
      }
      to {
        opacity: 1;
      }
    }
    @keyframes og-telao-rise {
      from {
        transform: translateY(10px);
        opacity: 0;
      }
      to {
        transform: translateY(0);
        opacity: 1;
      }
    }
    @media (prefers-reduced-motion: reduce) {
      .og-telao-grid.og-pulse-run,
      .og-telao-queue-item,
      .og-telao-bar-text.og-pulse-run {
        animation: none;
      }
      .og-telao-queue-item {
        transition: none;
      }
    }
  `,
})
export class TelaoScreenComponent {
  private readonly svc = inject(TelaoDataService);

  /** `?tela=votacao`: a TV mostra só a votação do destaque; qualquer outro valor mantém o telão. */
  protected readonly votacaoOnly = inject(ActivatedRoute, { optional: true })?.snapshot.queryParamMap.get('tela') === 'votacao';

  protected readonly now = signal(Date.now());
  /** Mapa `teamId` → dupla, para o card da rodada KOTC: ela tem elenco, não dois
   *  lados, então `teamA`/`teamB` não bastam. */
  protected readonly teams = computed(() => this.svc.teams());
  protected readonly pageIndex = signal(0);

  protected readonly tournament = this.svc.tournament;
  protected readonly error = this.svc.error;

  protected readonly cfg = computed(() => {
    const t = this.svc.tournament();
    return t ? effectiveTelaoConfig(t) : null;
  });

  protected readonly showAvatars = computed(() => this.cfg()?.showAvatars ?? true);
  protected readonly showQueue = computed(() => this.cfg()?.showUpcoming ?? true);

  /** QR do link público (`/t/{id}`) — resolvido uma vez por torneio. As dependências são
   *  estáveis (id e flag); NUNCA dependa de um computed que tica com o relógio aqui, senão o
   *  efeito reinicia pra sempre. */
  protected readonly publicQr = signal<string | null>(null);

  /** Partidas com o nome da quadra resolvido pelo `courtId` (jogos auto-agendados antigos). */
  private readonly matches = computed(() => resolveCourtNames(this.svc.matches(), this.svc.tournament()?.courts ?? []));

  private readonly categoryNameById = computed(() => new Map((this.svc.tournament()?.categories ?? []).map((c) => [c.id, c.name])));

  protected readonly clock = computed(() => CLOCK_FMT.format(new Date(this.now())));
  /** Relógio de parede sem segundos — o mockup KOTC usa HH:mm. */
  protected readonly clockShort = computed(() => {
    const full = this.clock();
    const parts = full.split(':');
    return parts.length >= 2 ? `${parts[0]}:${parts[1]}` : full;
  });

  protected readonly headerSub = computed(() => {
    const t = this.svc.tournament();
    if (!t) return '';
    const day = HEADER_DAY_FMT.format(new Date(this.now()));
    return [t.sportLabel, t.location ?? t.city, day].filter(Boolean).join(' · ');
  });

  // ── Modo King of the Court (tela cheia) ─────────────────────
  /** Rodada KOTC ao vivo (ou recém-encerrada) nas quadras do telão. A Grande
   *  Final de duelo tem prioridade no template; sem ela, isto assume a TV. */
  protected readonly kocTakeover = computed(() => {
    const cfg = this.cfg();
    if (!cfg) return null;
    return kocShowcaseOf(this.matches(), cfg.courtIds, this.now(), this.svc.finishMemory());
  });

  protected readonly kocEventLine = computed(() => {
    const t = this.svc.tournament();
    const m = this.kocTakeover()?.match;
    if (!t || !m) return t?.name ?? '';
    const cat = m.categoryId ? this.categoryNameById().get(m.categoryId) : null;
    return [t.name, cat].filter(Boolean).join(' · ');
  });

  protected readonly kocLocationLine = computed(() => {
    const t = this.svc.tournament();
    return (t?.location ?? t?.city ?? '').trim();
  });

  protected readonly kocRoundTotal = computed(() => {
    const m = this.kocTakeover()?.match;
    if (!m?.categoryId) return 0;
    return this.matches().filter(
      (x) =>
        x.categoryId === m.categoryId &&
        isKingOfCourtMatchType(x.matchType) &&
        (x.matchType ?? '').toLowerCase().replace(/_/g, ' ').includes('koc round'),
    ).length;
  });

  protected readonly courtCards = computed(() => {
    const t = this.svc.tournament();
    const cfg = this.cfg();
    if (!t || !cfg) return [];
    const courtById = new Map(t.courts.map((c) => [c.id, c]));
    const teams = this.svc.teams();
    const streaks = this.svc.streaks();
    return courtPageOf(cfg.courtIds, this.pageIndex()).map((courtId) => {
      const { kind, match } = courtNowOf(this.matches(), courtId, this.now(), this.svc.finishMemory());
      const streak = cfg.showStreak && match ? streaks.get(match.id) : undefined;
      return {
        court: courtById.get(courtId) ?? { id: courtId, name: courtId, order: 0 },
        courtName: formatCourtLabel(courtById.get(courtId)?.name ?? courtId),
        kind,
        match,
        categoryLabel: match ? this.categoryLabelOf(match, match.koc != null) : '',
        teamA: match ? (teams.get(match.teamAId) ?? fallbackTeamDisplay(match.team1Label)) : null,
        teamB: match ? (teams.get(match.teamBId) ?? fallbackTeamDisplay(match.team2Label)) : null,
        streakA: streak?.side === 'A' ? streak.count : 0,
        streakB: streak?.side === 'B' ? streak.count : 0,
      };
    });
  });

  /** Telão de UMA quadra (o painel de LED da beira da areia): partida ao vivo ou recém-encerrada
   *  ocupa a tela inteira, com lados que trocam sozinhos. Quadra livre ou à espera do próximo jogo
   *  volta pra grade com a fila de próximos. */
  protected readonly ledSolo = computed(() => {
    if (this.cfg()?.courtIds.length !== 1) return null;
    const card = this.courtCards()[0];
    const m = card?.match;
    if (!m || m.koc != null || (card.kind !== 'live' && card.kind !== 'finished') || !card.teamA || !card.teamB) return null;
    return {
      categoryName: m.categoryId ? (this.categoryNameById().get(m.categoryId) ?? null) : null,
      match: m,
      teamA: card.teamA,
      teamB: card.teamB,
      lances: this.soloLances(),
      gold: finalKindOf(m.matchType) === 'final',
    };
  });

  /** ACE e Monster Block disparados no painel de Transmissão, com a quadra que ela segue — o
   *  placar de quadra única decide se o lance é dele (ver `telao-lances.ts`). */
  private readonly soloLances = computed(() => {
    const c = this.svc.broadcast();
    const courtId = this.cfg()?.courtIds[0] ?? '';
    return c ? { lances: c.lances, transmissaoCourtId: c.courtId, telaoCourtId: courtId } : null;
  });

  private readonly queue = computed(() => {
    const cfg = this.cfg();
    if (!cfg) return [];
    return upcomingQueue(this.matches(), cfg.courtIds, this.now());
  });

  protected readonly queueRows = computed<TelaoQueueRow[]>(() => {
    const teams = this.svc.teams();
    const today = spDayLabel(new Date(this.now()));
    return this.queue().map((m) => {
      const day = spDayLabel(m.scheduledAt!);
      const title = kocCardTitle(m);
      return {
        id: m.id,
        time: spTimeLabel(m.scheduledAt!),
        day: day === today ? null : day,
        court: formatCourtLabel(m.court),
        a: title ? '' : (teams.get(m.teamAId)?.short ?? teamShortLabel(m.team1Label)),
        b: title ? '' : (teams.get(m.teamBId)?.short ?? teamShortLabel(m.team2Label)),
        title,
        meta: this.categoryLabelOf(m, /* omitRound when title already is the round */ title != null),
      };
    });
  });

  // ── Modo GRANDE FINAL ───────────────────────────────────────
  /** Alterna entre a final e a grade quando outras quadras também estão jogando. */
  private readonly finalPhase = signal<'final' | 'grid'>('final');

  /** Com UMA quadra a final não troca de tela: é o placar de quadra única, em dourado (pedido do
   *  dono — no painel de LED a final tem que ser lida igual aos outros jogos). */
  private readonly finalShowcase = computed(() => {
    const cfg = this.cfg();
    if (!cfg?.showFinalMode || cfg.courtIds.length === 1) return null;
    return finalShowcaseOf(this.matches(), cfg.courtIds, this.now(), this.svc.finishMemory());
  });

  /** A tela de campeões (90 s, clímax do torneio) nunca sai do ar pro rodízio — só o ao vivo
   *  reveza com a grade. */
  protected readonly finalTakeover = computed(() => {
    const showcase = this.finalShowcase();
    if (!showcase) return null;
    if (showcase.state === 'champions') return showcase;
    return this.finalPhase() === 'final' ? showcase : null;
  });

  protected readonly finalTeamA = computed(() => {
    const m = this.finalShowcase()?.match;
    return m ? (this.svc.teams().get(m.teamAId) ?? fallbackTeamDisplay(m.team1Label)) : null;
  });

  protected readonly finalTeamB = computed(() => {
    const m = this.finalShowcase()?.match;
    return m ? (this.svc.teams().get(m.teamBId) ?? fallbackTeamDisplay(m.team2Label)) : null;
  });

  protected readonly finalEventLine = computed(() => {
    const t = this.svc.tournament();
    return t ? [t.name, t.location ?? t.city].filter(Boolean).join(' · ') : '';
  });

  protected readonly finalCategoryLine = computed(() => {
    const m = this.finalShowcase()?.match;
    if (!m) return '';
    const category = m.categoryId ? this.categoryNameById().get(m.categoryId) : null;
    return [category, m.bestOf === 1 ? 'Set único' : `Melhor de ${m.bestOf} sets`].filter(Boolean).join(' · ');
  });

  protected readonly finalCourtLabel = computed(() => {
    const m = this.finalShowcase()?.match;
    return m ? formatCourtLabel(m.court) || 'Quadra' : '';
  });

  /** Pontos seguidos da decisiva — mesma fonte e mesmo toggle da grade. */
  protected readonly finalStreak = computed(() => {
    const m = this.finalShowcase()?.match;
    const streak = this.cfg()?.showStreak && m ? this.svc.streaks().get(m.id) : undefined;
    return { a: streak?.side === 'A' ? streak.count : 0, b: streak?.side === 'B' ? streak.count : 0 };
  });

  /** Id da final que precisa revezar com a grade, ou `null` quando ela pode segurar a tela.
   *  É uma STRING de propósito: `finalShowcase` devolve um objeto novo a cada tique do
   *  relógio (1 s) e reiniciaria o timer do rodízio pra sempre — com a chave estável o efeito
   *  só re-executa quando a situação realmente muda. */
  private readonly finalRotationKey = computed(() => {
    const showcase = this.finalShowcase();
    const cfg = this.cfg();
    if (!showcase || showcase.state !== 'live' || !cfg) return null;
    return hasOtherLiveCourts(this.svc.matches(), cfg.courtIds, showcase.match) ? showcase.match.id : null;
  });

  protected readonly call = computed(() => {
    const c = callOf(this.queue());
    if (!c) return null;
    const teams = this.svc.teams();
    const title = kocCardTitle(c.match);
    return {
      id: c.match.id,
      a: title ? '' : (teams.get(c.match.teamAId)?.short ?? teamShortLabel(c.match.team1Label)),
      b: title ? '' : (teams.get(c.match.teamBId)?.short ?? teamShortLabel(c.match.team2Label)),
      title,
      court: formatCourtLabel(c.match.court) || 'quadra',
      deadline: spTimeLabel(c.deadline),
    };
  });

  constructor() {
    const clockTimer = setInterval(() => this.now.set(Date.now()), 1000);
    inject(DestroyRef).onDestroy(() => clearInterval(clockTimer));

    // QR do link público: gera uma vez por torneio, não a cada tique do relógio. Guarda contra
    // resolução fora de ordem — se id/flag mudarem de novo antes da promessa atual resolver, o
    // `.then()` velho não pode sobrescrever o valor mais novo.
    effect((onCleanup) => {
      const id = this.svc.tournamentId();
      const show = this.cfg()?.showPublicQr ?? true;
      let stale = false;
      onCleanup(() => {
        stale = true;
      });
      if (!id || !show) {
        this.publicQr.set(null);
        return;
      }
      void shareQrSvgDataUrl(publicTournamentUrl(location.origin, id)).then((url) => {
        if (!stale) this.publicQr.set(url);
      });
    });

    // Rotação automática: avança a página da grade quando há mais quadras do que cabem.
    effect((onCleanup) => {
      const cfg = this.cfg();
      const pages = cfg ? courtPageCount(cfg.courtIds.length) : 1;
      if (!cfg?.autoRotate || pages <= 1) {
        this.pageIndex.set(0);
        return;
      }
      const timer = setInterval(() => this.pageIndex.update((i) => (i + 1) % pages), ROTATE_INTERVAL_MS);
      onCleanup(() => clearInterval(timer));
    });

    // Rodízio do modo GRANDE FINAL: só quando há jogo em OUTRA quadra do telão; senão a
    // final segura a tela inteira até acabar.
    effect((onCleanup) => {
      if (!this.finalRotationKey()) {
        this.finalPhase.set('final');
        return;
      }
      let timer: ReturnType<typeof setTimeout>;
      const schedule = (phase: 'final' | 'grid') => {
        this.finalPhase.set(phase);
        timer = setTimeout(() => schedule(phase === 'final' ? 'grid' : 'final'), phase === 'final' ? FINAL_TAKEOVER_MS : FINAL_GRID_MS);
      };
      schedule('final');
      onCleanup(() => clearTimeout(timer));
    });
  }

  private categoryLabelOf(m: TournamentMatch, omitRound = false): string {
    const category = m.categoryId ? this.categoryNameById().get(m.categoryId) : null;
    if (omitRound) return category ?? '';
    return [category, m.round].filter(Boolean).join(' · ');
  }
}
