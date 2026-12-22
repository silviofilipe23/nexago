import { ChangeDetectionStrategy, Component, computed, effect, inject, input, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import type { KocRoundState } from '../data/koc';
import { compactTeamLabel, type PillTone } from '../data/mock-data';
import type { MatchDisplayStatus, TournamentMatch } from '../data/matches-repository';
import { formatCourtLabel, spDayLabel, spTimeLabel } from '../data/schedule-format';
import { OgCardComponent } from '../ui/card.component';
import { OgIconComponent } from '../ui/icon.component';
import { OgPageHeaderComponent } from '../ui/page-header.component';
import { OgPillComponent } from '../ui/pill.component';
import { ChaveamentoContextService } from './chaveamento-context.service';
import { isKobSlot, kobCanScore, kobListOrder, kobScoreText, kobShortAthleteNames, kobShortSideLabel, kobSideLabel, kobSitsOutText } from './kob-match-view';
import { OgReverterWoDialogComponent } from './reverter-wo-dialog.component';

const JOGO_TONE: Record<MatchDisplayStatus, PillTone> = { scheduled: 'orange', in_progress: 'red', completed: 'dim', canceled: 'dim' };
const JOGO_LABEL: Record<MatchDisplayStatus, string> = { scheduled: 'Agendado', in_progress: 'Ao vivo', completed: 'Encerrado', canceled: 'Cancelado' };

/** Filtro por situação. Cancelado não tem aba própria: raro, e aparece em "Todos". */
type JogoFilter = 'all' | 'in_progress' | 'scheduled' | 'slot' | 'completed';
const FILTERS: { id: JogoFilter; label: string; empty: string }[] = [
  { id: 'all', label: 'Todos', empty: 'Nenhum jogo nesta categoria' },
  { id: 'in_progress', label: 'Ao vivo', empty: 'Nenhum jogo ao vivo agora' },
  { id: 'scheduled', label: 'Agendados', empty: 'Nenhum jogo agendado' },
  // Só existe no Rei/Rainha da Praia: fase seguinte já na agenda, ainda sem atletas.
  { id: 'slot', label: 'Vagas', empty: 'Nenhuma vaga aguardando atletas' },
  { id: 'completed', label: 'Encerrados', empty: 'Nenhum jogo encerrado ainda' },
];

/** Lista de partidas — dados reais de `listMatches` (Task O6): horário, confronto, placar,
 *  quadra e status REAL do doc (incluindo "Ao vivo" quando a mesa está rodando). Cada linha
 *  leva pra mesa ao vivo (`ao-vivo/:matchId` — iniciar/marcar ponto a ponto) e pro placar
 *  completo (`placar/:matchId`). Enquanto a tela está aberta, `watchMatchesLive` mantém
 *  status/placar em sincronia — encerrar numa mesa atualiza esta lista na hora.
 *
 *  No TABLET (card entre ~520px e ~980px, que é todo iPad em retrato e também o de paisagem
 *  com a sidebar fixa) a partida cabe em UMA linha: nome de cada atleta em dois nomes
 *  (`compactTeamLabel`), confronto sem quebra, e as colunas que não cabem saem em ordem — nº,
 *  fase e a linha de apoio somem, e o SELO DE STATUS passa a dividir a coluna do placar (ou
 *  existe placar, ou existe o motivo de não existir). HORÁRIO, confronto, placar, QUADRA e a
 *  ação ficam de pé até o telefone. O que sai da linha continua no `title` da célula do
 *  confronto. */
@Component({
  selector: 'og-jogos',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [RouterLink, OgPageHeaderComponent, OgCardComponent, OgIconComponent, OgPillComponent, OgReverterWoDialogComponent],
  template: `
    <og-page-header title="Jogos & placares" [subtitle]="headerSubtitle()">
      <a class="og-mini-btn og-mini-btn-primary" [routerLink]="['/painel/eventos', id(), 'categorias', catId(), 'agendamento']"><og-icon name="plus" [size]="14" />Agendar partida</a>
    </og-page-header>

    <div class="og-content">
      @if (ctx.loadingTournaments() || ctx.loadingMatches()) {
        <og-card pad="0" flex="1">
          <div class="og-table-body">
            @for (i of [1, 2, 3]; track i) {
              <div class="og-row"><div class="og-skeleton-line" style="width:100%"></div></div>
            }
          </div>
        </og-card>
      } @else if (ctx.tournaments().length > 0 && ctx.matches().length === 0) {
        <div class="og-card" style="color:var(--nx-text-dim);font-family:var(--nx-font-ui);font-size:13px">Chaves ainda não geradas</div>
      } @else {
        <div class="og-filter-bar og-jogos-filter" role="group" aria-label="Filtrar por situação">
          @for (f of filters(); track f.id) {
            <button type="button" class="og-chip" [class.active]="activeFilter() === f.id" [attr.aria-pressed]="activeFilter() === f.id" (click)="filter.set(f.id)">
              {{ f.label }}<span class="og-jogos-filter-count">{{ filterCounts()[f.id] }}</span>
            </button>
          }
        </div>
        <og-card pad="0" flex="1" class="og-jogos-card">
          <div class="og-table-head og-jogos-grid">
            <span class="col-num">Nº</span>
            <span>Quando</span>
            <span>Partida</span>
            <span class="col-score">Placar</span>
            <span class="col-court">Quadra</span>
            <span class="col-status">Status</span>
            <span></span>
          </div>
          <div class="og-table-body">
            @for (j of visibleJogos(); track j.match.id) {
              <div class="og-row og-jogos-grid" [class.live]="j.status === 'in_progress'">
                <span class="og-jogos-number col-num">#{{ j.match.matchNumber }}</span>
                <span class="og-jogos-when">
                  <span class="og-jogos-time">{{ j.time }}</span>
                  @if (j.day) {
                    <span class="og-jogos-day">{{ j.day }}</span>
                  }
                </span>
                <span class="og-jogos-match" [title]="j.info">
                  <span class="og-jogos-teams" [class.solo]="j.match.kob">
                    @if (j.match.koc; as round) {
                      <!-- Rodada King of the Court: não há confronto. Mostrar
                           "A definir vs A definir" seria mentira — a rodada tem
                           ELENCO, e o que identifica a linha é o tamanho dele. -->
                      <span class="og-jogos-team">{{ kocRosterLabel(round) }}</span>
                    } @else if (j.match.kob) {
                      <!-- Lados montados só para este jogo: os dois nomes, ou de onde vêm. -->
                      <span class="og-jogos-team" [class.slot]="j.slot" [title]="j.sideA">{{ j.shortA }}</span>
                      <span class="og-jogos-vs">×</span>
                      <span class="og-jogos-team" [class.slot]="j.slot" [title]="j.sideB">{{ j.shortB }}</span>
                    } @else {
                      <span class="og-jogos-team" [title]="j.match.team1Label">{{ compact(j.match.team1Label) }}</span>
                      <span class="og-jogos-vs">vs</span>
                      <span class="og-jogos-team" [title]="j.match.team2Label">{{ compact(j.match.team2Label) }}</span>
                    }
                  </span>
                  <!-- Linha de apoio: a fase, e o que as colunas soltarem quando o card aperta,
                       pra o dado descer em vez de sumir da tela (padrão da lista de inscrições).
                       APAGA na faixa do tablet, onde a partida tem de caber em uma linha. -->
                  <span class="og-jogos-meta">
                    <span class="m-num">#{{ j.match.matchNumber }} · </span>{{ j.meta }}<span class="m-court"> · {{ j.court }}</span
                    ><span class="m-score"> · {{ j.score }}</span><span class="m-status"> · {{ j.statusLabel }}</span>
                  </span>
                </span>
                <span class="og-jogos-score col-score">
                  @if (j.status === 'in_progress') {
                    <span class="og-dot og-dot-red og-dot-pulse only-tight score-dot"></span>
                  }
                  <span class="only-wide">{{ j.score }}</span>
                  @if (j.hasScore) {
                    <span class="only-tight">{{ j.scoreTight }}</span>
                  } @else {
                    <!-- Sem placar, a coluna diz POR QUE não tem: é o selo de status, que na
                         faixa do tablet não cabe em coluna própria. -->
                    <span class="only-tight score-pill"><og-pill [tone]="j.tone">{{ j.statusLabel }}</og-pill></span>
                  }
                </span>
                <span class="og-jogos-quadra col-court" [title]="j.court"
                  ><span class="only-wide">{{ j.match.court ?? '—' }}</span><span class="only-tight">{{ j.courtShort }}</span
                  ><span class="court-phone">{{ j.court }}</span></span
                >
                <span class="og-jogos-status col-status">
                  @if (j.status === 'in_progress') {
                    <span class="og-dot og-dot-red og-dot-pulse"></span>
                  }
                  <og-pill [tone]="j.tone">{{ j.statusLabel }}</og-pill>
                </span>
                @if (j.match.koc; as round) {
                  <!-- Rodada KOTC: a mesa é a de elenco/fila/tabela (a rota ao-vivo
                       delega pelo formato). NÃO oferecer "lançar placar": a rodada não
                       tem sets nem dois lados pra preencher. -->
                  <span class="og-jogos-actions">
                    @if (round.teamIds.length === 0) {
                      <span class="og-ghost-btn" style="opacity:0.45;pointer-events:none" title="Elenco definido quando a fase anterior terminar">Aguardando</span>
                    } @else if (j.status === 'completed') {
                      <a class="og-ghost-btn" [routerLink]="['/painel/eventos', id(), 'categorias', catId(), 'ao-vivo', j.match.id]" title="Tabela final da rodada">Ver tabela</a>
                    } @else if (j.status === 'in_progress') {
                      <a class="og-mini-btn og-mini-btn-primary" [routerLink]="['/painel/eventos', id(), 'categorias', catId(), 'ao-vivo', j.match.id]">Mesa</a>
                    } @else {
                      <a class="og-mini-btn" [routerLink]="['/painel/eventos', id(), 'categorias', catId(), 'ao-vivo', j.match.id]">Abrir mesa</a>
                    }
                    @if (overlayCourtHref(j.match); as href) {
                      <a class="og-ghost-btn og-jogos-overlay" [href]="href" target="_blank" rel="noopener" title="Overlay da quadra (OBS)" aria-label="Overlay da quadra (OBS)"
                        ><og-icon name="tv" [size]="18" /><span class="ov-label">Overlay</span></a
                      >
                    }
                  </span>
                } @else if (j.slot) {
                  <!-- Vaga: sem atletas não há placar, mesa nem W.O.; só o horário muda. -->
                  <span class="og-jogos-actions">
                    <a
                      class="og-ghost-btn og-jogos-mover"
                      [routerLink]="['/painel/eventos', id(), 'categorias', catId(), 'agendamento']"
                      [queryParams]="{ partida: j.match.id }"
                      [attr.aria-label]="'Mudar horário do jogo ' + j.match.matchNumber"
                      ><og-icon name="calendar" [size]="16" />Mudar horário</a
                    >
                  </span>
                } @else if (canOpenScore(j.match)) {
                  <span class="og-jogos-actions">
                    @if (j.status === 'in_progress') {
                      <a class="og-mini-btn og-mini-btn-primary" [routerLink]="['/painel/eventos', id(), 'categorias', catId(), 'ao-vivo', j.match.id]">Ao vivo</a>
                    } @else if (j.status === 'scheduled') {
                      <a class="og-mini-btn" [routerLink]="['/painel/eventos', id(), 'categorias', catId(), 'ao-vivo', j.match.id]">Iniciar</a>
                    }
                    <a class="og-ghost-btn" [routerLink]="['/painel/eventos', id(), 'categorias', catId(), 'placar', j.match.id]"
                      ><span class="only-wide">{{ j.status === 'scheduled' ? 'Lançar placar' : 'Placar' }}</span><span class="only-tight">Placar</span></a
                    >
                    @if (canRevertWalkover(j.match)) {
                      <!-- W.O. lançado por engano: desfaz o resultado e o avanço na chave. -->
                      <button type="button" class="og-ghost-btn og-jogos-revert-wo" title="Reverter W.O. lançado por engano" (click)="revertWo.set(j.match)">
                        <span class="only-wide">Reverter W.O.</span><span class="only-tight">Rev. W.O.</span>
                      </button>
                    }
                    @if (overlayCourtHref(j.match); as href) {
                      <a class="og-ghost-btn og-jogos-overlay" [href]="href" target="_blank" rel="noopener" title="Overlay da quadra (OBS)" aria-label="Overlay da quadra (OBS)"
                        ><og-icon name="tv" [size]="18" /><span class="ov-label">Overlay</span></a
                      >
                    }
                  </span>
                } @else {
                  <span class="og-jogos-actions">
                    <span class="og-ghost-btn" style="opacity:0.45;pointer-events:none" title="Aguardando as duas equipes">Aguardando</span>
                    @if (overlayCourtHref(j.match); as href) {
                      <a class="og-ghost-btn og-jogos-overlay" [href]="href" target="_blank" rel="noopener" title="Overlay da quadra (OBS)" aria-label="Overlay da quadra (OBS)"
                        ><og-icon name="tv" [size]="18" /><span class="ov-label">Overlay</span></a
                      >
                    }
                  </span>
                }
              </div>
            } @empty {
              <p class="og-empty">{{ emptyLabel() }}</p>
            }
          </div>
        </og-card>
      }
    </div>

    @if (revertWo(); as m) {
      <og-reverter-wo-dialog [match]="m" (reverted)="onWalkoverReverted()" (cancelled)="revertWo.set(null)" />
    }
  `,
  styles: `
    /* Cabeçalho e linha declaram as colunas no MESMO lugar (a variável), senão saem
       do prumo assim que uma delas muda — o erro que a antiga tabela em flex tinha,
       com as larguras repetidas inline nos dois. */
    .og-jogos-card {
      container-type: inline-size;
    }

    .og-jogos-grid {
      display: grid;
      grid-template-columns: var(--jogos-cols);
      gap: 14px;
      align-items: center;
      --jogos-cols: 40px 76px minmax(0, 1fr) 158px 88px 100px 240px;
    }

    .col-score {
      text-align: center;
    }

    .og-jogos-when {
      display: flex;
      flex-direction: column;
      gap: 1px;
    }

    /* Confronto e linha de apoio no mesmo container: a de apoio nasce com 100% de base, então
       desce inteira quando existe, e some sem deixar buraco quando a faixa a apaga. */
    .og-jogos-match {
      display: flex;
      flex-wrap: wrap;
      align-items: baseline;
      column-gap: 10px;
      row-gap: 2px;
      min-width: 0;
    }

    .og-jogos-teams {
      display: flex;
      align-items: baseline;
      gap: 8px;
      min-width: 0;
      flex: 1 1 auto;
    }

    /* Nome nunca quebra: o que não couber vira reticências e o nome cheio fica no title.
       Os dois lados encolhem juntos, na proporção do que cada um ocupa. */
    .og-jogos-team {
      min-width: 0;
      overflow: hidden;
      text-overflow: ellipsis;
      white-space: nowrap;
    }

    /* Rei/Rainha da Praia: quem joga muda a cada rodada, então os dois lados têm de ser lidos
       inteiros. Se não couberem na linha, o segundo desce em vez de virar reticências. */
    .og-jogos-teams.solo {
      flex-wrap: wrap;
      row-gap: 0;
    }

    .og-jogos-status {
      display: flex;
      align-items: center;
      gap: 6px;
    }

    .og-jogos-actions {
      display: flex;
      align-items: center;
      gap: 8px;
      justify-content: flex-end;
    }

    .og-jogos-meta .m-num,
    .og-jogos-meta .m-court,
    .og-jogos-meta .m-score,
    .og-jogos-meta .m-status,
    .only-tight {
      display: none;
    }

    .og-jogos-meta {
      flex: 0 0 100%;
      min-width: 0;
      overflow: hidden;
      text-overflow: ellipsis;
      white-space: nowrap;
    }

    /* Faixa do tablet: a partida inteira em UMA linha. O que sai (nº, fase, linha de apoio e a
       coluna de status) vira largura pro confronto. QUADRA FICA: é operação de quadra, o dono
       pediu de volta — ela custa ~56px do confronto e por isso vem no rótulo curto. */
    @container (max-width: 980px) {
      .og-jogos-grid {
        --jogos-cols: 52px minmax(0, 1fr) 136px 44px 180px;
        gap: 6px;
      }

      .og-table-head,
      .og-table-body {
        padding-left: 12px;
        padding-right: 12px;
      }

      .col-num,
      .col-status,
      .og-jogos-meta {
        display: none;
      }

      .og-jogos-teams {
        gap: 6px;
      }

      .og-jogos-team {
        font-size: 12.5px;
      }

      .og-jogos-day {
        font-size: 9.5px;
      }

      /* O selo de status divide a coluna do placar (flex pra caber o ponto de "ao vivo"). */
      .og-jogos-score {
        display: flex;
        align-items: center;
        justify-content: center;
        gap: 6px;
        font-size: 11.5px;
      }

      .only-wide {
        display: none;
      }

      .only-tight {
        display: inline-block;
      }

      /* Recuo lateral menor que os 16px do @media (pointer: coarse) do styles.scss: quem faz o
         alvo de toque é a ALTURA de 44px, que fica de pé. São ~16px que voltam pro confronto,
         com os botões ainda em ~70x44px — acima do mínimo de 44x44 da HIG/Material. */
      .og-mini-btn,
      .og-ghost-btn {
        padding-left: 10px;
        padding-right: 10px;
      }
    }

    /* Telefone: sem largura pra colunas, o que sobrou desce pra linha de apoio — a quadra
       inclusive, que até aqui aguenta coluna própria. */
    @container (max-width: 620px) {
      .og-jogos-grid {
        --jogos-cols: 54px minmax(0, 1fr) 136px 180px;
      }

      .col-court {
        display: none;
      }

      .og-jogos-meta {
        display: block;
        /* Aqui sobra altura e falta largura: a linha de apoio quebra em duas em vez de
           esconder metade atrás de reticências. */
        white-space: normal;
        overflow: visible;
      }

      .og-jogos-meta .m-num,
      .og-jogos-meta .m-court {
        display: inline;
      }
    }

    /* Telefone estreito: não cabem confronto E ação na mesma linha, então a ação desce pra
       segunda linha do próprio bloco da partida. */
    @container (max-width: 520px) {
      .og-jogos-grid {
        --jogos-cols: 54px minmax(0, 1fr);
        row-gap: 8px;
      }

      .col-score {
        display: none;
      }

      .og-jogos-when {
        grid-column: 1;
        grid-row: 1;
      }

      .og-jogos-match {
        grid-column: 2;
        grid-row: 1;
      }

      .og-jogos-actions {
        grid-column: 2;
        grid-row: 2;
        justify-content: flex-start;
      }

      .og-jogos-meta .m-score,
      .og-jogos-meta .m-status {
        display: inline;
      }
    }

    .og-jogos-number {
      font-family: var(--nx-font-mono);
      font-weight: 700;
      font-size: 12px;
      color: var(--nx-text-dim);
    }
    .og-jogos-time {
      font-family: var(--nx-font-mono);
      font-weight: 700;
      font-size: 14px;
      color: var(--nx-orange-500);
    }
    .og-jogos-day {
      font-family: var(--nx-font-mono);
      font-size: 10px;
      font-weight: 600;
      color: var(--nx-text-dim);
      white-space: nowrap;
    }
    .og-jogos-team {
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 13.5px;
      color: var(--nx-text);
    }
    .og-jogos-team.slot {
      color: var(--nx-text-mute);
    }
    .og-jogos-mover {
      gap: 8px;
      min-height: 40px;
    }
    .og-jogos-vs {
      font-family: var(--nx-font-mono);
      font-size: 12px;
      color: var(--nx-text-dim);
      flex: none;
    }
    .og-jogos-meta {
      font-family: var(--nx-font-ui);
      font-size: 11px;
      color: var(--nx-text-dim);
    }
    .og-jogos-score {
      font-family: var(--nx-font-mono);
      font-weight: 700;
      font-size: 13px;
      color: var(--nx-text);
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }
    .og-jogos-quadra {
      font-family: var(--nx-font-ui);
      font-size: 12px;
      color: var(--nx-text-dim);
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }
    .og-empty {
      font-family: var(--nx-font-ui);
      font-size: 13px;
      color: var(--nx-text-mute);
      padding: 16px 18px;
      margin: 0;
    }
    .og-skeleton-line {
      height: 34px;
      border-radius: 6px;
      background: var(--nx-surface-1);
      position: relative;
      overflow: hidden;
    }
    .og-skeleton-line::after {
      content: '';
      position: absolute;
      inset: 0;
      background: linear-gradient(90deg, transparent, var(--nx-surface-2), transparent);
      animation: og-shimmer 1.2s infinite;
    }
    @keyframes og-shimmer {
      from {
        transform: translateX(-100%);
      }
      to {
        transform: translateX(100%);
      }
    }

    /* ── Telefone: cada partida vira um cartão ──
       Topo: horário · dia · quadra e o selo de status (com o ponto pulsando quando ao vivo).
       Meio: as duplas uma embaixo da outra — cada nome ganha a largura inteira em vez de
       dividir a linha com o outro lado — e o placar grande à direita. Embaixo, as ações:
       a principal ocupa a linha, Placar ao lado e o Overlay vira ícone. Vem DEPOIS das
       faixas acima de propósito: desfaz o que elas esconderam (status, quadra). */
    @container (max-width: 520px) {
      .og-table-head {
        display: none;
      }
      .og-table-body {
        padding: 0;
        display: flex;
        flex-direction: column;
        gap: 10px;
      }
      .og-jogos-grid {
        grid-template-columns: auto minmax(0, 1fr) auto;
        grid-template-areas:
          'when court status'
          'match match score'
          'actions actions actions';
        column-gap: 8px;
        row-gap: 10px;
      }
      .og-row.og-jogos-grid {
        padding: 12px 14px;
        border: 1px solid var(--nx-line);
        border-radius: var(--nx-r-3);
        background: var(--nx-surface-0);
      }
      .og-row.og-jogos-grid.live {
        border-color: rgba(255, 59, 48, 0.4);
      }
      .og-jogos-when {
        grid-area: when;
        flex-direction: row;
        align-items: baseline;
        gap: 8px;
      }
      .og-jogos-day {
        font-size: 11px;
      }
      .og-jogos-quadra.col-court {
        display: block;
        grid-area: court;
        font-family: var(--nx-font-mono);
      }
      .og-jogos-quadra::before {
        content: '· ';
      }
      .og-jogos-quadra .only-wide,
      .og-jogos-quadra .only-tight {
        display: none;
      }
      .og-jogos-quadra .court-phone {
        display: inline;
      }
      .og-jogos-status.col-status {
        display: flex;
        grid-area: status;
        justify-self: end;
      }
      .og-jogos-match {
        grid-area: match;
        flex-direction: column;
        align-items: stretch;
      }
      .og-jogos-teams {
        flex-direction: column;
        align-items: stretch;
        gap: 4px;
      }
      .og-jogos-vs {
        display: none;
      }
      .og-jogos-team {
        font-size: 14.5px;
      }
      .og-jogos-meta {
        margin-top: 4px;
        font-size: 12px;
      }
      .og-jogos-meta .m-court,
      .og-jogos-meta .m-score,
      .og-jogos-meta .m-status {
        display: none;
      }
      .og-jogos-score.col-score {
        display: block;
        grid-area: score;
        align-self: center;
        font-size: 15px;
      }
      .og-jogos-score .score-dot,
      .og-jogos-score .score-pill {
        display: none;
      }
      .og-jogos-actions {
        grid-area: actions;
        justify-content: stretch;
      }
      .og-jogos-actions > .og-mini-btn {
        flex: 1;
        justify-content: center;
        font-size: 14px;
      }
      .og-jogos-actions > .og-ghost-btn {
        min-height: 44px;
        justify-content: center;
        border: 1px solid var(--nx-line-strong);
        color: var(--nx-text);
        font-size: 14px;
      }
      /* Sem ação principal (encerrado, KOTC "Ver tabela"), o botão de texto ocupa a linha. */
      .og-jogos-actions > .og-ghost-btn:first-child:not(.og-jogos-overlay) {
        flex: 1;
      }
      .og-jogos-overlay {
        width: 44px;
        padding: 0;
        flex: none;
      }
      .og-jogos-actions .og-jogos-overlay og-icon {
        display: inline-flex;
      }
      .og-jogos-actions .og-jogos-overlay .ov-label {
        display: none;
      }
    }

    .og-jogos-overlay og-icon,
    .court-phone {
      display: none;
    }
    .og-jogos-filter {
      flex: none;
    }
    .og-jogos-filter-count {
      margin-left: 6px;
      font-family: var(--nx-font-mono);
      font-size: 11.5px;
      opacity: 0.75;
    }
    /* Telefone: o card vira só o trilho dos cartões (a moldura dupla sobraria), e os chips
       de filtro rolam de lado em vez de quebrar em duas linhas. */
    @media (max-width: 520px) {
      .og-jogos-card {
        background: transparent;
        border: none;
        border-radius: 0;
      }
      .og-jogos-filter {
        flex-wrap: nowrap;
        overflow-x: auto;
        scrollbar-width: none;
        margin: 0 -16px;
        padding: 0 16px;
      }
      .og-jogos-filter .og-chip {
        flex: none;
      }
    }
  `,
})
export class JogosComponent {
  readonly id = input<string>('');
  readonly catId = input<string>('');

  protected readonly ctx = inject(ChaveamentoContextService);
  protected readonly compact = compactTeamLabel;
  protected readonly filter = signal<JogoFilter>('all');
  /** Partida cujo W.O. o organizador está revertendo (diálogo aberto). */
  protected readonly revertWo = signal<TournamentMatch | null>(null);

  constructor() {
    // Lista ao vivo enquanto a tela está aberta: encerrar na mesa (esta ou outra)
    // atualiza status/placar aqui sem esperar reload manual.
    effect((onCleanup) => {
      const tid = this.id() || this.ctx.selectedTournamentId();
      if (!tid) return;
      void this.ctx.reloadMatches();
      onCleanup(this.ctx.watchMatchesLive(tid));
    });
  }

  /** "4 duplas" / "Elenco a definir" — o que identifica uma rodada KOTC na
   *  lista, já que ela não tem confronto. Elenco vazio é o estado legítimo da
   *  fase seguinte, montada só quando a anterior termina. */
  protected kocRosterLabel(round: KocRoundState): string {
    const size = round.teamIds.length;
    if (size === 0) return 'Elenco a definir';
    return size === 1 ? '1 dupla' : `${size} duplas`;
  }

  /** Só o caminho de DUELO passa por aqui — a rodada KOTC sai antes, no template.
   *  Ela nunca teria os dois lados preenchidos, e por isso o botão da mesa
   *  sumia: a linha caía direto no "Aguardando". */
  protected canOpenScore(m: TournamentMatch): boolean {
    return kobCanScore(m) && m.teamAId.length > 0 && m.teamBId.length > 0;
  }

  protected canRevertWalkover(m: TournamentMatch): boolean {
    return m.status === 'completed' && m.walkover === true;
  }

  protected async onWalkoverReverted(): Promise<void> {
    this.revertWo.set(null);
    await this.ctx.reloadMatches();
  }

  /** Browser Source do OBS por QUADRA — a partida naquele court muda sozinha.
   *  Sem courtId o link mentiria (painel vazio); esconde o botão. */
  protected overlayCourtHref(m: TournamentMatch): string {
    const tid = this.id().trim();
    const courtId = (m.courtId ?? '').trim();
    if (!tid || !courtId) return '';
    return `/overlay/${encodeURIComponent(tid)}/quadra/${encodeURIComponent(courtId)}`;
  }

  protected readonly headerSubtitle = computed(() => {
    const t = this.ctx.tournament();
    if (!t) return '';
    const cat = this.ctx.categoryName();
    return cat ? `${t.name} · categoria ${cat}` : `${t.name} · todas as categorias`;
  });

  /** "Vagas" só entra na barra quando a lista tem jogo do formato que as usa. */
  protected readonly filters = computed(() => {
    const hasKob = this.ctx.matchesFiltered().some((m) => m.kob);
    return hasKob ? FILTERS : FILTERS.filter((f) => f.id !== 'slot');
  });

  /** Trocar de categoria com "Vagas" ligado não pode deixar a lista vazia sem chip aceso. */
  protected readonly activeFilter = computed<JogoFilter>(() => (this.filters().some((f) => f.id === this.filter()) ? this.filter() : 'all'));

  protected readonly filterCounts = computed<Record<JogoFilter, number>>(() => {
    const counts: Record<JogoFilter, number> = { all: 0, in_progress: 0, scheduled: 0, slot: 0, completed: 0 };
    for (const j of this.jogos()) {
      counts.all++;
      if (j.situation !== 'canceled') counts[j.situation]++;
    }
    return counts;
  });

  protected readonly visibleJogos = computed(() => {
    const f = this.activeFilter();
    return f === 'all' ? this.jogos() : this.jogos().filter((j) => j.situation === f);
  });

  protected readonly emptyLabel = computed(() => FILTERS.find((f) => f.id === this.activeFilter())!.empty);

  protected readonly jogos = computed(() => {
    const t = this.ctx.tournament();
    const categoryNameOf = new Map((t?.categories ?? []).map((c) => [c.id, c.name]));
    const genderOf = new Map((t?.categories ?? []).map((c) => [c.id, c.gender]));
    const showCategory = this.ctx.selectedCategoryId() === null;

    const rows = this.ctx.matchesFiltered();
    const shortNames = kobShortAthleteNames(rows);
    // Categoria do Rei/Rainha: a lista é a ordem do dia. As demais seguem pela numeração.
    const allKob = rows.length > 0 && rows.every((m) => m.kob);
    const ordered = allKob ? kobListOrder(rows) : [...rows].sort((a, b) => a.matchNumber - b.matchNumber);

    return ordered.map((match) => {
      const status = match.status;
      const roundLabel = match.round ?? '—';
      const catLabel = showCategory ? (categoryNameOf.get(match.categoryId ?? '') ?? 'Sem categoria') : null;
      const slot = isKobSlot(match) && status === 'scheduled';
      const gender = genderOf.get(match.categoryId ?? '');
      const meta = [roundLabel, kobSitsOutText(match, shortNames), catLabel].filter(Boolean).join(' · ');
      const played = kobScoreText(match);
      const score = played ?? (slot ? '' : 'Não jogado');
      const court = formatCourtLabel(match.court) || 'Sem quadra';
      return {
        match,
        time: match.scheduledAt ? spTimeLabel(match.scheduledAt) : '—',
        day: match.scheduledAt ? spDayLabel(match.scheduledAt) : '',
        status,
        slot,
        situation: slot ? ('slot' as const) : status,
        tone: slot ? ('yellow' as const) : JOGO_TONE[status],
        statusLabel: slot ? 'Vaga' : JOGO_LABEL[status],
        sideA: kobSideLabel(match, 'A', gender),
        sideB: kobSideLabel(match, 'B', gender),
        shortA: kobShortSideLabel(match, 'A', gender, shortNames),
        shortB: kobShortSideLabel(match, 'B', gender, shortNames),
        meta,
        score,
        hasScore: Boolean(played),
        // Placar do tablet sem a vírgula entre sets: são ~15px por set que voltam pro
        // confronto, e o hífen já separa os games.
        scoreTight: score.replace(/,\s*/g, ' '),
        court,
        // Coluna estreita do tablet: o cabeçalho já diz "Quadra", então a célula fica só com
        // o que distingue uma da outra ("Quadra 1" → "1"; "Central" segue "Central").
        courtShort: (match.court ?? '—').replace(/^quadra\s+/i, ''),
        info: `#${match.matchNumber} · ${meta} · ${court}`,
      };
    });
  });
}
