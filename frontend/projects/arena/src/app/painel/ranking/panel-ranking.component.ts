import { ChangeDetectionStrategy, Component, DestroyRef, computed, effect, inject, signal } from '@angular/core';
import type { Unsubscribe } from 'firebase/firestore';
import { watchBookingsForArena } from '../bookings/bookings-repository';
import { ArenaContextService } from '../data/arena-context.service';
import { arenaFirestore } from '../data/firestore';
import { AvatarComponent } from '../ui/avatar.component';
import { IconComponent } from '../ui/icon.component';
import { PageHeaderComponent } from '../ui/page-header.component';
import { PanelShellComponent } from '../ui/panel-shell.component';
import type { RankedClient } from './ranked-client.model';
import { fetchRankedClients } from './ranked-clients-repository';
import { RankingClientDrawerComponent } from './ranking-client-drawer.component';
import { formatBRL } from './ranking-format';
import { RankingPodiumComponent } from './ranking-podium.component';
import { RANKING_SORT_KICKER, RANKING_SORT_LABEL, buildRankingRows, filterAndSortRows, type RankingSort } from './ranking-view';

const SORTS: RankingSort[] = ['score', 'spend', 'name'];

/** Tela Ranking de clientes do painel: pódio + tabela real, derivados de `arenaBookings`
 *  (`ranked-clients-repository.ts`). Sem "VIP" marcável nem "Mensagem" — nenhum dos dois tem
 *  lastro no schema (ver comentário no repositório).
 *  Layout (dez/2026): pódio em cards (líder no meio, em destaque), tabela com busca,
 *  ordenação em pílulas e barra de pontuação com o percentual. */
