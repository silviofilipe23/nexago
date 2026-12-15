import { ChangeDetectionStrategy, Component, computed, inject, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { AuthService } from '../../auth/auth.service';
import type { League } from '@nexago/leagues';
import { listMyLeagues } from '../data/leagues-repository';
import { listInscriptions } from '../data/inscriptions-repository';
import { listMatches, resolveCourtNames, type TournamentMatch } from '../data/matches-repository';
import type { OrganizerTournament, OrganizerTournamentStatus } from '../data/tournament.model';
import { listMyTournaments } from '../data/tournaments-repository';
import { loadWalletView } from '../data/wallet-repository';
import { sumWalletRows } from '../data/wallet-view';
import { OgCardComponent } from '../ui/card.component';
import { OgIconComponent } from '../ui/icon.component';
import { OgPageHeaderComponent } from '../ui/page-header.component';
import { OgPillComponent } from '../ui/pill.component';

interface UpcomingMatchRow {
  id: string;
  time: string;
  partida: string;
  evento: string;
  quadra: string;
}

/** Torneios com um destes status contam como "evento ativo" no card do topo. */
const ACTIVE_STATUSES: readonly OrganizerTournamentStatus[] = ['inscricoes', 'encerradas', 'andamento'];
/** Teto de torneios ativos consultados em paralelo pra somar inscritos e buscar jogos — evita explodir em N+1. */
const MAX_ACTIVE_FOR_INSCRITOS = 10;
/** Quantos torneios ativos aparecem na lista "Meus eventos" — sempre um subconjunto do teto acima. */
const RECENT_LIMIT = 5;
/** Quantas partidas futuras aparecem no card "Próximos jogos". */
const PROXIMOS_JOGOS_LIMIT = 5;
const WEEK_MS = 7 * 24 * 60 * 60 * 1000;

const BRL = new Intl.NumberFormat('pt-BR', { style: 'currency', currency: 'BRL' });
const SHORT_DATE = new Intl.DateTimeFormat('pt-BR', { day: '2-digit', month: 'short' });
const TIME_FMT = new Intl.DateTimeFormat('pt-BR', { hour: '2-digit', minute: '2-digit' });
const SHORT_DATE_TIME_FMT = new Intl.DateTimeFormat('pt-BR', { day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit' });

function isSameDay(a: Date, b: Date): boolean {
  return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate();
}

/** "HH:mm" quando a partida é hoje; senão inclui a data curta, pra não parecer de hoje. */
function matchTimeLabel(scheduledAt: Date, now: Date): string {
  return isSameDay(scheduledAt, now) ? TIME_FMT.format(scheduledAt) : SHORT_DATE_TIME_FMT.format(scheduledAt);
}

/** "1 liga" / "3 ligas" — o número sempre acompanha a palavra. */
function plural(count: number, singular: string, pluralWord: string): string {
  return `${count} ${count === 1 ? singular : pluralWord}`;
}

const STATUS_LABEL: Record<OrganizerTournamentStatus, string> = {
  inscricoes: 'Inscrições abertas',
  encerradas: 'Inscrições encerradas',
  andamento: 'Em andamento',
  concluido: 'Concluído',
  cancelado: 'Cancelado',
};

const STATUS_TONE: Record<OrganizerTournamentStatus, 'orange' | 'yellow' | 'green' | 'dim' | 'red'> = {
  inscricoes: 'orange',
  encerradas: 'yellow',
  andamento: 'green',
  concluido: 'dim',
  cancelado: 'red',
};

/** Dashboard geral: KPIs, torneios ativos e agenda/comunicação do organizador. */
@Component({
  selector: 'og-panel-inicio',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [RouterLink, OgPageHeaderComponent, OgCardComponent, OgIconComponent, OgPillComponent],
  template: `
    <og-page-header title="Início" subtitle="Visão geral dos seus torneios e ligas">
      <a class="og-mini-btn og-mini-btn-primary og-inicio-cta" routerLink="/painel/novo-evento"><og-icon name="plus" [size]="16" />Criar evento</a>
    </og-page-header>

    <div class="og-content">
      @if (loading()) {
        <div class="og-inicio-kpis" aria-hidden="true">
          @for (i of [1, 2, 3, 4]; track i) {
            <og-card pad="sm" class="og-inicio-kpi">
              <div class="og-skeleton-line" style="width:60%"></div>
              <div class="og-skeleton-line og-skeleton-value" style="width:40%"></div>
              <div class="og-skeleton-line" style="width:75%"></div>
            </og-card>
          }
        </div>
        <div class="og-inicio-grid" aria-hidden="true">
          <div class="og-inicio-col">
            <og-card kicker="Meus eventos" title="Em andamento e inscrições">
              <div class="og-skeleton-line og-skeleton-block"></div>
              <div class="og-skeleton-line" style="width:82%"></div>
            </og-card>
          </div>
          <div class="og-inicio-col">
            <og-card kicker="Agenda" title="Próximos jogos">
              <div class="og-skeleton-line" style="width:85%"></div>
              <div class="og-skeleton-line" style="width:60%"></div>
            </og-card>
          </div>
        </div>
      } @else {
        <section class="og-inicio-kpis" aria-label="Indicadores principais">
          <og-card pad="sm" class="og-inicio-kpi">
            <div class="og-inicio-kpi-head">
              <span class="og-kpi-label">Eventos ativos</span>
              <og-icon class="og-inicio-kpi-icon orange" name="trophy" [size]="20" />
            </div>
            <div>
              <div class="og-kpi-value">{{ eventosAtivos().length }}</div>
              <div class="og-kpi-sub">{{ ligasLabel() }} · {{ inscricoesAbertasCount() }} com inscrições</div>
            </div>
          </og-card>
          <og-card pad="sm" class="og-inicio-kpi">
            <div class="og-inicio-kpi-head">
              <span class="og-kpi-label">Inscritos (ativos)</span>
              <og-icon class="og-inicio-kpi-icon green" name="users" [size]="20" />
            </div>
            <div>
              <div class="og-kpi-value">{{ totalInscritos() }}</div>
              <div class="og-kpi-sub green">{{ inscritosSemanaLabel() }}</div>
            </div>
          </og-card>
          @if (temCaixa()) {
            <og-card pad="sm" class="og-inicio-kpi">
              <div class="og-inicio-kpi-head">
                <span class="og-kpi-label">Saldo disponível</span>
                <og-icon class="og-inicio-kpi-icon green" name="cash" [size]="20" />
              </div>
              <div>
                <div class="og-kpi-value">{{ saldoLabel() }}</div>
                <div class="og-kpi-sub">{{ pendenteLabel() }} pendente · {{ caixasLabel() }}</div>
              </div>
            </og-card>
          }
          <og-card pad="sm" class="og-inicio-kpi">
            <div class="og-inicio-kpi-head">
              <span class="og-kpi-label">Jogos hoje</span>
              <og-icon class="og-inicio-kpi-icon" name="court" [size]="20" />
            </div>
            <div>
              <div class="og-kpi-value">{{ jogosHojeCount() }}</div>
              <div class="og-kpi-sub">{{ jogosHojeSubLabel() }}</div>
            </div>
          </og-card>
        </section>

        <div class="og-inicio-grid">
          <div class="og-inicio-col">
            <og-card kicker="Meus eventos" title="Em andamento e inscrições">
              <a card-action class="og-inicio-link" routerLink="/painel/eventos">Ver todos</a>
              <div class="og-inicio-stack">
                @for (t of recentTournaments(); track t.id) {
                  <article class="og-inicio-evento">
                    <div class="og-inicio-evento-top">
                      <span class="og-inicio-evento-icon"><og-icon name="trophy" [size]="20" /></span>
                      <div class="og-inicio-evento-body">
                        <div class="og-inicio-evento-title">
                          <h3 class="og-inicio-evento-name">{{ t.name }}</h3>
                          <og-pill [tone]="statusTone[t.status]">{{ statusLabel[t.status] }}</og-pill>
                        </div>
                        <p class="og-inicio-evento-meta">{{ t.sportLabel }} · {{ dateLabel(t.startAt) }} · {{ inscricoesLabel(t.id) }}</p>
                      </div>
                      <a class="og-mini-btn og-inicio-open" [routerLink]="['/painel/eventos', t.id]" [attr.aria-label]="'Abrir ' + t.name">
                        Abrir<og-icon name="arrowRight" [size]="14" />
                      </a>
                    </div>
                    @if (t.capacity) {
                      <div class="og-inicio-lotacao">
                        <div class="og-inicio-lotacao-row">
                          <span class="lbl">Lotação das vagas</span>
                          <span class="val">{{ lotacaoLabel(t) }}</span>
                        </div>
                        <span class="og-progress"><span [style.width.%]="progressoDe(t)"></span></span>
                      </div>
                    }
                  </article>
                } @empty {
                  <p class="og-empty">Nenhum torneio em andamento ou com inscrições abertas.</p>
                }
                <a class="og-inicio-quick" routerLink="/painel/novo-evento">
                  <span class="og-inicio-quick-icon"><og-icon name="plus" [size]="18" /></span>
                  <span class="og-inicio-quick-body">
                    <span class="og-inicio-quick-title">Criar novo torneio ou liga</span>
                    <span class="og-inicio-quick-sub">Configure categorias, inscrições e chaves em poucos minutos</span>
                  </span>
                  <og-icon class="og-inicio-quick-chevron" name="chevron" [size]="18" />
                </a>
              </div>
            </og-card>

            @if (temCaixa()) {
              <og-card kicker="Arrecadação" title="Receita mensal">
                <!-- Gráfico mensal fica pra fase 2: watchLedger é paginado (limit 30), sem
                     agregado mensal confiável no backend — mesma limitação de financeiro.component.ts.
                     Por isso o destaque é o saldo disponível, não um "acumulado do mês". -->
                <span card-action class="og-inicio-chip">Gráfico detalhado em breve</span>
                <div class="og-inicio-receita">
                  <div class="og-inicio-receita-body">
                    <span class="og-kpi-label">Disponível para saque</span>
                    <p class="og-inicio-receita-value">{{ saldoLabel() }}</p>
                    <p class="og-inicio-receita-sub">Repasses via Pix e cartão prontos para saque.</p>
                  </div>
                  <a class="og-mini-btn" routerLink="/painel/financeiro"><og-icon name="receipt" [size]="15" />Ver extrato</a>
                </div>
              </og-card>
            }
          </div>

          <aside class="og-inicio-col">
            <og-card kicker="Agenda" title="Próximos jogos">
              @for (j of proximosJogos(); track j.id; let last = $last) {
                <div class="og-inicio-jogo-row" [class.last]="last">
                  <span class="time">{{ j.time }}</span>
                  <span class="body">
                    <span class="partida">{{ j.partida }}</span>
                    <span class="meta">{{ j.evento }} · {{ j.quadra }}</span>
                  </span>
                </div>
              } @empty {
                <div class="og-inicio-empty">
                  <span class="og-inicio-empty-icon"><og-icon name="calendar" [size]="20" /></span>
                  <p class="og-inicio-empty-title">Nenhum jogo agendado</p>
                  <p class="og-inicio-empty-sub">Quando você gerar as chaves de um torneio, os próximos confrontos aparecem aqui.</p>
                </div>
              }
            </og-card>

            <og-card kicker="Comunicação" title="Avisos recentes">
              <!-- Fase 2: o backend não persiste histórico de avisos — sendCategoryCommunication
                   retorna só pushCount/links, sem gravar nada (ver comunicacao.component.ts). -->
              <div class="og-inicio-empty">
                <span class="og-inicio-empty-icon"><og-icon name="broadcast" [size]="20" /></span>
                <p class="og-inicio-empty-title">Nenhum aviso recente</p>
                <p class="og-inicio-empty-sub">Envie comunicados rápidos para os atletas inscritos direto pelo painel do evento.</p>
              </div>
            </og-card>
          </aside>
        </div>
      }
    </div>
  `,
  styleUrl: './panel-inicio.component.scss',
})
export class PanelInicioComponent {
  private readonly auth = inject(AuthService);

  protected readonly loading = signal(true);
  protected readonly tournaments = signal<OrganizerTournament[]>([]);
  protected readonly leagues = signal<League[]>([]);
  protected readonly totalInscritos = signal(0);
  protected readonly inscritosPorTorneio = signal<Map<string, number>>(new Map());
  protected readonly saldoDisponivel = signal(0);
  protected readonly saldoPendente = signal(0);
  /** Quantos caixas de evento entraram na soma — 0 esconde o KPI (ver `temCaixa`). É o
   *  caso do administrador do evento, o papel criado para não ver dinheiro nenhum. */
  protected readonly saldoEventosCount = signal(0);
  protected readonly inscritosSemana = signal(0);
  protected readonly proximosJogos = signal<UpcomingMatchRow[]>([]);
  protected readonly jogosHojeCount = signal(0);
  protected readonly jogosHojeProximo = signal<Date | null>(null);

  protected readonly statusLabel = STATUS_LABEL;
  protected readonly statusTone = STATUS_TONE;

  protected readonly eventosAtivos = computed(() =>
    this.tournaments().filter((t) => ACTIVE_STATUSES.includes(t.status)),
  );
  protected readonly inscricoesAbertasCount = computed(
    () => this.eventosAtivos().filter((t) => t.status === 'inscricoes').length,
  );
  protected readonly recentTournaments = computed(() => this.eventosAtivos().slice(0, RECENT_LIMIT));
  protected readonly saldoLabel = computed(() => BRL.format(this.saldoDisponivel()));
  protected readonly pendenteLabel = computed(() => BRL.format(this.saldoPendente()));
  /** Zero sem explicação é pior que a ausência do número — só mostra o KPI quando a
   *  pessoa alcança algum caixa (dono ou gestor de ao menos um evento). */
  protected readonly temCaixa = computed(() => this.saldoEventosCount() > 0);
  protected readonly inscritosSemanaLabel = computed(() => `+${this.inscritosSemana()} esta semana`);
  protected readonly ligasLabel = computed(() => plural(this.leagues().length, 'liga', 'ligas'));
  protected readonly caixasLabel = computed(() => plural(this.saldoEventosCount(), 'evento', 'eventos'));
  protected readonly jogosHojeSubLabel = computed(() => {
    const proximo = this.jogosHojeProximo();
    if (proximo) return `Próximo às ${TIME_FMT.format(proximo)}`;
    return this.jogosHojeCount() > 0 ? 'Nenhum jogo pendente' : 'Nenhum jogo hoje';
  });

  constructor() {
    const uid = this.auth.user()?.uid;
    if (!uid) {
      this.loading.set(false);
      return;
    }

    void this.loadWallet();
    void this.loadOverview(uid);
  }

  /** Soma os caixas de evento que a pessoa alcança (dono ou gestor) — é o servidor que
   *  decide o alcance, não a tela (ver `loadOrganizerWalletView`). `ledgerLimit: 1`
   *  porque o Início não mostra extrato nem saques, só o saldo somado.
   *  Falha ou lista vazia caem no mesmo lugar: `saldoEventosCount` em 0 esconde o KPI
   *  em vez de mostrar R$ 0,00 — é o caso do administrador do evento. */
  private async loadWallet(): Promise<void> {
    try {
      const view = await loadWalletView(undefined, 1);
      const sum = sumWalletRows(view.tournaments);
      this.saldoDisponivel.set(sum.availableReais);
      this.saldoPendente.set(sum.pendingReais);
      this.saldoEventosCount.set(view.tournaments.length);
    } catch (err) {
      // O KPI desaparece — a tela fica IGUAL à de um administrador de evento, que não
      // alcança caixa nenhum. Sem este aviso não há como descobrir em produção que o
      // dono parou de ver o próprio dinheiro por falha de leitura.
      console.warn('Início: falha ao somar os caixas dos eventos', err);
      this.saldoDisponivel.set(0);
      this.saldoPendente.set(0);
      this.saldoEventosCount.set(0);
    }
  }

  private async loadOverview(uid: string): Promise<void> {
    try {
      const [tournaments, leagues] = await Promise.all([listMyTournaments(uid), listMyLeagues(uid)]);
      this.tournaments.set(tournaments);
      this.leagues.set(leagues);

      const active = tournaments.filter((t) => ACTIVE_STATUSES.includes(t.status)).slice(0, MAX_ACTIVE_FOR_INSCRITOS);
      const [inscriptionLists, matchLists] = await Promise.all([
        Promise.all(active.map((t) => listInscriptions(t.id))),
        Promise.all(active.map((t) => listMatches(t.id))),
      ]);

      const perTournament = new Map<string, number>();
      active.forEach((t, i) => perTournament.set(t.id, inscriptionLists[i]!.length));
      this.inscritosPorTorneio.set(perTournament);
      this.totalInscritos.set(inscriptionLists.reduce((sum, list) => sum + list.length, 0));

      const now = new Date();
      const weekAgo = new Date(now.getTime() - WEEK_MS);
      this.inscritosSemana.set(
        inscriptionLists.reduce((sum, list) => sum + list.filter((i) => i.createdAt != null && i.createdAt >= weekAgo).length, 0),
      );

      this.applyMatches(active, matchLists, now);
    } finally {
      this.loading.set(false);
    }
  }

  private applyMatches(active: readonly OrganizerTournament[], matchLists: readonly TournamentMatch[][], now: Date): void {
    const tournamentNameOf = new Map(active.map((t) => [t.id, t.name]));
    // `matchLists[i]` é do torneio `active[i]` — resolve a quadra com as quadras daquele
    // torneio antes de achatar (ver `resolveCourtNames`).
    const allMatches = matchLists.flatMap((list, i) => resolveCourtNames(list, active[i]?.courts ?? []));

    const startOfToday = new Date(now.getFullYear(), now.getMonth(), now.getDate());
    const endOfToday = new Date(startOfToday.getTime() + 24 * 60 * 60 * 1000);
    const todayMatches = allMatches.filter((m) => m.scheduledAt != null && m.scheduledAt >= startOfToday && m.scheduledAt < endOfToday);
    this.jogosHojeCount.set(todayMatches.length);
    const nextToday = todayMatches
      .filter((m) => m.status === 'scheduled')
      .sort((a, b) => a.scheduledAt!.getTime() - b.scheduledAt!.getTime())[0];
    this.jogosHojeProximo.set(nextToday?.scheduledAt ?? null);

    this.proximosJogos.set(
      allMatches
        .filter((m) => m.status === 'scheduled' && m.scheduledAt != null && m.scheduledAt.getTime() >= now.getTime())
        .sort((a, b) => a.scheduledAt!.getTime() - b.scheduledAt!.getTime())
        .slice(0, PROXIMOS_JOGOS_LIMIT)
        .map((m) => ({
          id: m.id,
          time: matchTimeLabel(m.scheduledAt!, now),
          partida: `${m.team1Label} vs ${m.team2Label}`,
          evento: tournamentNameOf.get(m.tournamentId) ?? '—',
          quadra: m.court ?? '—',
        })),
    );
  }

  protected dateLabel(date: Date | null): string {
    return date ? SHORT_DATE.format(date) : '—';
  }

  protected inscritosDe(tournamentId: string): number {
    return this.inscritosPorTorneio().get(tournamentId) ?? 0;
  }

  protected inscricoesLabel(tournamentId: string): string {
    return plural(this.inscritosDe(tournamentId), 'inscrição', 'inscrições');
  }

  /** "12 / 16 (75%)" — o percentual é o real (pode passar de 100% com vaga extra); só a
   *  barra é que trava em 100%. */
  protected lotacaoLabel(t: OrganizerTournament): string {
    if (!t.capacity) return '';
    const inscritos = this.inscritosDe(t.id);
    return `${inscritos} / ${t.capacity} (${Math.round((inscritos / t.capacity) * 100)}%)`;
  }

  protected progressoDe(t: OrganizerTournament): number {
    if (!t.capacity) return 0;
    return Math.min(100, (this.inscritosDe(t.id) / t.capacity) * 100);
  }
}
