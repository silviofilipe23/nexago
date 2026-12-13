import { ChangeDetectionStrategy, Component, computed, inject, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { IconComponent } from '../ui/icon.component';
import { PillComponent } from '../ui/pill.component';
import { PageHeaderComponent } from '../ui/page-header.component';
import { PanelCardComponent } from '../ui/panel-card.component';
import { PanelShellComponent } from '../ui/panel-shell.component';
import {
  ENTRY_MODE_LABELS,
  RAFFLE_PUBLIC_BASE,
  STATUS_LABELS,
  chancesCell,
  coverOf,
  filterRaffles,
  isNoSignupMode,
  formatDateTime,
  participantsCell,
  prizeSummary,
  statusCounts,
  type Raffle,
  type RaffleFilter,
} from './data/raffle';
import { raffleErrorMessage } from './data/raffle-error';
import { RafflesRepository } from './data/raffles.repository';
import { RaffleStatusPillComponent, RaffleThumbComponent } from './ui/raffle-badges.component';

type LoadState = 'loading' | 'ok' | 'error';

const FILTERS: readonly { id: RaffleFilter; label: string }[] = [
  { id: 'all', label: 'Todos' },
  { id: 'draft', label: STATUS_LABELS.draft },
  { id: 'open', label: STATUS_LABELS.open },
  { id: 'closed', label: STATUS_LABELS.closed },
  { id: 'drawn', label: STATUS_LABELS.drawn },
  { id: 'cancelled', label: STATUS_LABELS.cancelled },
];

/** Sorteios nexaGO para atletas: todos os sorteios da plataforma, filtráveis por situação. */
@Component({
  selector: 'bo-panel-sorteios',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [
    RouterLink,
    PanelShellComponent,
    PageHeaderComponent,
    PanelCardComponent,
    IconComponent,
    PillComponent,
    RaffleThumbComponent,
    RaffleStatusPillComponent,
  ],
  template: `
    <bo-panel-shell>
      <bo-page-header title="Sorteios para atletas" subtitle="Engajamento › Sorteios">
        <a class="bo-mini-btn bo-mini-btn-primary" routerLink="/painel/sorteios/novo">
          <bo-icon name="plus" [size]="13" />
          Novo sorteio
        </a>
      </bo-page-header>

      <div class="body">
        <div class="chips" role="tablist" aria-label="Situação">
          @for (f of filters; track f.id) {
            <button
              type="button"
              role="tab"
              class="bo-chip"
              [class.active]="filter() === f.id"
              [attr.aria-selected]="filter() === f.id"
              (click)="filter.set(f.id)"
            >
              {{ f.label }} · {{ counts()[f.id] }}
            </button>
          }
        </div>

        <bo-panel-card pad="sm">
          @switch (state()) {
            @case ('loading') {
              @for (slot of [0, 1, 2]; track slot) {
                <div class="skeleton-row"></div>
              }
            }
            @case ('error') {
              <div class="bo-alert" role="alert">
                <bo-icon name="alert" [size]="16" />
                <span>{{ errorMessage() }}</span>
              </div>
              <button type="button" class="bo-mini-btn retry" (click)="load()">Tentar de novo</button>
            }
            @default {
              @if (rows().length === 0) {
                <div class="empty">
                  <bo-icon name="gift" [size]="20" />
                  @if (raffles().length === 0) {
                    <p>Nenhum sorteio ainda</p>
                    <a class="bo-mini-btn bo-mini-btn-primary" routerLink="/painel/sorteios/novo">Criar o primeiro</a>
                  } @else {
                    <p>Nenhum sorteio nesta situação</p>
                    <button type="button" class="bo-mini-btn" (click)="filter.set('all')">Ver todos</button>
                  }
                </div>
              } @else {
                <div class="table-wrap">
                  <table>
                    <thead>
                      <tr>
                        <th scope="col">Sorteio</th>
                        <th scope="col">Situação</th>
                        <th scope="col">Prêmios</th>
                        <th scope="col" class="num">Participantes</th>
                        <th scope="col" class="num">Chances</th>
                        <th scope="col">Inscrições até</th>
                        <th scope="col"><span class="sr-only">Ações</span></th>
                      </tr>
                    </thead>
                    <tbody>
                      @for (r of rows(); track r.id) {
                        <tr>
                          <td>
                            <div class="raffle">
                              <bo-raffle-thumb [url]="cover(r)" />
                              <div class="raffle-text">
                                <a class="title" [routerLink]="['/painel/sorteios', r.id]">{{ r.title || 'Sem título' }}</a>
                                <span class="meta">
                                  <bo-pill [tone]="r.entryMode === 'signup' ? 'dim' : 'orange'">{{ modeLabel(r) }}</bo-pill>
                                  {{ meta(r) }}
                                </span>
                              </div>
                            </div>
                          </td>
                          <td><bo-raffle-status-pill [status]="r.status" /></td>
                          <td class="prizes">{{ prizes(r) }}</td>
                          <td class="num">{{ participants(r) }}</td>
                          <td class="num">{{ chances(r) }}</td>
                          <td class="date">{{ date(r.closesAtMs) }}</td>
                          <td class="actions">
                            @if (r.status === 'draft') {
                              <a class="link" [routerLink]="['/painel/sorteios', r.id]">Editar</a>
                            } @else {
                              <a class="link" [routerLink]="['/painel/sorteios', r.id, 'console']">{{ actionLabel(r) }}</a>
                            }
                          </td>
                        </tr>
                      }
                    </tbody>
                  </table>
                </div>
              }
            }
          }
        </bo-panel-card>

        <p class="note">
          <bo-icon name="alert" [size]="14" />
          Cada sorteio tem um link próprio, <strong>{{ publicBase }}/…</strong>, que abre sem login, mostra os prêmios
          e os requisitos e leva para o cadastro.
        </p>
      </div>
    </bo-panel-shell>
  `,
  styles: `
    .body { padding: 24px 32px 40px; display: flex; flex-direction: column; gap: 16px; min-width: 0; }
    @media (max-width: 760px) { .body { padding: 16px; } }
    .chips { display: flex; flex-wrap: wrap; gap: 8px; }
    .bo-mini-btn { text-decoration: none; }

    .table-wrap { overflow-x: auto; margin: -16px; }
    table { width: 100%; min-width: 860px; border-collapse: collapse; }
    th { text-align: left; padding: 12px 10px 8px; font-family: var(--nx-font-mono); font-size: 9.5px; font-weight: 600; letter-spacing: 0.14em; text-transform: uppercase; color: var(--nx-text-dim); }
    th:first-child, td:first-child { padding-left: 16px; }
    th:last-child, td:last-child { padding-right: 16px; }
    td { padding: 12px 10px; border-top: 1px solid var(--nx-line); vertical-align: middle; font-size: 13px; }
    tbody tr:hover { background: rgba(255, 255, 255, 0.02); }
    .raffle { display: flex; align-items: center; gap: 12px; min-width: 260px; }
    .raffle-text { display: flex; flex-direction: column; gap: 3px; min-width: 0; }
    .title { color: var(--nx-text); text-decoration: none; font-family: var(--nx-font-display); font-weight: 700; font-size: 14px; line-height: 1.3; }
    .title:hover { color: var(--nx-orange-400); }
    .meta { display: inline-flex; flex-wrap: wrap; align-items: center; gap: 6px; font-size: 12px; color: var(--nx-text-dim); }
    .prizes { color: var(--nx-text-mute); }
    .num { text-align: right; font-family: var(--nx-font-mono); }
    .date { font-family: var(--nx-font-mono); font-size: 12px; color: var(--nx-text-mute); white-space: nowrap; }
    .actions { text-align: right; white-space: nowrap; }
    .link { color: var(--nx-orange-400); text-decoration: none; font-family: var(--nx-font-display); font-weight: 600; font-size: 12.5px; }
    .link:hover { color: var(--nx-orange-500); }
    .sr-only { position: absolute; width: 1px; height: 1px; overflow: hidden; clip: rect(0 0 0 0); }

    .skeleton-row { height: 56px; margin-top: 8px; border-radius: var(--nx-r-2); background: var(--nx-surface-1); opacity: 0.6; }
    .retry { margin-top: 10px; }
    .empty { display: flex; flex-direction: column; align-items: center; gap: 8px; padding: 40px 16px; color: var(--nx-text-dim); text-align: center; }
    .empty p { margin: 0; font-size: 13px; color: var(--nx-text); }
    .note { display: flex; align-items: center; gap: 10px; margin: 0; font-size: 12.5px; color: var(--nx-text-dim); }
    .note strong { color: var(--nx-text-mute); font-family: var(--nx-font-mono); font-weight: 500; }
  `,
})
export class PanelSorteiosComponent {
  private readonly repository = inject(RafflesRepository);

  protected readonly filters = FILTERS;
  protected readonly publicBase = RAFFLE_PUBLIC_BASE.replace('https://', '');
  protected readonly state = signal<LoadState>('loading');
  protected readonly errorMessage = signal('');
  protected readonly raffles = signal<Raffle[]>([]);
  protected readonly filter = signal<RaffleFilter>('all');
  protected readonly counts = computed(() => statusCounts(this.raffles()));
  protected readonly rows = computed(() => filterRaffles(this.raffles(), this.filter()));

  constructor() {
    void this.load();
  }

  async load(): Promise<void> {
    this.state.set('loading');
    try {
      this.raffles.set(await this.repository.list());
      this.state.set('ok');
    } catch (error) {
      this.errorMessage.set(`Não foi possível carregar os sorteios. ${raffleErrorMessage(error)}`);
      this.state.set('error');
    }
  }

  protected cover(r: Raffle): string | null {
    return coverOf(r);
  }

  protected prizes(r: Raffle): string {
    return prizeSummary(r.prizes);
  }

  protected meta(r: Raffle): string {
    const n = r.requirements.length;
    const reqs = n === 0 ? 'sem requisitos' : `${n} ${n === 1 ? 'requisito' : 'requisitos'}`;
    if (isNoSignupMode(r.entryMode)) return reqs;
    return `${reqs} · ${r.referral.enabled ? 'indicação ligada' : 'sem indicação'}`;
  }

  protected modeLabel(r: Raffle): string {
    return ENTRY_MODE_LABELS[r.entryMode];
  }

  protected participants(r: Raffle): string {
    return participantsCell(r);
  }

  protected chances(r: Raffle): string {
    return chancesCell(r);
  }

  protected date(ms: number | null): string {
    return formatDateTime(ms);
  }

  protected actionLabel(r: Raffle): string {
    if (r.status === 'closed') return 'Sortear';
    if (r.status === 'drawn') return 'Resultado';
    return 'Abrir console';
  }
}