@Component({
  selector: 'ar-panel-ranking',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [PanelShellComponent, PageHeaderComponent, AvatarComponent, IconComponent, RankingPodiumComponent, RankingClientDrawerComponent],
  template: `
    <ar-panel-shell>
      <ar-page-header size="lg" title="Ranking de clientes" [subtitle]="arenaName() + ' · frequência de jogos + gasto total'">
        @if (clients().length > 0) {
          <span class="header-pill">
            <ar-icon name="users" [size]="14" />
            {{ rankedLabel() }}
          </span>
        }
      </ar-page-header>

      <div class="body">
        <div class="content">
          @if (arenaNotFound()) {
            <p class="state-text">Nenhuma arena vinculada à sua conta ainda.</p>
          } @else if (arenaLoading() || loading()) {
            <p class="state-text">Carregando ranking…</p>
          } @else if (clients().length === 0) {
            <div class="empty card">
              <div class="empty-icon"><ar-icon name="trophy" [size]="20" /></div>
              <p class="empty-title">Ainda não há ranking</p>
              <p class="empty-sub">O ranking aparece com as primeiras reservas da arena.</p>
            </div>
          } @else {
            <ar-ranking-podium [top]="clients().slice(0, 3)" [total]="clients().length" (select)="select($event)" />

            <section class="card table-card" aria-label="Todos os clientes">
              <div class="table-top">
                <div class="titles">
                  <span class="kicker">{{ sortKicker[sort()] }}</span>
                  <h2>Todos os clientes</h2>
                </div>
                <div class="controls">
                  <label class="search">
                    <ar-icon name="search" [size]="16" />
                    <input
                      type="search"
                      placeholder="Buscar cliente…"
                      aria-label="Buscar cliente"
                      [value]="query()"
                      (input)="query.set($any($event.target).value)"
                    />
                  </label>
                  <div class="sort-tabs" role="tablist" aria-label="Ordenação">
                    @for (s of sorts; track s) {
                      <button
                        type="button"
                        role="tab"
                        class="sort-tab"
                        [class.active]="sort() === s"
                        [attr.aria-selected]="sort() === s"
                        (click)="sort.set(s)"
                      >
                        {{ sortLabel[s] }}
                      </button>
                    }
                  </div>
                </div>
              </div>

              <div class="cols-head" aria-hidden="true">
                <span>#</span>
                <span>Cliente</span>
                <span class="right">Jogos</span>
                <span class="right">Gasto total</span>
                <span>Pontuação</span>
              </div>

              @if (visibleRows().length === 0) {
                <p class="no-match">Nenhum cliente encontrado para “{{ query().trim() }}”.</p>
              } @else {
                <div class="rows">
                  @for (row of visibleRows(); track row.client.id) {
                    <div class="row" role="button" tabindex="0" (click)="select(row.client.id)" (keydown.enter)="select(row.client.id)">
                      <span class="rank" [class.lead]="row.rank === 1" [class.top]="row.rank <= 3">{{ row.rank }}</span>
                      <span class="client">
                        <ar-avatar
                          [class.lead-avatar]="row.rank === 1"
                          [name]="row.client.name"
                          [photoUrl]="row.client.photoUrl"
                          [size]="36"
                          zoomable
                          personRole="Cliente"
                          [meta]="'#' + row.rank + ' no ranking'"
                        />
                        <span class="client-name">{{ row.client.name }}</span>
                      </span>
                      <span class="games num right"><span class="cell-label">Jogos</span>{{ row.client.games }}</span>
                      <span class="spend num right"><span class="cell-label">Gasto total</span>{{ formatBRL(row.client.spend) }}</span>
                      <span class="score">
                        <span class="track"><span class="fill" [style.width.%]="row.score"></span></span>
                        <span class="pct num">{{ row.score }}%</span>
                      </span>
                    </div>
                  }
                </div>
              }
            </section>
          }
        </div>
      </div>

      @if (selectedClient(); as c) {
        <ar-ranking-client-drawer [client]="c" [arenaName]="arenaName()" (close)="select(null)" />
      }
    </ar-panel-shell>
  `,
  styles: `
    @use 'breakpoints' as ar;

    :host {
      --rk-cols: 40px minmax(0, 2fr) 96px 140px minmax(200px, 1.4fr);
    }

    .header-pill {
      display: inline-flex;
      align-items: center;
      gap: 6px;
      padding: 6px 12px;
      border-radius: var(--nx-r-pill);
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line);
      font-size: 12px;
      font-weight: 600;
      line-height: 16px;
      font-variant-numeric: tabular-nums;
      color: var(--nx-text);
      white-space: nowrap;
    }

    .header-pill ar-icon {
      display: inline-flex;
      color: var(--nx-orange-500);
    }

    .body {
      flex: 1;
      min-height: 0;
      overflow: auto;
    }

    .content {
      padding: 24px;
      box-sizing: border-box;
      display: flex;
      flex-direction: column;
      gap: 24px;
    }

    .state-text {
      margin: 0;
      font-size: 13.5px;
      color: var(--nx-text-mute);
    }

    .card {
      background: var(--nx-surface-0);
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-4);
      overflow: hidden;
    }

    .table-top {
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      justify-content: space-between;
      gap: 12px 16px;
      padding: 16px 24px;
      border-bottom: 1px solid var(--nx-line);
    }

    .titles {
      display: flex;
      flex-direction: column;
      gap: 4px;
      min-width: 0;
    }

    .kicker,
    .cols-head span,
    .cell-label {
      font-family: var(--nx-font-mono);
      font-size: 11px;
      font-weight: 600;
      line-height: 14px;
      letter-spacing: 0.1em;
      text-transform: uppercase;
      color: var(--nx-text-dim);
    }

    h2 {
      margin: 0;
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 18px;
      line-height: 24px;
      color: var(--nx-text);
    }

    .controls {
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      gap: 12px;
    }

    .search {
      position: relative;
      display: flex;
      align-items: center;
      width: 256px;
      max-width: 100%;
      color: var(--nx-text-dim);
    }

    .search ar-icon {
      position: absolute;
      left: 12px;
      display: inline-flex;
      pointer-events: none;
    }

    .search input {
      width: 100%;
      height: 34px;
      box-sizing: border-box;
      padding: 0 12px 0 36px;
      border-radius: var(--nx-r-3);
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line);
      color: var(--nx-text);
      font-family: var(--nx-font-ui);
      font-size: 13px;
    }

    .search input::placeholder {
      color: var(--nx-text-dim);
    }

    .search input:focus {
      outline: none;
      border-color: var(--nx-orange-500);
      box-shadow: 0 0 0 1px var(--nx-orange-500);
    }

    .sort-tabs {
      display: inline-flex;
      align-items: center;
      gap: 4px;
      padding: 4px;
      border-radius: var(--nx-r-pill);
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line);
    }

    .sort-tab {
      padding: 4px 14px;
      min-height: 26px;
      border: none;
      border-radius: var(--nx-r-pill);
      background: transparent;
      font-family: var(--nx-font-display);
      font-size: 12px;
      font-weight: 600;
      color: var(--nx-text-mute);
      cursor: pointer;
      white-space: nowrap;
      transition:
        background var(--nx-d-fast) var(--nx-ease-out),
        color var(--nx-d-fast) var(--nx-ease-out);
    }

    .sort-tab:hover {
      color: var(--nx-text);
    }

    .sort-tab.active {
      background: var(--nx-orange-500);
      color: var(--nx-text-on-orange);
    }

    .sort-tab:focus-visible,
    .row:focus-visible {
      outline: 2px solid var(--nx-orange-500);
      outline-offset: -2px;
    }

    .cols-head,
    .row {
      display: grid;
      grid-template-columns: var(--rk-cols);
      column-gap: 16px;
      align-items: center;
      padding: 0 24px;
    }

    .cols-head {
      padding-top: 12px;
      padding-bottom: 12px;
      background: var(--nx-surface-1);
      border-bottom: 1px solid var(--nx-line);
    }

    .right {
      text-align: right;
    }

    .row {
      padding-top: 12px;
      padding-bottom: 12px;
      cursor: pointer;
      transition: background var(--nx-d-fast) var(--nx-ease-out);
    }

    .row + .row {
      border-top: 1px solid var(--nx-line);
    }

    .row:hover {
      background: var(--nx-surface-1);
    }

    .num {
      font-family: var(--nx-font-mono);
      font-size: 14px;
      font-weight: 500;
      line-height: 20px;
      font-variant-numeric: tabular-nums;
    }

    .rank {
      font-family: var(--nx-font-mono);
      font-size: 14px;
      font-weight: 500;
      font-variant-numeric: tabular-nums;
      color: var(--nx-text-dim);
    }

    .rank.top {
      color: var(--nx-text);
    }

    .rank.lead {
      color: var(--nx-orange-400);
    }

    .client {
      display: flex;
      align-items: center;
      gap: 12px;
      min-width: 0;
    }

    ar-avatar {
      border: 1px solid var(--nx-line);
    }

    ar-avatar.lead-avatar {
      border-color: var(--nx-orange-500);
      background: var(--nx-orange-500);
      color: var(--nx-text-on-orange);
    }

    .client-name {
      font-size: 14px;
      font-weight: 500;
      color: var(--nx-text);
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }

    .games {
      color: var(--nx-text-mute);
    }

    .spend {
      color: var(--nx-win);
    }

    .cell-label {
      display: none;
    }

    .score {
      display: flex;
      align-items: center;
      gap: 12px;
    }

    .track {
      flex: 1;
      height: 8px;
      border-radius: var(--nx-r-pill);
      background: var(--nx-surface-2);
      overflow: hidden;
    }

    .fill {
      display: block;
      height: 100%;
      border-radius: var(--nx-r-pill);
      background: var(--nx-orange-500);
    }

    .pct {
      width: 44px;
      text-align: right;
      color: var(--nx-text-mute);
    }

    .no-match {
      margin: 0;
      padding: 32px 24px;
      text-align: center;
      font-size: 14px;
      color: var(--nx-text-dim);
    }

    .empty {
      display: flex;
      flex-direction: column;
      align-items: center;
      gap: 8px;
      padding: 32px 24px;
      text-align: center;
    }

    .empty-icon {
      width: 44px;
      height: 44px;
      display: grid;
      place-items: center;
      border-radius: 50%;
      background: var(--nx-surface-1);
      color: var(--nx-text-dim);
    }

    .empty-title {
      margin: 0;
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 15px;
      color: var(--nx-text);
    }

    .empty-sub {
      margin: 0;
      font-size: 13px;
      color: var(--nx-text-dim);
    }

    @include ar.below(md) {
      :host {
        --rk-cols: 32px minmax(0, 2fr) 64px 112px minmax(120px, 1fr);
      }
    }

    /* Celular: 5 colunas não cabem. Posição à esquerda, cliente em cima, jogos e gasto
       embaixo, pontuação no fim. */
    @include ar.below(sm) {
      .content {
        padding: 16px var(--ar-pad-page-x) 24px;
        gap: 16px;
      }

      .table-top {
        padding: 14px var(--ar-pad-page-x);
      }

      .controls,
      .search {
        width: 100%;
      }

      .search input {
        height: 40px;
      }

      .sort-tabs {
        width: 100%;
        box-sizing: border-box;
      }

      .sort-tab {
        flex: 1;
        min-height: 36px;
        padding: 4px 8px;
      }

      .cols-head {
        display: none;
      }

      .row {
        grid-template-columns: 28px minmax(0, 1fr) auto;
        grid-template-areas:
          'rank client client'
          'rank games spend'
          'rank score score';
        gap: 8px 12px;
        padding: 12px var(--ar-pad-page-x);
      }

      .rank {
        grid-area: rank;
        align-self: start;
        padding-top: 8px;
      }

      .client {
        grid-area: client;
      }

      .games {
        grid-area: games;
        text-align: left;
      }

      .spend {
        grid-area: spend;
      }

      .score {
        grid-area: score;
      }

      .cell-label {
        display: block;
        font-size: 10px;
      }
    }
  `,
})
export class PanelRankingComponent {
  private readonly arenaContext = inject(ArenaContextService);
  private unsubscribe: Unsubscribe | null = null;

