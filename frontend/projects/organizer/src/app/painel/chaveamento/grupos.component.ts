import { ChangeDetectionStrategy, Component, computed, inject } from '@angular/core';
import { RouterLink } from '@angular/router';
import { truncateName } from '../data/mock-data';
import { buildGroupStandings, groupStandingColumns, type GroupStanding, type GroupStandingColumns, type TournamentMatch } from '../data/matches-repository';
import { spDayLabel, spTimeLabel } from '../data/schedule-format';
import { effectiveExtraQualifiers, effectiveOverallQualifiers, effectiveQualifiersPerGroup } from '../data/tournaments-repository';
import { extraQualifiersLabel } from '../data/groups-knockout-plan';
import { overallVagasLabel } from '../../publico/overlay/overlay-grupo';
import { OgCardComponent } from '../ui/card.component';
import { OgIconComponent } from '../ui/icon.component';
import { OgPageHeaderComponent } from '../ui/page-header.component';
import { ChaveamentoContextService } from './chaveamento-context.service';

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
                  <span class="og-grupos-team-name" [title]="s.teamLabel">{{ truncate(s.teamLabel) }}</span>
                  <span class="og-grupos-cell num">{{ s.wins }}</span>
                  <span class="og-grupos-cell num dim">{{ s.losses }}</span>
                  <span class="og-grupos-cell num wide dim">{{ s.setsWon }}-{{ s.setsLost }}</span>
                  <span class="og-grupos-cell num">{{ s.gamesWon }}</span>
                  <span class="og-grupos-cell num dim">{{ s.gamesLost }}</span>
                  <span class="og-grupos-cell num wide" [class.pos]="pointDiff(s) > 0" [class.neg]="pointDiff(s) < 0">{{ pointDiffLabel(s) }}</span>
                  <span class="og-grupos-cell num strong">{{ s.points }}</span>
                </div>
              }
              <div class="og-grupos-subhead">
                <span style="flex:1">Confronto</span>
                <span style="width:74px">Quando</span>
                <span style="width:70px;text-align:center">Placar</span>
                <span style="width:70px">Quadra</span>
              </div>
              @for (m of g.matches; track m.id) {
                <div class="og-grupos-row">
                  <span class="og-grupos-teams" [title]="m.team1Label + ' × ' + m.team2Label">{{ truncate(m.team1Label, 18) }} <em>×</em> {{ truncate(m.team2Label, 18) }}</span>
                  <span class="og-grupos-when" style="width:74px">
                    @if (m.scheduledAt) {
                      <span class="time">{{ timeLabel(m.scheduledAt) }}</span>
                      <span class="day">{{ dayLabel(m.scheduledAt) }}</span>
                    } @else {
                      <span class="day">Sem horário</span>
                    }
                  </span>
                  <span class="og-grupos-cell" style="width:70px;text-align:center">{{ m.score ?? 'Não jogado' }}</span>
                  <span class="og-grupos-cell dim" style="width:70px">{{ m.court ?? '—' }}</span>
                </div>
              }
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
      border-top: 1px solid var(--nx-line);
      background: var(--nx-surface-1);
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
      font-size: 12.5px;
      color: var(--nx-text);
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }
    .og-grupos-teams {
      flex: 1;
      font-family: var(--nx-font-display);
      font-weight: 500;
      font-size: 12.5px;
      color: var(--nx-text);
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }
    .og-grupos-teams em {
      font-style: normal;
      color: var(--nx-text-dim);
      margin: 0 3px;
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
      gap: 1px;
    }
    .og-grupos-when .time {
      font-family: var(--nx-font-mono);
      font-weight: 700;
      font-size: 11.5px;
      color: var(--nx-text);
    }
    .og-grupos-when .day {
      font-family: var(--nx-font-mono);
      font-size: 9.5px;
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
  protected readonly truncate = truncateName;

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

  protected readonly grupos = computed<GrupoReal[]>(() => {
    const groupMatches = this.ctx.matchesFiltered().filter((m) => m.round?.startsWith('Grupo '));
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
      .map(({ label, overall, extra, matches }) => ({
        label,
        kicker: overall > 0 ? overallVagasLabel(overall) : extra && extra.extra > 0 ? extraQualifiersLabel(extra.place, extra.extra) : 'Fase de grupos',
        qualifiers: overall > 0 ? 0 : extra && extra.extra > 0 ? extra.place - 1 : qualifiersPerGroup,
        standings: buildGroupStandings(matches),
        columns: groupStandingColumns(matches),
        matches: [...matches].sort((a, b) => a.matchNumber - b.matchNumber),
      }));
  });
}
