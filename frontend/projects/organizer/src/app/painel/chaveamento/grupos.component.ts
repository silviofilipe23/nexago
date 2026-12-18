import { ChangeDetectionStrategy, Component, computed, inject, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { buildGroupStandings, groupStandingColumns, type GroupStanding, type GroupStandingColumns, type TournamentMatch } from '../data/matches-repository';
import { spDayLabel, spTimeLabel } from '../data/schedule-format';
import { effectiveExtraQualifiers, effectiveOverallQualifiers, effectiveQualifiersPerGroup } from '../data/tournaments-repository';
import { extraQualifiersLabel } from '../data/groups-knockout-plan';
import { overallVagasLabel } from '../../publico/overlay/overlay-grupo';
import { OgCardComponent } from '../ui/card.component';
import { OgIconComponent } from '../ui/icon.component';
import { OgPageHeaderComponent } from '../ui/page-header.component';
import { ChaveamentoContextService } from './chaveamento-context.service';
import { countByFilter, emptyFilterMessage, isMatchScheduled, isMatchUpcoming, matchScoreLabel, matchesFilter, type GroupMatchFilter } from './grupos-match-filter';

interface GrupoReal {
  label: string;
  /** "Fase de grupos" — ou "16 melhores campanhas · Oitavas" no modo "melhores campanhas", ou
   *  "2 por grupo + 4 melhores 3ºs" no modo de vagas extras. */
  kicker: string;
  /** Quantas primeiras linhas ganham o destaque de classificada; 0 no modo "melhores campanhas";
   *  no de vagas extras, só os diretos (Q − 1) — a Q-ésima depende dos outros grupos. */
  qualifiers: number;
  standings: GroupStanding[];
  columns: GroupStandingColumns;
  matches: TournamentMatch[];
  /** `matches` depois do filtro do topo (Todos / Agendados / Sem horário). */
  visibleMatches: TournamentMatch[];
}

interface FilterOption {
  id: GroupMatchFilter;
  label: string;
  count: number;
}

/** Fase de grupos — jogos reais agrupados por pool + CLASSIFICAÇÃO ao vivo (V/D, saldo de
 *  sets, pontos feitos/tomados, saldo de pontos e pontos de classificação). Ordenação igual
 *  ao servidor (`group-standings.ts`): vitórias → (grupo de games: saldo de sets) → saldo de
 *  pontos/games → confronto direto (só entre empatados nos critérios anteriores). Os N primeiros (qualifiersPerGroup) ganham destaque —
 *  consistente com o crossover da geração de chave. No modo "melhores campanhas" a vaga sai da classificação geral, então
 *  não há destaque por grupo: um aviso no topo diz quantas campanhas avançam. */
@Component({
  selector: 'og-grupos',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [RouterLink, OgPageHeaderComponent, OgCardComponent, OgIconComponent],
  template: `
    <og-page-header title="Fase de grupos" [subtitle]="headerSubtitle()">
      @if (grupos().length > 0) {
        <div class="og-grupos-filter" role="tablist" aria-label="Filtrar confrontos">
          @for (f of filterOptions(); track f.id) {
            <button
              type="button"
              role="tab"
              [attr.data-filter]="f.id"
              [class.active]="filter() === f.id"
              [attr.aria-selected]="filter() === f.id"
              (click)="filter.set(f.id)"
            >
              {{ f.label }} ({{ f.count }})
            </button>
          }
        </div>
      }
      @if (seedsLink(); as link) {
        <a class="og-mini-btn og-mini-btn-primary" [routerLink]="link"><og-icon name="whistle" [size]="14" />Sortear grupos & gerar chave</a>
      }
    </og-page-header>

    <div class="og-content">
      @if (ctx.loadingTournaments() || ctx.loadingMatches()) {
        <div class="og-card" style="color:var(--nx-text-dim);font-family:var(--nx-font-ui);font-size:13px">Carregando jogos…</div>
      } @else if (ctx.tournaments().length > 0 && ctx.matches().length === 0) {
        <div class="og-card" style="color:var(--nx-text-dim);font-family:var(--nx-font-ui);font-size:13px">Chaves ainda não geradas</div>
      } @else if (grupos().length > 0) {
        @if (overallNote(); as note) {
          <p class="og-grupos-overall" data-testid="overall-note"><strong>{{ note }}</strong> — a vaga sai da classificação geral entre todos os grupos, não da colocação no grupo.</p>
        }
        <div class="og-grupos-grid">
          @for (g of grupos(); track g.label) {
            <og-card [kicker]="g.kicker" [title]="g.label" pad="0">
              @if (g.qualifiers > 0) {
                <span card-action class="og-grupos-badge" data-testid="qualifiers-badge">
                  <span class="dot" aria-hidden="true"></span>{{ qualifiersLabel(g.qualifiers) }}
                </span>
              }
              <div class="og-grupos-table">
              <div class="og-grupos-head">
                <span style="width:22px">#</span>
                <span style="flex:1">Dupla</span>
                <span class="num">V</span>
                <span class="num">D</span>
                <span class="num wide" title="Sets ganhos – sets perdidos">Sets</span>
                <span class="num" [title]="g.columns.madeTitle">{{ g.columns.made }}</span>
                <span class="num" [title]="g.columns.lostTitle">{{ g.columns.lost }}</span>
                <span class="num wide" [title]="g.columns.diffTitle">{{ g.columns.diff }}</span>
                <span class="num" title="Pontos de classificação (2 por vitória)">Pts</span>
              </div>
              @for (s of g.standings; track s.teamId; let i = $index) {
                <div class="og-grupos-row" [class.classified]="i < g.qualifiers">
                  <span class="og-grupos-pos" [class.top]="i < g.qualifiers">{{ i + 1 }}</span>
                  <span class="og-grupos-team-name" [title]="s.teamLabel">{{ s.teamLabel }}</span>
                  <span class="og-grupos-cell num">{{ s.wins }}</span>
                  <span class="og-grupos-cell num dim">{{ s.losses }}</span>
                  <span class="og-grupos-cell num wide dim">{{ s.setsWon }}-{{ s.setsLost }}</span>
                  <span class="og-grupos-cell num">{{ s.gamesWon }}</span>
                  <span class="og-grupos-cell num dim">{{ s.gamesLost }}</span>
                  <span class="og-grupos-cell num wide" [class.pos]="pointDiff(s) > 0" [class.neg]="pointDiff(s) < 0">{{ pointDiffLabel(s) }}</span>
                  <span class="og-grupos-cell num strong">{{ s.points }}</span>
                </div>
              }
              </div>
              <div class="og-grupos-subhead">
                <span>Confrontos · {{ matchesCountLabel(g.matches.length) }}</span>
                <span>Quando · Placar · Quadra</span>
              </div>
              <div class="og-grupos-matches">
                @for (m of g.visibleMatches; track m.id) {
                  <article class="og-grupos-match" [class.upcoming]="isUpcoming(m)" [attr.data-status]="isScheduled(m) ? 'scheduled' : 'pending'">
                    <div class="og-grupos-match-teams" [title]="m.team1Label + ' × ' + m.team2Label">
                      <span>{{ m.team1Label }}</span>
                      <span>{{ m.team2Label }}</span>
                    </div>
                    <div class="og-grupos-match-meta">
                      @if (m.scheduledAt) {
                        <span class="og-grupos-when">
                          <span class="time">{{ timeLabel(m.scheduledAt) }}</span>
                          <span class="day">{{ dayLabel(m.scheduledAt) }}</span>
                        </span>
                      } @else {
                        <span class="og-grupos-no-time">Sem horário</span>
                      }
                      @if (scoreLabel(m); as score) {
                        <span class="og-grupos-score">{{ score }}</span>
                      } @else {
                        <span class="og-grupos-chip">Não jogado</span>
                      }
                      @if (m.court) {
                        <span class="og-grupos-chip court">{{ m.court }}</span>
                      }
                    </div>
                  </article>
                } @empty {
                  <p class="og-grupos-empty">{{ emptyMessage() }}</p>
                }
              </div>
            </og-card>
          }
        </div>
      } @else {
        <div class="og-card" style="color:var(--nx-text-dim);font-family:var(--nx-font-ui);font-size:13px">Nenhum jogo de grupo nesta categoria</div>
      }
    </div>
  `,
  styles: `
    .og-grupos-overall {
      margin: 0 0 16px;
      font-family: var(--nx-font-ui);
      font-size: 12.5px;
      color: var(--nx-text-dim);
    }
    .og-grupos-overall strong {
      color: var(--nx-text);
      font-weight: 600;
    }
    /* Uma coluna: cada grupo ocupa a largura útil inteira — lado a lado espremia PF/PT
       e nomes longos; em operação de mesa o organizador lê um grupo por vez. */
    .og-grupos-grid {
      display: grid;
      grid-template-columns: 2fr 2fr;
      gap: 16px;
      align-items: start;
    }
    /* 20px é o recuo das listas do painel (og-table-head/og-table-body); aqui era 18px e
       ficava 2px fora do prumo do kicker/título do card. */
    .og-grupos-head,
    .og-grupos-subhead {
      display: flex;
      gap: 10px;
      padding: 12px 20px;
      border-bottom: 1px solid var(--nx-line);
      font-family: var(--nx-font-mono);
      font-size: 9px;
      font-weight: 600;
      letter-spacing: 0.12em;
      text-transform: uppercase;
      color: var(--nx-text-dim);
    }
    .og-grupos-subhead {
      justify-content: space-between;
      border-top: 1px solid var(--nx-line);
      background: var(--nx-surface-1);
    }
    /* Filtro dos confrontos — pílula segmentada no topo, ativo em laranja cheio. */
    .og-grupos-filter {
      display: inline-flex;
      gap: 4px;
      padding: 3px;
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-pill);
      background: var(--nx-surface-1);
    }
    .og-grupos-filter button {
      height: 28px;
      padding: 0 12px;
      border: 0;
      border-radius: var(--nx-r-pill);
      background: transparent;
      color: var(--nx-text-mute);
      font-family: var(--nx-font-ui);
      font-size: 12px;
      font-weight: 600;
      white-space: nowrap;
      cursor: pointer;
      transition: background var(--nx-d-fast) var(--nx-ease-out), color var(--nx-d-fast) var(--nx-ease-out);
    }
    .og-grupos-filter button:hover {
      color: var(--nx-text);
    }
    .og-grupos-filter button.active {
      background: var(--nx-orange-500);
      color: var(--nx-text-on-orange);
    }
    .og-grupos-filter button:focus-visible {
      outline: 2px solid var(--nx-orange-500);
      outline-offset: 1px;
    }
    .og-grupos-badge {
      display: inline-flex;
      align-items: center;
      gap: 6px;
      flex: none;
      padding: 4px 12px;
      border-radius: var(--nx-r-pill);
      background: rgba(43, 209, 126, 0.14);
      color: var(--nx-win);
      font-family: var(--nx-font-ui);
      font-size: 11px;
      font-weight: 600;
      white-space: nowrap;
    }
    .og-grupos-badge .dot {
      width: 6px;
      height: 6px;
      border-radius: 50%;
      background: var(--nx-win);
    }
    /* Confrontos em cartões: duplas empilhadas à esquerda, quando/placar/quadra à direita. */
    .og-grupos-matches {
      display: flex;
      flex-direction: column;
      gap: 8px;
      padding: 16px;
    }
    .og-grupos-match {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 12px;
      padding: 12px 16px;
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-2);
      background: var(--nx-surface-1);
    }
    .og-grupos-match.upcoming {
      border-color: var(--nx-orange-500);
    }
    .og-grupos-match-teams {
      display: flex;
      flex-direction: column;
      gap: 4px;
      min-width: 0;
      font-family: var(--nx-font-display);
      font-weight: 500;
      font-size: 13px;
      color: var(--nx-text);
    }
    .og-grupos-match-teams span {
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }
    .og-grupos-match-meta {
      display: flex;
      align-items: center;
      gap: 12px;
      flex: none;
    }
    .og-grupos-no-time {
      font-family: var(--nx-font-ui);
      font-size: 11px;
      font-weight: 600;
      color: var(--nx-text-dim);
    }
    .og-grupos-score {
      padding: 3px 10px;
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-2);
      background: var(--nx-surface-2);
      font-family: var(--nx-font-mono);
      font-size: 12px;
      font-weight: 600;
      color: var(--nx-text);
      white-space: nowrap;
    }
    .og-grupos-chip {
      padding: 3px 10px;
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-pill);
      background: var(--nx-surface-0);
      font-family: var(--nx-font-ui);
      font-size: 11px;
      font-weight: 600;
      color: var(--nx-text-dim);
      white-space: nowrap;
    }
    .og-grupos-chip.court {
      color: var(--nx-orange-400);
    }
    /* Abaixo do desktop um grupo por linha; no celular o quando/placar/quadra desce
       para baixo das duplas em vez de espremer os nomes. */
    @media (max-width: 1023px) {
      .og-grupos-grid {
        grid-template-columns: 1fr;
      }
    }
    @media (max-width: 599px) {
      .og-grupos-match {
        flex-direction: column;
        align-items: stretch;
        gap: 10px;
      }
      .og-grupos-match-meta {
        justify-content: flex-end;
      }
    }
    /* Classificação rola na horizontal no celular em vez de sumir com o nome da dupla. */
    .og-grupos-table {
      overflow-x: auto;
    }
    .og-grupos-table > div {
      min-width: 440px;
    }
    .og-grupos-empty {
      margin: 0;
      padding: 20px 0;
      text-align: center;
      font-family: var(--nx-font-ui);
      font-size: 13px;
      color: var(--nx-text-dim);
    }
    .og-grupos-head .num,
    .og-grupos-cell.num {
      width: 26px;
      text-align: center;
    }
    .og-grupos-head .num.wide,
    .og-grupos-cell.num.wide {
      width: 44px;
    }
    .og-grupos-row {
      display: flex;
      align-items: center;
      gap: 10px;
      padding: 10px 20px;
      border-bottom: 1px solid var(--nx-line);
    }
    .og-grupos-row:last-child {
      border-bottom: none;
    }
    .og-grupos-row.classified {
      background: rgba(43, 209, 126, 0.05);
    }
    .og-grupos-pos {
      width: 22px;
      height: 22px;
      border-radius: 7px;
      flex: none;
      display: grid;
      place-items: center;
      background: var(--nx-surface-1);
      font-family: var(--nx-font-mono);
      font-weight: 700;
      font-size: 10.5px;
      color: var(--nx-text-dim);
    }
    .og-grupos-pos.top {
      background: rgba(43, 209, 126, 0.18);
      color: var(--nx-win);
    }
    .og-grupos-team-name {
      flex: 1;
      min-width: 0;
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 13px;
      color: var(--nx-text);
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }
    .og-grupos-cell {
      font-family: var(--nx-font-mono);
      font-size: 11.5px;
      color: var(--nx-text);
      flex: none;
    }
    .og-grupos-cell.dim {
      color: var(--nx-text-dim);
    }
    .og-grupos-cell.strong {
      font-weight: 700;
    }
    .og-grupos-cell.pos {
      color: var(--nx-win);
      font-weight: 700;
    }
    .og-grupos-cell.neg {
      color: var(--nx-live);
      font-weight: 700;
    }
    .og-grupos-when {
      flex: none;
      display: flex;
      flex-direction: column;
      align-items: flex-end;
      gap: 2px;
    }
    .og-grupos-when .time {
      font-family: var(--nx-font-mono);
      font-weight: 700;
      font-size: 13px;
      color: var(--nx-text);
    }
    .og-grupos-when .day {
      font-family: var(--nx-font-ui);
      font-size: 11px;
      font-weight: 600;
      color: var(--nx-text-dim);
      white-space: nowrap;
    }
  `,
})
export class GruposComponent {
  protected readonly ctx = inject(ChaveamentoContextService);
  protected readonly timeLabel = spTimeLabel;
  protected readonly dayLabel = spDayLabel;
  protected readonly isScheduled = isMatchScheduled;
  protected readonly isUpcoming = isMatchUpcoming;
  protected readonly scoreLabel = matchScoreLabel;

  protected readonly filter = signal<GroupMatchFilter>('all');
  protected readonly emptyMessage = computed(() => emptyFilterMessage(this.filter()));

  protected qualifiersLabel(n: number): string {
    return n === 1 ? 'Top 1 classifica' : `Top ${n} classificam`;
  }

  protected matchesCountLabel(n: number): string {
    return n === 1 ? '1 partida' : `${n} partidas`;
  }

  /** Saldo de pontos (gamesWon − gamesLost) — 2º critério da classificação (após vitórias). */
  protected pointDiff(s: GroupStanding): number {
    return s.gamesWon - s.gamesLost;
  }

  protected pointDiffLabel(s: GroupStanding): string {
    const d = this.pointDiff(s);
    if (d > 0) return `+${d}`;
    return `${d}`;
  }

  protected readonly headerSubtitle = computed(() => {
    const t = this.ctx.tournament();
    if (!t) return '';
    const cat = this.ctx.categoryName();
    return cat ? `${t.name} · categoria ${cat}` : t.name;
  });

  /** Link pro fluxo real de sorteio/geração — só com torneio + categoria selecionados e
   *  enquanto a chave AINDA NÃO existe (categoria sem jogos); depois de gerada, some. */
  protected readonly seedsLink = computed<string[] | null>(() => {
    const tid = this.ctx.selectedTournamentId();
    const cid = this.ctx.selectedCategoryId();
    if (!tid || !cid) return null;
    if (this.ctx.matchesFiltered().length > 0) return null;
    return ['/painel/eventos', tid, 'categorias', cid, 'seeds'];
  });

  private readonly selectedCategory = computed(() => {
    const catId = this.ctx.selectedCategoryId();
    return catId ? (this.ctx.tournament()?.categories.find((c) => c.id === catId) ?? null) : null;
  });

  /** "16 melhores campanhas · Oitavas" — só com uma categoria selecionada e no modo "melhores
   *  campanhas". Com "todas as categorias" o aviso vai no kicker de cada grupo. */
  protected readonly overallNote = computed(() => {
    const category = this.selectedCategory();
    const overall = category ? effectiveOverallQualifiers(category) : 0;
    return overall > 0 ? overallVagasLabel(overall) : null;
  });

  /** Quantos classificam por grupo — o valor com que a chave foi gerada, senão o da categoria
   *  (default 2, igual ao servidor). Com "todas as categorias" selecionadas usa o default. */
  protected readonly qualifiersPerGroup = computed(() => {
    const category = this.selectedCategory();
    return category ? effectiveQualifiersPerGroup(category) : 2;
  });

  private readonly groupMatches = computed(() => this.ctx.matchesFiltered().filter((m) => m.round?.startsWith('Grupo ')));

  protected readonly filterOptions = computed<FilterOption[]>(() => {
    const counts = countByFilter(this.groupMatches());
    return [
      { id: 'all', label: 'Todos', count: counts.all },
      { id: 'scheduled', label: 'Agendados', count: counts.scheduled },
      { id: 'pending', label: 'Sem horário', count: counts.pending },
    ];
  });

  protected readonly grupos = computed<GrupoReal[]>(() => {
    const groupMatches = this.groupMatches();
    const filter = this.filter();
    // Agrupa por categoria + pool: "Grupo A" existe em TODA categoria, então com "todas as
    // categorias" selecionadas os pools homônimos não podem se fundir numa tabela só.
    const categories = this.ctx.tournament()?.categories ?? [];
    const categoryNameOf = new Map(categories.map((c) => [c.id, c.name]));
    // Modo "melhores campanhas" é por categoria: com "todas as categorias" na tela, cada grupo
    // segue o modo da SUA categoria — sem corte por grupo onde a vaga sai da classificação geral.
    const overallOf = new Map(categories.map((c) => [c.id, effectiveOverallQualifiers(c)]));
    // Vagas extras também são por categoria; a colocação delas (Q) é a da própria categoria.
    const extraOf = new Map(categories.map((c) => [c.id, { extra: effectiveExtraQualifiers(c), place: effectiveQualifiersPerGroup(c) }]));
    const qualifiersPerGroup = this.qualifiersPerGroup();
    const showCategory = this.ctx.selectedCategoryId() === null;
    const byKey = new Map<string, { label: string; overall: number; extra: { extra: number; place: number } | null; matches: TournamentMatch[] }>();
    for (const m of groupMatches) {
      const key = `${m.categoryId ?? ''}:${m.round!}`;
      const catPrefix = showCategory ? `${categoryNameOf.get(m.categoryId ?? '') ?? 'Sem categoria'} · ` : '';
      const entry = byKey.get(key) ?? {
        label: `${catPrefix}${m.round!}`,
        overall: overallOf.get(m.categoryId ?? '') ?? 0,
        extra: extraOf.get(m.categoryId ?? '') ?? null,
        matches: [],
      };
      entry.matches.push(m);
      byKey.set(key, entry);
    }
    return [...byKey.values()]
      .sort((a, b) => a.label.localeCompare(b.label))
      .map(({ label, overall, extra, matches }) => {
        const sorted = [...matches].sort((a, b) => a.matchNumber - b.matchNumber);
        return {
        label,
        kicker: overall > 0 ? overallVagasLabel(overall) : extra && extra.extra > 0 ? extraQualifiersLabel(extra.place, extra.extra) : 'Fase de grupos',
        qualifiers: overall > 0 ? 0 : extra && extra.extra > 0 ? extra.place - 1 : qualifiersPerGroup,
        standings: buildGroupStandings(matches),
        columns: groupStandingColumns(matches),
        matches: sorted,
        visibleMatches: sorted.filter((m) => matchesFilter(m, filter)),
        };
      });
  });
}