  protected readonly formatBRL = formatBRL;
  protected readonly sorts = SORTS;
  protected readonly sortLabel = RANKING_SORT_LABEL;
  protected readonly sortKicker = RANKING_SORT_KICKER;

  protected readonly arenaLoading = computed(() => this.arenaContext.loading());
  protected readonly arenaNotFound = computed(() => this.arenaContext.notFound());
  protected readonly arenaName = computed(() => this.arenaContext.arenaName() ?? 'Arena');

  protected readonly clients = signal<RankedClient[]>([]);
  protected readonly loading = signal(true);
  protected readonly selectedId = signal<string | null>(null);
  protected readonly query = signal('');
  protected readonly sort = signal<RankingSort>('score');

  private readonly rows = computed(() => buildRankingRows(this.clients()));
  protected readonly visibleRows = computed(() => filterAndSortRows(this.rows(), this.query(), this.sort()));
  protected readonly rankedLabel = computed(() => {
    const n = this.clients().length;
    return `${n} ${n === 1 ? 'cliente rankeado' : 'clientes rankeados'}`;
  });

  protected readonly selectedClient = computed(() => this.clients().find((c) => c.id === this.selectedId()) ?? null);

  constructor() {
    inject(DestroyRef).onDestroy(() => this.unsubscribe?.());
    effect(() => {
      const arenaId = this.arenaContext.arenaId();
      this.unsubscribe?.();
      this.unsubscribe = null;
      if (!arenaId) return;
      this.loading.set(true);
      const db = arenaFirestore();
      this.unsubscribe = watchBookingsForArena(db, arenaId, (bookings) => {
        void fetchRankedClients(db, bookings).then((clients) => {
          this.clients.set(clients);
          this.loading.set(false);
        });
      });
    });
  }

  protected select(id: string | null): void {
    this.selectedId.set(id);
  }
}
