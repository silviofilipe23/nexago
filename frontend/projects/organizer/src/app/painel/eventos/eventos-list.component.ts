import { ChangeDetectionStrategy, Component, computed, inject, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { tournamentCoverOrDefault } from '@nexago/tournament-covers';
import { AuthService } from '../../auth/auth.service';
import { LEAGUE_STATUS_LABEL, type League, type LeagueLadderStatus, type LeagueListingStatus } from '@nexago/leagues';
import { listMyLeagues } from '../data/leagues-repository';
import { countInscriptions, idsMissingFrom, listInscriptions } from '../data/inscriptions-repository';
import type { OrganizerTournament, OrganizerTournamentStatus } from '../data/tournament.model';
import { formatCentsShort, sumCollected, type TournamentCollected } from '../data/tournament-collected';
import { eventCountLabel, inscritosLabel, matchesEventName } from './eventos-list-view';
import { listAllTournaments, listMyTournaments, listOrganizerNames } from '../data/tournaments-repository';
import type { DocumentData, QueryDocumentSnapshot } from 'firebase/firestore';
import { OgIconComponent } from '../ui/icon.component';
import { OgPageHeaderComponent } from '../ui/page-header.component';

/** `plataforma` só existe pra super admin — ver `tabs()`. */
type Tab = 'todos' | 'ativos' | 'encerrados' | 'plataforma';
type Bucket = 'ativos' | 'encerrados';
type Tone = 'orange' | 'green' | 'yellow' | 'red' | 'dim';

/** Torneios com um destes status contam como evento ativo (mesmo critério do Início). */
const ACTIVE_TOURNAMENT_STATUSES: readonly OrganizerTournamentStatus[] = ['inscricoes', 'encerradas', 'andamento'];
/** Teto de torneios consultados em paralelo pra contar inscritos na listagem — evita N+1 sem limite. */
const MAX_INSCRITOS_FETCH = 20;

const SHORT_DATE = new Intl.DateTimeFormat('pt-BR', { day: '2-digit', month: 'short' });

const STATUS_LABEL: Record<OrganizerTournamentStatus, string> = {
  inscricoes: 'Inscrições abertas',
  encerradas: 'Inscrições encerradas',
  andamento: 'Em andamento',
  concluido: 'Concluído',
  cancelado: 'Cancelado',
};

const STATUS_TONE: Record<OrganizerTournamentStatus, Tone> = {
  inscricoes: 'orange',
  encerradas: 'yellow',
  andamento: 'green',
  concluido: 'dim',
  cancelado: 'red',
};

const TAB_LABEL: Record<Tab, string> = {
  todos: 'Todos',
  ativos: 'Ativos',
  encerrados: 'Encerrados',
  plataforma: 'Plataforma',
};

const LEAGUE_STATUS_TONE: Record<LeagueListingStatus, Tone> = {
  draft: 'yellow',
  open: 'green',
  closed: 'dim',
  cancelled: 'red',
};

interface EventoCard {
  key: string;
  kind: 'Liga' | 'Torneio';
  name: string;
  metaLabel: string;
  statusLabel: string;
  statusTone: Tone;
  coverUrl: string | null;
  inscritos: number | null;
  vagas: number | null;
  etapas: number | null;
  link: string[] | null;
  bucket: Bucket;
  /** Evento recebendo inscrição agora: borda laranja e arrecadado em verde, como no protótipo. */
  highlight: boolean;
  /** Dono do torneio, só nos cards da aba Plataforma (torneio alheio). */
  ownerLabel: string | null;
  /** `null` em liga: quem arrecada é cada etapa, que já entra na lista como torneio próprio. */
  collected: TournamentCollected | null;
}

const LADDER_STATUS: Record<LeagueLadderStatus, { label: string; tone: Tone }> = {
  draft: { label: 'Rascunho', tone: LEAGUE_STATUS_TONE.draft },
  running: { label: 'Em andamento', tone: LEAGUE_STATUS_TONE.open },
  closed: { label: LEAGUE_STATUS_LABEL.closed, tone: LEAGUE_STATUS_TONE.closed },
  cancelled: { label: LEAGUE_STATUS_LABEL.cancelled, tone: LEAGUE_STATUS_TONE.cancelled },
};

/** Liga em escada: a situação é a do ranking (a liga pode estar escondida do atleta e em
 *  andamento) e a gestão mora na tela do ranking, não nas telas do circuito. */
function ladderLeagueCard(l: League, ladderId: string): EventoCard {
  const status = l.ladderStatus ?? 'draft';
  return {
    key: `l:${l.id}`,
    kind: 'Liga',
    name: l.name,
    metaLabel: `Liga em escada · ${l.sportLabel}${l.seasonLabel ? ' · ' + l.seasonLabel : ''}`,
    statusLabel: LADDER_STATUS[status].label,
    statusTone: LADDER_STATUS[status].tone,
    coverUrl: tournamentCoverOrDefault(l.coverUrl, l.sport),
    inscritos: null,
    vagas: null,
    etapas: l.stages.length,
    link: ['/painel/escadas', ladderId],
    bucket: status === 'closed' || status === 'cancelled' ? 'encerrados' : 'ativos',
    highlight: status === 'running',
    ownerLabel: null,
    collected: null,
  };
}

/** Lista de ligas e torneios organizados, com progresso de inscrição por evento. */
@Component({
  selector: 'og-eventos-list',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [RouterLink, OgPageHeaderComponent, OgIconComponent],
  styleUrl: './eventos-list.component.scss',
  template: `
    <og-page-header title="Meus eventos" subtitle="Ligas e torneios que você organiza">
      <a class="og-mini-btn" routerLink="/painel/escadas"><og-icon name="grid" [size]="14" />Rankings Escada</a>
      <a class="og-mini-btn" routerLink="/painel/nova-liga"><og-icon name="flag" [size]="14" />Criar liga</a>
      <a class="og-mini-btn og-mini-btn-primary" routerLink="/painel/novo-torneio"><og-icon name="plus" [size]="14" />Criar torneio</a>
    </og-page-header>

    <div class="og-content">
      @if (showSummary()) {
        <section class="og-eventos-summary" aria-label="Resumo financeiro dos eventos">
          <div class="og-card og-card-pad-sm og-eventos-kpi">
            <div class="og-eventos-kpi-head">
              <span class="og-kpi-label">Na plataforma</span>
              <og-icon class="og-eventos-kpi-icon orange" name="smartphone" [size]="20" />
            </div>
            <div class="og-eventos-kpi-value">{{ money(summary().viaAppCents) }}</div>
            <div class="og-eventos-kpi-hint">Pix e cartão pelo app</div>
          </div>
          <div class="og-card og-card-pad-sm og-eventos-kpi">
            <div class="og-eventos-kpi-head">
              <span class="og-kpi-label">Por fora</span>
              <og-icon class="og-eventos-kpi-icon" name="cash" [size]="20" />
            </div>
            <div class="og-eventos-kpi-value">{{ money(summary().viaOrganizerCents) }}</div>
            @if (summary().toVerifyCents > 0) {
              <div class="og-eventos-kpi-hint warn">{{ money(summary().toVerifyCents) }} a conferir</div>
            } @else {
              <div class="og-eventos-kpi-hint">Direto com você</div>
            }
          </div>
          <div class="og-card og-card-pad-sm og-eventos-kpi">
            <div class="og-eventos-kpi-head">
              <span class="og-kpi-label">Total arrecadado</span>
              <og-icon class="og-eventos-kpi-icon green" name="trendingUp" [size]="20" />
            </div>
            <div class="og-eventos-kpi-value green">{{ money(summary().totalCents) }}</div>
            <div class="og-eventos-kpi-hint">{{ summaryFootnote() }}</div>
          </div>
        </section>
        @if (summary().estimated && summary().totalCents > 0) {
          <p class="og-eventos-note">
            Alguns torneios ainda não têm o valor separado por canal — neles a divisão seguiu a
            forma de pagamento escolhida no torneio. O total continua exato.
          </p>
        }
      }

      <section class="og-eventos-toolbar" aria-label="Filtros de eventos">
        <div class="og-eventos-filter" role="tablist" aria-label="Status dos eventos">
          @for (t of tabs(); track t) {
            <button
              type="button"
              role="tab"
              [class.active]="t === tab()"
              [attr.aria-selected]="t === tab()"
              (click)="onTabChange(t)"
            >
              {{ tabLabel(t) }}
            </button>
          }
        </div>
        <div class="og-eventos-toolbar-right">
          @if (!showSkeleton()) {
            <span class="og-eventos-count">{{ countLabel() }}</span>
          }
          <label class="og-eventos-search">
            <og-icon name="search" [size]="15" />
            <input
              type="search"
              [placeholder]="tab() === 'plataforma' ? 'Buscar torneio… (Enter busca em todos)' : 'Buscar evento…'"
              aria-label="Buscar evento pelo nome"
              [value]="query()"
              (input)="query.set($any($event.target).value)"
              (keyup.enter)="onSearchEnter()"
            />
          </label>
        </div>
      </section>

      @if (tab() === 'plataforma') {
        <p class="og-eventos-note">
          Torneios de todos os organizadores, para suporte. Digite o nome e tecle Enter para buscar na
          base inteira — a lista por data não traz torneios sem data de início.
        </p>
      }

      @if (showSkeleton()) {
        <div class="og-eventos-grid">
          @for (i of [1, 2, 3, 4]; track i) {
            <div class="og-evento-card">
              <div class="og-evento-card-cover og-skeleton-cover"></div>
              <div class="og-evento-card-body">
                <div class="og-skeleton-line" style="width:40%"></div>
                <div class="og-skeleton-line" style="width:80%"></div>
                <div class="og-skeleton-line" style="width:60%"></div>
              </div>
            </div>
          }
        </div>
      } @else {
        @if (visible().length > 0) {
          <div class="og-eventos-grid">
            @for (e of visible(); track e.key) {
              <a
                class="og-evento-card"
                [class.highlight]="e.highlight"
                [class.og-evento-card-disabled]="!e.link"
                [routerLink]="e.link"
              >
                <div class="og-evento-card-cover">
                  @if (e.coverUrl && !coverFailed(e.key)) {
                    <img [src]="e.coverUrl" alt="" loading="lazy" (error)="onCoverError(e.key)" />
                  } @else {
                    <span class="og-evento-card-cover-fallback">
                      <og-icon [name]="e.kind === 'Liga' ? 'flag' : 'trophy'" [size]="28" [strokeWidth]="1.6" />
                    </span>
                  }
                  <span class="og-evento-card-scrim" aria-hidden="true"></span>
                  <span class="og-evento-status" [class]="'tone-' + e.statusTone">{{ e.statusLabel }}</span>
                </div>
                <div class="og-evento-card-body">
                  <div>
                    <h2 class="og-evento-card-name">{{ e.name }}</h2>
                    <div class="og-evento-card-meta">{{ e.metaLabel }}</div>
                    @if (e.ownerLabel) {
                      <div class="og-evento-card-owner">
                        <og-icon name="users" [size]="12" [strokeWidth]="1.9" />{{ e.ownerLabel }}
                      </div>
                    }
                  </div>
                  @if (e.kind === 'Torneio') {
                    <div>
                      <div class="og-evento-card-progress-row">
                        <span>Inscritos</span>
                        <span class="val">{{ e.inscritos ?? '—' }}{{ e.vagas ? '/' + e.vagas : '' }}</span>
                      </div>
                      <div class="og-evento-card-progress" [class.red]="e.statusTone === 'red'">
                        <span [style.width.%]="progressPct(e)"></span>
                      </div>
                    </div>
                  } @else {
                    <div class="og-evento-card-progress-row">
                      <span>Etapas</span>
                      <span class="val">{{ e.etapas }}</span>
                    </div>
                  }
                </div>
                <div class="og-evento-card-footer">
                  <div class="og-evento-card-footer-money">
                    <div class="og-evento-card-footer-label">Arrecadado</div>
                    <div class="og-evento-card-footer-value" [class.green]="e.highlight">
                      {{ e.collected ? money(e.collected.totalCents) : '—' }}
                    </div>
                    @if (splitLabel(e); as split) {
                      <div class="og-evento-card-footer-split">{{ split }}</div>
                    }
                  </div>
                  <span class="og-evento-card-manage">
                    {{ e.link ? 'Gerenciar' : 'Indisponível' }}
                    @if (e.link) {
                      <og-icon name="chevron" [size]="14" />
                    }
                  </span>
                </div>
              </a>
            }
          </div>
        } @else if (tab() === 'plataforma' && allError()) {
          <div class="og-eventos-empty">
            <og-icon name="alert" [size]="28" [strokeWidth]="1.6" />
            <p class="og-eventos-empty-title">Não foi possível carregar os torneios da plataforma</p>
            <button type="button" class="og-mini-btn" (click)="searchPlatform()">Tentar de novo</button>
          </div>
        } @else if (tab() !== 'plataforma' && cards().length === 0) {
          <div class="og-eventos-empty">
            <og-icon name="calendar" [size]="28" [strokeWidth]="1.6" />
            <p class="og-eventos-empty-title">Nenhum torneio ou liga ainda</p>
            <a class="og-mini-btn og-mini-btn-primary" routerLink="/painel/novo-evento">Criar meu primeiro evento</a>
          </div>
        } @else {
          <div class="og-eventos-empty">
            <og-icon name="calendar" [size]="28" [strokeWidth]="1.6" />
            <p class="og-eventos-empty-title">Nenhum evento encontrado</p>
            <p class="og-eventos-empty-hint">Tente ajustar o filtro ou o termo de busca.</p>
          </div>
        }

        @if (tab() === 'plataforma' && allHasMore()) {
          <div class="og-plataforma-more">
            <button type="button" class="og-mini-btn" [disabled]="allLoading()" (click)="loadMorePlatform()">
              {{ allLoading() ? 'Carregando…' : 'Carregar mais' }}
            </button>
          </div>
        }
      }
    </div>
  `,
})
export class EventosListComponent {
  private readonly auth = inject(AuthService);

  /** A aba Plataforma só aparece pra super admin — as demais são os eventos do próprio usuário. */
  protected readonly tabs = computed<Tab[]>(() =>
    this.auth.isSuperAdmin() ? ['todos', 'ativos', 'encerrados', 'plataforma'] : ['todos', 'ativos', 'encerrados'],
  );
  protected readonly tab = signal<Tab>('todos');
  protected readonly loading = signal(true);

  // --- Aba Plataforma (super admin) ---
  protected readonly allTournaments = signal<OrganizerTournament[]>([]);
  protected readonly organizerNames = signal<ReadonlyMap<string, string>>(new Map());
  protected readonly allLoading = signal(false);
  protected readonly allHasMore = signal(false);
  /** Falha da consulta precisa se distinguir de "não há torneios" — sem isso um erro de
   *  permissão ou de rede é lido como base vazia. */
  protected readonly allError = signal(false);
  protected readonly allTerm = signal('');
  /** Campo de busca: filtra os cards pelo nome enquanto digita. Na aba Plataforma, o Enter
   *  também leva o termo ao servidor (`allTerm`), pra achar torneio fora das páginas carregadas. */
  protected readonly query = signal('');
  /** Inscritos dos torneios da aba Plataforma, por id. Separado de `inscritosPorTorneio`
   *  porque `load()` substitui aquele mapa inteiro e apagaria estas contagens. */
  protected readonly platformInscritos = signal<ReadonlyMap<string, number>>(new Map());
  private allCursor: QueryDocumentSnapshot<DocumentData> | null = null;
  /** Evita refazer a primeira página a cada volta pra aba. */
  private allLoaded = false;

  protected readonly tournaments = signal<OrganizerTournament[]>([]);
  protected readonly leagues = signal<League[]>([]);
  protected readonly inscritosPorTorneio = signal<Map<string, number>>(new Map());
  /** Capas que falharam ao carregar — o card volta pro fallback de gradiente + ícone. */
  protected readonly failedCovers = signal<ReadonlySet<string>>(new Set());

  protected readonly cards = computed<EventoCard[]>(() => {
    const inscritosMap = this.inscritosPorTorneio();

    const torneios: EventoCard[] = this.tournaments().map((t) => ({
      key: `t:${t.id}`,
      kind: 'Torneio',
      name: t.name,
      metaLabel: `Torneio · ${t.sportLabel} · ${this.dateRangeLabel(t.startAt, t.endAt)}`,
      statusLabel: STATUS_LABEL[t.status],
      statusTone: STATUS_TONE[t.status],
      coverUrl: tournamentCoverOrDefault(t.coverUrl, t.sportId),
      inscritos: inscritosMap.get(t.id) ?? null,
      vagas: t.capacity,
      etapas: null,
      link: ['/painel/eventos', t.id],
      bucket: t.status === 'concluido' || t.status === 'cancelado' ? 'encerrados' : 'ativos',
      highlight: t.status === 'inscricoes',
      ownerLabel: null,
      collected: t.collected,
    }));

    const ligas: EventoCard[] = this.leagues().map((l) => (l.ladderId ? ladderLeagueCard(l, l.ladderId) : {
      key: `l:${l.id}`,
      kind: 'Liga',
      name: l.name,
      metaLabel: `Liga · ${l.sportLabel}${l.seasonLabel ? ' · ' + l.seasonLabel : ''}`,
      statusLabel: LEAGUE_STATUS_LABEL[l.listingStatus],
      statusTone: LEAGUE_STATUS_TONE[l.listingStatus],
      coverUrl: tournamentCoverOrDefault(l.coverUrl, l.sport),
      inscritos: null,
      vagas: null,
      etapas: l.stages.length,
      link: ['/painel/ligas', l.id],
      bucket: l.listingStatus === 'closed' || l.listingStatus === 'cancelled' ? 'encerrados' : 'ativos',
      highlight: l.listingStatus === 'open',
      ownerLabel: null,
      collected: null,
    }));

    return [...torneios, ...ligas];
  });

  /** Cards da aba Plataforma: só torneios, com o dono anotado. Ligas não entram — a aba é de
   *  torneios. Inscritos vêm de `platformInscritos`; até a contagem chegar, o card mostra "—". */
  protected readonly platformCards = computed<EventoCard[]>(() => {
    const names = this.organizerNames();
    const inscritosMap = this.platformInscritos();
    const myUid = this.auth.user()?.uid;
    return this.allTournaments().map((t) => ({
      key: `p:${t.id}`,
      kind: 'Torneio' as const,
      name: t.name,
      metaLabel: `Torneio · ${t.sportLabel} · ${this.dateRangeLabel(t.startAt, t.endAt)}`,
      statusLabel: STATUS_LABEL[t.status],
      statusTone: STATUS_TONE[t.status],
      coverUrl: tournamentCoverOrDefault(t.coverUrl, t.sportId),
      inscritos: inscritosMap.get(t.id) ?? null,
      vagas: t.capacity,
      etapas: null,
      link: ['/painel/eventos', t.id],
      bucket: t.status === 'concluido' || t.status === 'cancelado' ? 'encerrados' : 'ativos',
      highlight: t.status === 'inscricoes',
      ownerLabel: t.managerId === myUid ? 'Você' : (names.get(t.managerId) ?? 'Organizador não identificado'),
      collected: t.collected,
    }));
  });

  /** Na Plataforma o esqueleto é só da primeira página — paginar não pode apagar o que já está na tela. */
  protected readonly showSkeleton = computed(() =>
    this.tab() === 'plataforma' ? this.allLoading() && this.allTournaments().length === 0 : this.loading(),
  );

  protected readonly filtered = computed<EventoCard[]>(() => {
    const t = this.tab();
    if (t === 'plataforma') return this.platformCards();
    if (t === 'todos') return this.cards();
    return this.cards().filter((c) => c.bucket === t);
  });

  /** O que a grade mostra: a aba filtrada, recortada pela busca por nome. */
  protected readonly visible = computed<EventoCard[]>(() => {
    const q = this.query();
    return this.filtered().filter((c) => matchesEventName(c.name, q));
  });

  protected readonly countLabel = computed(() => eventCountLabel(this.visible().length).toUpperCase());

  /** Arrecadação somada dos torneios da aba atual. Escondida na aba Plataforma de propósito —
   *  lá os torneios são de OUTROS organizadores, e um total ali seria dinheiro alheio somado
   *  como se fosse seu. */
  protected readonly summary = computed<TournamentCollected>(() =>
    sumCollected(this.filtered().map((c) => c.collected).filter((c): c is TournamentCollected => c != null)),
  );

  protected readonly showSummary = computed(() => this.tab() !== 'plataforma' && !this.showSkeleton());

  /** "7 eventos · 222 inscritos" — mesmo recorte da aba que soma o dinheiro acima. Liga não
   *  entra nos inscritos: quem tem inscrição é cada etapa, que já é torneio da lista. */
  protected readonly summaryFootnote = computed(() => {
    const cards = this.filtered();
    const counts = cards.filter((c) => c.kind === 'Torneio').map((c) => c.inscritos);
    return `${eventCountLabel(cards.length)} · ${inscritosLabel(counts)}`;
  });

  constructor() {
    const uid = this.auth.user()?.uid;
    if (!uid) {
      this.loading.set(false);
      return;
    }
    void this.load(uid);
  }

  private async load(uid: string): Promise<void> {
    try {
      const [tournaments, leagues] = await Promise.all([listMyTournaments(uid), listMyLeagues(uid)]);
      this.tournaments.set(tournaments);
      this.leagues.set(leagues);

      const active = tournaments.filter((t) => ACTIVE_TOURNAMENT_STATUSES.includes(t.status)).slice(0, MAX_INSCRITOS_FETCH);
      const rest = tournaments.filter((t) => !active.includes(t)).slice(0, Math.max(0, MAX_INSCRITOS_FETCH - active.length));
      const toCount = [...active, ...rest];
      const lists = await Promise.all(toCount.map((t) => listInscriptions(t.id)));
      const map = new Map<string, number>();
      toCount.forEach((t, i) => map.set(t.id, lists[i]!.length));
      this.inscritosPorTorneio.set(map);
    } finally {
      this.loading.set(false);
    }
  }

  /** A aba Plataforma carrega sob demanda: nunca na abertura da tela. */
  protected onTabChange(next: Tab): void {
    this.tab.set(next);
    if (next === 'plataforma' && !this.allLoaded) {
      this.allLoaded = true;
      void this.loadPlatformPage(true);
    }
  }

  protected tabLabel(t: Tab): string {
    return TAB_LABEL[t];
  }

  /** Nas abas próprias a lista já está toda na tela e o filtro é instantâneo; só a Plataforma
   *  precisa ir ao servidor. */
  protected onSearchEnter(): void {
    if (this.tab() === 'plataforma') this.searchPlatform();
  }

  protected searchPlatform(): void {
    this.allTerm.set(this.query().trim());
    void this.loadPlatformPage(true);
  }

  protected loadMorePlatform(): void {
    void this.loadPlatformPage(false);
  }

  /** `reset` recomeça da primeira página (troca de busca); senão pagina a partir do cursor. */
  private async loadPlatformPage(reset: boolean): Promise<void> {
    if (this.allLoading()) return;
    this.allLoading.set(true);
    this.allError.set(false);
    try {
      if (reset) {
        this.allCursor = null;
      }
      const page = await listAllTournaments({ term: this.allTerm(), cursor: this.allCursor });
      const tournaments = reset ? page.tournaments : [...this.allTournaments(), ...page.tournaments];
      this.allTournaments.set(tournaments);
      this.allCursor = page.cursor;
      this.allHasMore.set(page.hasMore);
      // Sem await: a lista aparece já, e os números entram nos cards conforme chegam.
      void this.countPlatformInscritos(page.tournaments);

      const missing = tournaments.map((t) => t.managerId).filter((uid) => uid && !this.organizerNames().has(uid));
      if (missing.length > 0) {
        const names = await listOrganizerNames(missing);
        this.organizerNames.update((prev) => new Map([...prev, ...names]));
      }
    } catch {
      // Deixa a próxima abertura da aba tentar de novo, em vez de fixar a lista vazia.
      this.allLoaded = false;
      this.allError.set(true);
    } finally {
      this.allLoading.set(false);
    }
  }

  /** Conta os inscritos dos torneios ainda sem número. É agregação no servidor (`count()`),
   *  1 leitura por torneio, sem baixar as inscrições nem fazer os joins de nome que o
   *  `listInscriptions` da aba própria faz. Cada torneio vale por si: se uma contagem falhar,
   *  só aquele card fica com "—", e a próxima página/busca tenta de novo. */
  private async countPlatformInscritos(tournaments: readonly OrganizerTournament[]): Promise<void> {
    const ids = idsMissingFrom(
      tournaments.map((t) => t.id),
      this.platformInscritos(),
    );
    if (ids.length === 0) return;
    const results = await Promise.allSettled(ids.map((id) => countInscriptions(id)));
    const counted = new Map<string, number>();
    results.forEach((r, i) => {
      if (r.status === 'fulfilled') counted.set(ids[i]!, r.value);
    });
    if (counted.size === 0) return;
    this.platformInscritos.update((prev) => new Map([...prev, ...counted]));
  }

  protected dateRangeLabel(start: Date | null, end: Date | null): string {
    if (!start) return 'Data a definir';
    if (!end || end.getTime() === start.getTime()) return SHORT_DATE.format(start);
    return `${SHORT_DATE.format(start)} – ${SHORT_DATE.format(end)}`;
  }

  protected money(cents: number): string {
    return formatCentsShort(cents);
  }

  /** Recorte no rodapé do card só quando os DOIS canais têm valor — com um só, o total já diz
   *  tudo e a linha extra vira ruído. */
  protected splitLabel(e: EventoCard): string | null {
    const c = e.collected;
    if (!c || c.viaAppCents === 0 || c.viaOrganizerCents === 0) return null;
    return `${this.money(c.viaAppCents)} app · ${this.money(c.viaOrganizerCents)} direto`;
  }

  protected progressPct(e: EventoCard): number {
    if (!e.vagas || e.inscritos == null) return 0;
    return Math.min(100, (e.inscritos / e.vagas) * 100);
  }

  protected coverFailed(key: string): boolean {
    return this.failedCovers().has(key);
  }

  protected onCoverError(key: string): void {
    this.failedCovers.update((set) => new Set(set).add(key));
  }
}
