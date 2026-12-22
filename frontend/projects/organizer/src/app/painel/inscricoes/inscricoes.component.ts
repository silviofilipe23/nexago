import { participantUnit } from '../data/team-size';
import { ChangeDetectionStrategy, Component, Injector, afterNextRender, computed, effect, inject, input, signal } from '@angular/core';
import {
  fetchAthleteContacts,
  type AthleteContact,
  type TwinRegistrationPair,
} from '../data/athlete-contacts-repository';
import { countBracketEligible } from '../data/bracket-eligibility';
import { watchInscriptions, type TournamentInscription } from '../data/inscriptions-repository';
import { isKingOfBeachCategory } from '../data/kob-category';
import { formatPhoneBR } from '../data/phone-contact';
import { environment } from '../../../environments/environment';
import {
  confirmRegistrationPayment,
  createSpotPassLink,
  createTeamRegistration,
  grantTournamentSpotPass,
  moveQualifySide,
  moveToWaitlist,
  removeFromCategory,
  resendRegistrationPayment,
  respondCancellationRequest,
  revertRegistrationPayment,
  revokeSpotPassLink,
  revokeTournamentSpotPass,
} from '../data/organizer-ops.service';
import {
  watchTournamentSpotPassLinks,
  watchTournamentSpotPasses,
  type TournamentSpotPass,
  type TournamentSpotPassLink,
} from '../data/spot-passes-repository';
import type { OrganizerTournament } from '../data/tournament.model';
import { getTournament } from '../data/tournaments-repository';
import { uniformCategoryConfigs } from '../data/uniforms';
import { OgConfirmDialogComponent, type ConfirmPrompt } from '../ui/confirm-dialog.component';
import { OgIconComponent } from '../ui/icon.component';
import { OgPageHeaderComponent } from '../ui/page-header.component';
import { OgCompartilharStoriesDialogComponent } from './compartilhar-stories-dialog.component';
import { OgInscricoesListComponent } from './inscricoes-list.component';
import {
  OgLiberarVagaComponent,
  type LiberarVagaLinkSubmit,
  type LiberarVagaSubmit,
} from './liberar-vaga.component';
import { OgNovaInscricaoComponent, type NovaInscricaoSubmit } from './nova-inscricao.component';
import {
  INSCRICAO_TABS,
  LGPD_LABEL,
  PAY_LABEL,
  normalizeSearch,
  type InscricaoAction,
  type InscricaoRow,
  type InscricaoTab,
} from './inscricoes.model';
import { inscricoesWords } from './inscricoes-words';
import { OgKobInscricoesPlanoComponent } from './kob-inscricoes-plano.component';
import { isAthleteList } from './kob-registration-plan';
import { qualifySideMoveConfirm } from './qualify-side-move';
import { buildInscricaoRows } from './inscricoes.rows';

/** Janela pra juntar inscrições que entram em rajada numa única busca de contatos. */
const CONTACTS_COALESCE_MS = 10_000;

/** Quanto esperar pra buscar os contatos de novo: `null` = ninguém novo na lista (não gasta
 *  invocação de Cloud Function), `0` = a lista acabou de chegar e a tela ainda não tem contato
 *  nenhum, `coalesceMs` = entrou atleta novo e a busca espera a rajada assentar. */
export function contactsRefreshDelay(
  uids: readonly string[],
  asked: ReadonlySet<string>,
  coalesceMs: number,
): number | null {
  if (uids.every((uid) => asked.has(uid))) return null;
  return asked.size === 0 ? 0 : coalesceMs;
}

/** Ação que apaga inscrição ou libera vaga pede confirmação — as outras são reversíveis. */
interface PendingConfirm {
  title: string;
  message: string;
  confirmLabel: string;
  /** Botão vermelho; padrão. `false` fica pra ação que não apaga nada — reverter
   *  pagamento mexe em dinheiro, mas a inscrição continua onde está. */
  destructive?: boolean;
  /** Texto exigido no diálogo; `run` recebe o que foi digitado (vazio quando não há prompt). */
  prompt?: ConfirmPrompt;
  run: (value: string) => void;
}

/** Inscrições do torneio em contexto (nível 2 da cascata), com as MESMAS ações do app
 *  (`organizer_category_ops_service.dart`): confirmar pagamento manual, mover pra lista de
 *  espera, remover da categoria e reenviar cobrança — todas via Cloud Functions com validação
 *  no servidor. O torneio vem da rota (`/painel/eventos/:id/inscricoes`).
 *
 *  A exceção é "Reverter pagamento", que ainda só existe aqui: desfaz a baixa manual quando o
 *  organizador confirma na dupla errada. Só a baixa dele é reversível — pagamento recebido pela
 *  plataforma tem dinheiro numa conta e sai por estorno, não por edição de doc.
 *
 *  Este componente cuida de dados, filtros e ações; o desenho da lista é do
 *  `og-inscricoes-list`. Os contadores por situação vivem nas próprias abas de filtro — a fila
 *  de cards de KPI que existia aqui repetia números que já estavam uma linha abaixo, e empurrava
 *  a lista (que é o assunto da tela) pra fora da primeira dobra. */
@Component({
  selector: 'og-inscricoes',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [
    OgPageHeaderComponent,
    OgIconComponent,
    OgInscricoesListComponent,
    OgKobInscricoesPlanoComponent,
    OgNovaInscricaoComponent,
    OgLiberarVagaComponent,
    OgConfirmDialogComponent,
    OgCompartilharStoriesDialogComponent,
  ],
  template: `
    <og-page-header [title]="words().title" [subtitle]="headerSubtitle()">
      <label class="og-insc-search">
        <og-icon name="search" [size]="15" />
        <input
          type="search"
          [placeholder]="words().searchPlaceholder"
          [attr.aria-label]="words().searchLabel"
          [value]="query()"
          (input)="onQueryInput($event)"
        />
      </label>
      <button type="button" class="og-mini-btn" [disabled]="filtered().length === 0" (click)="exportCsv()">
        <og-icon name="download" [size]="14" />Exportar
      </button>
      @if (categorias().length > 0) {
        <button type="button" class="og-mini-btn" [disabled]="rows().length === 0" (click)="sharingStory.set(true)">
          <og-icon name="instagram" [size]="14" />Compartilhar no Stories
        </button>
        <button type="button" class="og-mini-btn" [disabled]="busy()" (click)="toggleLiberar()">
          <og-icon [name]="releasing() ? 'close' : 'users'" [size]="14" />
          {{ releasing() ? 'Fechar' : 'Liberar vaga' }}
        </button>
        <button type="button" class="og-mini-btn og-mini-btn-primary" [disabled]="busy()" (click)="toggleNova()">
          <og-icon [name]="creating() ? 'close' : 'plus'" [size]="14" />
          {{ creating() ? 'Fechar' : 'Nova inscrição' }}
        </button>
      }
    </og-page-header>

    <div class="og-content">
      @if (feedback(); as fb) {
        <div class="og-banner" [class.win]="fb.ok" role="status">{{ fb.message }}</div>
      }

      @if (creating()) {
        <og-nova-inscricao
          [categorias]="categorias()"
          [uniformConfigs]="uniformConfigs()"
          [categoriaInicial]="categoryFilter()"
          [occupancyByCategory]="occupancyByCategory()"
          [waitlistEnabled]="waitlistEnabled()"
          [busy]="busy()"
          (submitted)="onCreate($event)"
          (cancelled)="toggleNova()"
        />
      }

      @if (releasing()) {
        <og-liberar-vaga
          [categorias]="categorias()"
          [categoriaInicial]="categoryFilter()"
          [occupancyByCategory]="occupancyByCategory()"
          [passes]="spotPasses()"
          [links]="spotPassLinks()"
          [tournamentId]="id()"
          [athleteBaseUrl]="athleteBaseUrl"
          [busy]="busy()"
          (submitted)="onGrantSpotPass($event)"
          (revoked)="onRevokeSpotPass($event)"
          (notifyRequested)="onNotifySpotPass($event)"
          (linkRequested)="onCreateSpotPassLink($event)"
          (linkRevoked)="onRevokeSpotPassLink($event)"
        />
      }

      @if (categorias().length > 1) {
        <div class="og-filter-bar" role="group" aria-label="Filtrar por categoria">
          <button
            type="button"
            class="og-chip"
            [class.active]="categoryFilter() === null"
            [attr.aria-pressed]="categoryFilter() === null"
            (click)="categoryFilter.set(null)"
          >
            Todas ({{ rows().length }})
          </button>
          @for (c of categorias(); track c.id) {
            <button
              type="button"
              class="og-chip"
              [class.active]="categoryFilter() === c.id"
              [attr.aria-pressed]="categoryFilter() === c.id"
              (click)="categoryFilter.set(c.id)"
            >
              {{ c.name }} · {{ countOf(c.id) }}
            </button>
          }
        </div>
      }

      @if (focusedKob(); as c) {
        @if (!loading()) {
          <og-kob-inscricoes-plano [tournamentId]="tournament()?.id ?? id()" [category]="c" [paidCount]="kobPaidCount()" />
        }
      }

      <div class="og-chart-tabs og-insc-tabs" role="group" aria-label="Filtrar por situação">
        @for (t of tabs; track t.id) {
          <button
            type="button"
            [class.active]="tab() === t.id"
            [attr.aria-pressed]="tab() === t.id"
            (click)="tab.set(t.id)"
          >
            {{ t.label }}
            <span class="n" [class]="countTone(t.id)">{{ countForTab(t.id) }}</span>
          </button>
        }
      </div>

      <og-inscricoes-list
        [rows]="filtered()"
        [loading]="loading()"
        [busy]="busy()"
        [busyKey]="busyKey()"
        [openId]="actionsFor()"
        [emptyTitle]="emptyTitle()"
        [emptyHint]="emptyHint()"
        [personHead]="words().listHead"
        [canClear]="hasFilters()"
        (toggled)="toggleActions($event)"
        (action)="onAction($event)"
        (cleared)="clearFilters()"
      />
    </div>

    @if (sharingStory() && tournament(); as t) {
      <og-compartilhar-stories-dialog
        [tournament]="t"
        [rows]="rows()"
        [bases]="shareBases"
        [initialCategoryId]="categoryFilter()"
        (closed)="sharingStory.set(false)"
      />
    }

    @if (pendingConfirm(); as c) {
      <og-confirm-dialog
        [title]="c.title"
        [message]="c.message"
        [confirmLabel]="c.confirmLabel"
        [destructive]="c.destructive ?? true"
        [busy]="busy()"
        [prompt]="c.prompt ?? null"
        (confirmed)="c.run($event)"
        (cancelled)="pendingConfirm.set(null)"
      />
    }
  `,
  styles: `
    .og-insc-search {
      display: flex;
      align-items: center;
      gap: 9px;
      width: 268px;
      /* Os 268px são a largura desejada, não uma exigência: no cabeçalho estreito de
         tablet a busca encolhe junto com as outras ações em vez de empurrar a linha. */
      max-width: 100%;
      height: 38px;
      padding: 0 12px;
      background: var(--nx-surface-0);
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-2);
      color: var(--nx-text-dim);
      transition: border-color var(--nx-d-fast) var(--nx-ease-out);
    }

    @media (pointer: coarse) {
      .og-insc-search {
        height: 44px;
      }
    }

    .og-insc-search:focus-within {
      border-color: var(--nx-line-strong);
    }

    .og-insc-search input {
      flex: 1;
      min-width: 0;
      border: none;
      outline: none;
      background: transparent;
      color: var(--nx-text);
      font-family: var(--nx-font-ui);
      font-size: 13px;
    }

    /* O anel de foco fica na caixa inteira, não só no input sem borda. */
    .og-insc-search:has(input:focus-visible) {
      outline: 2px solid var(--nx-orange-500);
      outline-offset: 2px;
    }

    .og-insc-tabs {
      align-self: flex-start;
    }

    .og-insc-tabs button {
      gap: 7px;
      display: inline-flex;
      align-items: center;
    }

    .og-insc-tabs .n {
      font-family: var(--nx-font-mono);
      font-size: 10px;
      font-weight: 600;
      font-variant-numeric: tabular-nums;
      color: var(--nx-text-dim);
    }

    .og-insc-tabs button.active .n {
      color: var(--nx-text);
    }

    /* Contador colorido só onde há trabalho parado — é o que substituiu os cards de KPI. */
    .og-insc-tabs .n.warn {
      color: var(--nx-pending);
    }

    .og-insc-tabs .n.check {
      color: var(--nx-orange-500);
    }

    .og-insc-tabs .n.danger {
      color: var(--nx-live);
    }
  `,
})
export class InscricoesComponent {
  readonly id = input<string>('');
  /** Vem do deep-link da notificação (`?registrationId=...`) — abre e rola até a linha. */
  readonly registrationId = input<string>('');

  private readonly injector = inject(Injector);

  protected readonly tabs = INSCRICAO_TABS;
  protected readonly tab = signal<InscricaoTab>('todos');
  protected readonly categoryFilter = signal<string | null>(null);
  protected readonly query = signal('');

  protected readonly loading = signal(true);
  protected readonly busy = signal(false);
  /** Qual ação/inscrição está processando (`'confirm:<id>'` etc.) — o botão certo mostra spinner. */
  protected readonly busyKey = signal<string | null>(null);
  protected readonly actionsFor = signal<string | null>(null);
  /** Formulário de inscrição criada pelo organizador aberto. */
  protected readonly creating = signal(false);
  /** Painel de liberar vaga aberto. */
  protected readonly releasing = signal(false);
  /** Diálogo "Compartilhar no Stories" aberto. */
  protected readonly sharingStory = signal(false);
  protected readonly feedback = signal<{ ok: boolean; message: string } | null>(null);
  protected readonly pendingConfirm = signal<PendingConfirm | null>(null);
  protected readonly tournament = signal<OrganizerTournament | null>(null);
  /** Inscrições cruas do listener. As linhas da tela saem daqui + torneio + contatos, que
   *  chegam em momentos diferentes: quem chegar depois só remonta as linhas, sem nova ida à rede. */
  private readonly inscriptions = signal<TournamentInscription[]>([]);
  private readonly contacts = signal<ReadonlyMap<string, AthleteContact>>(new Map());
  /** Pares de "possível duplicado" — vêm do mesmo callable dos contatos (é ele que lê o
   *  cadastro de cada inscrito). */
  private readonly twinPairs = signal<readonly TwinRegistrationPair[]>([]);
  protected readonly rows = computed<InscricaoRow[]>(() =>
    buildInscricaoRows(this.inscriptions(), this.tournament(), this.contacts(), this.twinPairs()),
  );

  /** Uids que a última busca de contatos já cobriu — ver `scheduleContactsRefresh`. */
  private readonly knownContactUids = new Set<string>();
  private contactsTimer: ReturnType<typeof setTimeout> | null = null;
  /** O deep link abre a gaveta UMA vez: reabrir a cada inscrição que entra roubaria o clique
   *  do organizador no meio da operação. */
  private deepLinkOpened = false;

  protected readonly categorias = computed(() => this.tournament()?.categories ?? []);

  /** Categoria em foco: a filtrada ou a única do torneio. */
  private readonly focusedCategory = computed(() => {
    const categorias = this.categorias();
    return categorias.length === 1 ? categorias[0]! : (categorias.find((c) => c.id === this.categoryFilter()) ?? null);
  });
  /** A mesma, só quando é de Rei/Rainha da Praia. */
  protected readonly focusedKob = computed(() => {
    const category = this.focusedCategory();
    return isKingOfBeachCategory(category) ? category : null;
  });
  protected readonly words = computed(() => inscricoesWords(isAthleteList(this.categorias(), this.focusedCategory())));
  protected readonly kobPaidCount = computed(() =>
    countBracketEligible(this.inscriptions().filter((i) => i.categoryId === this.focusedKob()?.id)),
  );

  /** Exigência de uniforme por categoria — mesma fonte da tela de Uniformes, com a herança
   *  das flags da raiz resolvida. */
  protected readonly uniformConfigs = computed(() => uniformCategoryConfigs(this.tournament()));

  protected readonly waitlistEnabled = computed(() => this.tournament()?.waitlistEnabled ?? true);

  /** Passes de vaga do torneio, ao vivo: o atleta usa o dele do outro lado, e a lista precisa
   *  dizer "inscrição feita" sem o organizador recarregar a tela. */
  protected readonly spotPasses = signal<readonly TournamentSpotPass[]>([]);

  /** Links de vaga ao portador, ao vivo: o contador cai do outro lado, quando alguém resgata. */
  protected readonly spotPassLinks = signal<readonly TournamentSpotPassLink[]>([]);

  /** O link é para o atleta abrir — vai para o portal dele, não para o painel. */
  protected readonly athleteBaseUrl = environment.athleteAppUrl;

  /** Destinos do link de inscrição do Stories — a mesma regra do "Compartilhar" do torneio. */
  protected readonly shareBases = {
    siteBaseUrl: environment.publicSiteUrl,
    athleteBaseUrl: environment.athleteAppUrl,
  };

  /** Vagas ocupadas por categoria, pela MESMA regra do servidor: 1 inscrição = 1 vaga, e a fila
   *  de espera não ocupa nada. Serve só pra tela antecipar a lotação — a decisão é da CF. */
  protected readonly occupancyByCategory = computed<Record<string, number>>(() => {
    const counts: Record<string, number> = {};
    for (const row of this.rows()) {
      if (row.categoriaId == null || row.pay === 'espera') continue;
      counts[row.categoriaId] = (counts[row.categoriaId] ?? 0) + 1;
    }
    return counts;
  });

  protected readonly headerSubtitle = computed(() => {
    const t = this.tournament();
    if (!t) return '';
    // Com uma categoria de atletas em foco, o total é o dela: somar duplas viraria "atletas".
    const focused = this.focusedKob();
    const n = focused ? this.countOf(focused.id) : this.rows().length;
    return `${t.name} · ${this.words().count(n)}`;
  });

  /** Recorte por categoria e busca — a base sobre a qual as abas contam. Sem isso, o número da
   *  aba diria "9 pendentes" enquanto a categoria filtrada tem só 2. */
  private readonly scoped = computed<InscricaoRow[]>(() => {
    const cat = this.categoryFilter();
    const q = normalizeSearch(this.query());
    return this.rows().filter(
      (r) => (cat === null || r.categoriaId === cat) && (q === '' || r.search.includes(q)),
    );
  });

  protected readonly filtered = computed<InscricaoRow[]>(() => {
    const tab = this.tab();
    return this.scoped().filter((r) => this.matchesTab(r, tab));
  });

  protected readonly hasFilters = computed(
    () => this.tab() !== 'todos' || this.categoryFilter() !== null || this.query().trim() !== '',
  );

  protected readonly emptyTitle = computed(() => {
    if (this.rows().length === 0) return this.words().emptyTitle;
    const q = this.query().trim();
    if (q !== '' && this.scoped().length === 0) return `Nada encontrado para “${q}”`;
    return `Nenhuma inscrição em “${this.tabLabel(this.tab())}”`;
  });

  protected readonly emptyHint = computed(() => {
    if (this.rows().length === 0) return this.words().emptyHint;
    const q = this.query().trim();
    if (q !== '' && this.scoped().length === 0) return this.words().notFoundHint;
    return 'Troque de situação ou limpe os filtros para ver as outras inscrições.';
  });

  constructor() {
    // Um efeito por torneio: encerra o listener anterior no `onCleanup` (listener aberto
    // continua recebendo mudanças — e cobrando por elas).
    effect((onCleanup) => {
      const tid = this.id();
      this.tournament.set(null);
      this.inscriptions.set([]);
      this.contacts.set(new Map());
      this.twinPairs.set([]);
      this.knownContactUids.clear();
      this.deepLinkOpened = false;
      this.categoryFilter.set(null);
      this.query.set('');
      this.tab.set('todos');
      this.sharingStory.set(false);
      if (!tid) {
        this.loading.set(false);
        return;
      }
      this.loading.set(true);
      void this.loadTournament(tid);
      const stop = watchInscriptions(
        tid,
        (inscriptions) => this.onInscriptions(tid, inscriptions),
        (error) => this.onLoadError(error),
      );
      const stopPasses = watchTournamentSpotPasses(
        tid,
        (passes) => this.spotPasses.set(passes),
        // Passe é acessório da tela: sem ele a lista de inscrições segue inteira.
        () => this.spotPasses.set([]),
      );
      const stopLinks = watchTournamentSpotPassLinks(
        tid,
        (links) => this.spotPassLinks.set(links),
        () => this.spotPassLinks.set([]),
      );
      onCleanup(() => {
        stop();
        stopPasses();
        stopLinks();
        this.cancelContactsRefresh();
      });
    });
  }

  /** O doc do torneio não muda enquanto as inscrições entram (categorias, modo de pagamento):
   *  uma leitura na abertura basta, e a lista não espera por ela pra aparecer. */
  private async loadTournament(tid: string): Promise<void> {
    try {
      const tournament = await getTournament(tid);
      if (this.id() === tid) this.tournament.set(tournament);
    } catch (error) {
      this.onLoadError(error);
    }
  }

  /** Cada emissão do listener: a primeira fecha o esqueleto, e as seguintes chegam sozinhas —
   *  inscrição nova, pagamento confirmado e pedido de cancelamento aparecem sem recarregar. */
  private onInscriptions(tid: string, inscriptions: TournamentInscription[]): void {
    this.inscriptions.set(inscriptions);
    this.loading.set(false);
    this.openFromDeepLink();
    this.scheduleContactsRefresh(tid, inscriptionUids(inscriptions));
  }

  private onLoadError(error: unknown): void {
    this.loading.set(false);
    this.feedback.set({
      ok: false,
      message: (error as Error)?.message || 'Não foi possível carregar as inscrições.',
    });
  }

  /** Contato vem de um callable à parte (`users` é fechado, `public_profiles` é sem PII), então
   *  fica FORA do listener: é buscado quando a lista chega e, depois, só quando aparece atleta
   *  que a última busca não cobria — a rajada de inscrições que entra junta vira uma chamada só.
   *  Sem esse recorte, cada inscrição nova custaria uma invocação de Cloud Function. */
  private scheduleContactsRefresh(tid: string, uids: readonly string[]): void {
    if (this.contactsTimer != null) return;
    const delay = contactsRefreshDelay(uids, this.knownContactUids, CONTACTS_COALESCE_MS);
    if (delay == null) return;
    this.contactsTimer = setTimeout(() => {
      this.contactsTimer = null;
      void this.loadContacts(tid);
    }, delay);
  }

  private async loadContacts(tid: string): Promise<void> {
    // A cobertura é marcada no DISPARO: o callable devolve os contatos das inscrições que
    // existiam no servidor naquele instante, e quem entrar depois segue "não perguntado".
    const asked = inscriptionUids(this.inscriptions());
    const { contacts, twinPairs } = await fetchAthleteContacts(tid);
    if (this.id() !== tid) return;
    for (const uid of asked) this.knownContactUids.add(uid);
    // Mescla em vez de substituir: o callable engole o próprio erro e volta vazio, e uma falha
    // na atualização não pode apagar os contatos que já estavam na tela.
    this.contacts.set(new Map([...this.contacts(), ...contacts]));
    // Os pares, ao contrário, vêm inteiros a cada busca (o servidor compara o torneio todo):
    // substitui, e só a falha (`null`) mantém o que já estava.
    if (twinPairs) this.twinPairs.set(twinPairs);
  }

  private cancelContactsRefresh(): void {
    if (this.contactsTimer != null) clearTimeout(this.contactsTimer);
    this.contactsTimer = null;
  }

  /** Notificação de nova inscrição/pagamento/cancelamento leva direto pra dupla — expande a
   *  gaveta de ações e rola até ela, sem depender de o organizador achá-la na lista. */
  private openFromDeepLink(): void {
    const target = this.registrationId();
    if (this.deepLinkOpened || !target || !this.rows().some((r) => r.id === target)) return;
    this.deepLinkOpened = true;
    this.actionsFor.set(target);
    afterNextRender(
      () => document.getElementById(`insc-drawer-${target}`)?.scrollIntoView({ behavior: 'smooth', block: 'center' }),
      { injector: this.injector },
    );
  }

  private matchesTab(r: InscricaoRow, tab: InscricaoTab): boolean {
    if (tab === 'todos') return true;
    if (tab === 'cancelamento') return r.cancelPending;
    return r.pay === tab;
  }

  private tabLabel(tab: InscricaoTab): string {
    return INSCRICAO_TABS.find((t) => t.id === tab)?.label ?? tab;
  }

  protected countForTab(tab: InscricaoTab): number {
    return this.scoped().filter((r) => this.matchesTab(r, tab)).length;
  }

  /** Contador ganha cor só quando aponta trabalho parado — e só na aba que não está ativa,
   *  porque a ativa já tem o próprio destaque. */
  protected countTone(tab: InscricaoTab): string {
    if (this.countForTab(tab) === 0) return '';
    if (tab === 'pendente') return 'warn';
    if (tab === 'conferir') return 'check';
    if (tab === 'cancelamento') return 'danger';
    return '';
  }

  protected countOf(categoryId: string): number {
    return this.rows().filter((r) => r.categoriaId === categoryId).length;
  }

  protected onQueryInput(event: Event): void {
    this.query.set((event.target as HTMLInputElement).value);
    this.actionsFor.set(null);
  }

  protected clearFilters(): void {
    this.tab.set('todos');
    this.categoryFilter.set(null);
    this.query.set('');
  }

  protected toggleActions(id: string): void {
    this.actionsFor.update((cur) => (cur === id ? null : id));
  }

  protected toggleNova(): void {
    this.creating.update((cur) => !cur);
    this.feedback.set(null);
  }

  protected toggleLiberar(): void {
    this.releasing.update((cur) => !cur);
    this.feedback.set(null);
  }

  /** Libera a vaga nominal. Nada é inscrito aqui: o teto da categoria só sobe quando o atleta
   *  se inscrever, então a tela não recarrega o torneio como o "Nova inscrição" faz. */
  protected onGrantSpotPass(form: LiberarVagaSubmit): void {
    const categoriaNome = this.categorias().find((c) => c.id === form.categoryId)?.name ?? 'categoria';
    void this.run(
      'grant-pass',
      () =>
        grantTournamentSpotPass({
          tournamentId: this.id(),
          categoryId: form.categoryId,
          athleteUid: form.athleteUid,
        }),
      (result) => {
        const base = result.alreadyGranted
          ? `${form.athleteName} já tinha vaga liberada em ${categoriaNome}.`
          : `Vaga liberada para ${form.athleteName} em ${categoriaNome}.`;
        // Dizer "foi avisado" sem saber era o pior desfecho: o organizador ia embora achando
        // que o recado saiu, e o atleta nunca soube da vaga.
        return result.notified
          ? `${base} O aviso foi enviado.`
          : `${base} Não foi possível avisar pelo app — copie o link e mande para o atleta.`;
      },
    );
  }

  /** Reenvia o aviso. A callable de liberar é idempotente: devolve o passe e avisa de novo. */
  protected onNotifySpotPass(pass: TournamentSpotPass): void {
    void this.run(
      'notify-pass',
      () =>
        grantTournamentSpotPass({
          tournamentId: this.id(),
          categoryId: pass.categoryId,
          athleteUid: pass.athleteUid,
        }),
      (result) =>
        result.notified
          ? `Aviso reenviado para ${pass.athleteName}.`
          : `${pass.athleteName} não tem notificação ativa — copie o link e mande para ele.`,
    );
  }

  protected onRevokeSpotPass(passId: string): void {
    void this.run('revoke-pass', () => revokeTournamentSpotPass(passId), 'Vaga liberada revogada.');
  }

  /** O link nasce sem dono: quem resgatar vira dono de uma vaga nominal. */
  protected onCreateSpotPassLink(form: LiberarVagaLinkSubmit): void {
    const nome = this.categorias().find((c) => c.id === form.categoryId)?.name ?? 'categoria';
    void this.run(
      'create-link',
      () =>
        createSpotPassLink({
          tournamentId: this.id(),
          categoryId: form.categoryId,
          spots: form.spots,
          expiresInHours: form.expiresInHours,
        }),
      (result) =>
        `Link criado com ${result.spots} ${result.spots === 1 ? 'vaga' : 'vagas'} em ` +
        `${nome}. Copie e mande no grupo.`,
    );
  }

  protected onRevokeSpotPassLink(linkId: string): void {
    void this.run(
      'revoke-link',
      () => revokeSpotPassLink(linkId),
      'Link fechado. As vagas já resgatadas continuam de pé.',
    );
  }

  /** A inscrição pode nascer de dois jeitos, e o organizador precisa saber qual aconteceu:
   *  dupla nova na lista, ou a reserva que um dos atletas já tinha, agora fechada — sem esse
   *  aviso ele procura uma linha nova que não existe. */
  protected onCreate(form: NovaInscricaoSubmit): void {
    const categoria = this.categorias().find((c) => c.id === form.categoryId);
    const categoriaNome = categoria?.name ?? 'categoria';
    const unit = participantUnit(categoria?.teamSize, { capitalized: true });
    void this.run(
      'create',
      async () => {
        const result = await createTeamRegistration({
          tournamentId: this.id(),
          categoryId: form.categoryId,
          athleteUids: form.athleteUids,
          markAsPaid: form.markAsPaid,
          uniforms: form.uniforms,
          teamName: form.teamName,
          allowCapacityExpansion: form.allowCapacityExpansion,
        });
        this.creating.set(false);
        // O teto vive no doc do torneio, que é lido uma vez na abertura da tela: sem recarregar,
        // a categoria continuaria "lotada" no formulário depois de a vaga já ter sido aberta.
        if (result.capacityExpanded) await this.loadTournament(this.id());
        return result;
      },
      (result) => {
        const base = isKingOfBeachCategory(categoria)
          ? `Inscrição feita em ${categoriaNome}.`
          : result.merged
          ? `${unit} fechada em ${categoriaNome} sobre a inscrição que o atleta já tinha.`
          : `${unit} inscrita em ${categoriaNome}.`;
        if (result.capacityExpanded) {
          return `${base} A categoria passou de ${result.capacityFrom} para ${result.capacityTo} vagas.`;
        }
        return result.waitlist ? `${base} A categoria está lotada: entrou na lista de espera.` : base;
      },
    );
  }

  /** Atleta única da inscrição no Rei/Rainha da Praia, no gênero da categoria; senão `null`. */
  private soloGender(row: InscricaoRow): 'female' | 'male' | null {
    const category = this.categorias().find((c) => c.id === row.categoriaId);
    if (!category || !isKingOfBeachCategory(category)) return null;
    return category.gender === 'female' ? 'female' : 'male';
  }

  private vacancyOwner(row: InscricaoRow): string {
    const gender = this.soloGender(row);
    return gender === null ? 'a dupla' : gender === 'female' ? 'a atleta' : 'o atleta';
  }

  private declaredBy(row: InscricaoRow): string {
    const gender = this.soloGender(row);
    return gender === null ? 'dos atletas' : gender === 'female' ? 'da atleta' : 'do atleta';
  }

  protected onAction(a: InscricaoAction): void {
    const { kind, row, note, athleteUid } = a;
    switch (kind) {
      case 'confirm':
        if (athleteUid) {
          const athleteName = row.athletes.find((ath) => ath.uid === athleteUid)?.name ?? row.name;
          void this.run(
            `confirm:${row.id}:${athleteUid}`,
            () => confirmRegistrationPayment(row.id, athleteUid),
            (result) =>
              result.outcome === 'partial'
                ? `Pagamento de ${athleteName} confirmado. Aguardando o restante da dupla/equipe.`
                : `Pagamento de ${athleteName} confirmado. Inscrição de ${row.name} paga.`,
          );
          return;
        }
        void this.run(`confirm:${row.id}`, () => confirmRegistrationPayment(row.id), `Pagamento de ${row.name} confirmado.`);
        return;
      case 'resend':
        void this.run(`resend:${row.id}`, () => resendRegistrationPayment(row.id), `Cobrança reenviada pra ${row.name}.`);
        return;
      // Desfazer a baixa não apaga a inscrição nem libera a vaga, mas mexe em dinheiro
      // (sai da arrecadação) e o atleta é avisado — vale a confirmação.
      case 'revert-payment': {
        if (athleteUid) {
          const athleteName = row.athletes.find((ath) => ath.uid === athleteUid)?.name ?? row.name;
          this.pendingConfirm.set({
            title: 'Desfazer confirmação',
            message:
              `A confirmação de pagamento de ${athleteName} é desfeita; o resto da dupla/equipe ` +
              'não é afetado. O atleta é avisado.',
            confirmLabel: 'Desfazer confirmação',
            destructive: false,
            run: () =>
              void this.run(
                `revert-payment:${row.id}:${athleteUid}`,
                () => revertRegistrationPayment(row.id, athleteUid),
                `Confirmação de ${athleteName} desfeita.`,
              ),
          });
          return;
        }
        this.pendingConfirm.set({
          title: 'Reverter pagamento',
          message:
            `A confirmação de pagamento de ${row.name} é desfeita e a inscrição volta ao ` +
            `estado anterior. A vaga continua com ${this.vacancyOwner(row)}; o valor sai da arrecadação do ` +
            'torneio e o atleta é avisado.',
          confirmLabel: 'Reverter pagamento',
          destructive: false,
          run: () =>
            void this.run(
              `revert-payment:${row.id}`,
              () => revertRegistrationPayment(row.id),
              (result) => revertedMessage(row.name, result.outcome, this.declaredBy(row)),
            ),
        });
        return;
      }
      case 'waitlist':
        void this.run(`waitlist:${row.id}`, () => moveToWaitlist(row.id), `${row.name} movido pra lista de espera.`);
        return;
      case 'qualify-move':
        this.confirmQualifyMove(row);
        return;
      case 'cancel-decline':
        void this.run(
          `cancel-decline:${row.id}`,
          () => respondCancellationRequest(row.id, false, note ?? ''),
          `Pedido de ${row.name} recusado. A inscrição foi mantida.`,
        );
        return;
      // A inscrição é DELETADA: o motivo escrito aqui é a única explicação que o atleta
      // recebe por perder a vaga (chega como notificação) — por isso é obrigatório.
      case 'remove':
        this.pendingConfirm.set({
          title: 'Remover da categoria',
          message:
            `${row.name} sai da categoria ${row.categoria} e a vaga é liberada. Não dá pra desfazer.` +
            (row.pay === 'pago' ? ' A nexaGO não estorna o valor — combine a devolução direto com o atleta.' : ''),
          confirmLabel: 'Remover',
          prompt: {
            label: 'Motivo para o atleta',
            placeholder: 'Explique por que a inscrição está sendo removida',
            minLength: 10,
            helper: 'Mínimo de 10 caracteres. O atleta recebe este texto por notificação.',
          },
          run: (description) =>
            void this.run(
              `remove:${row.id}`,
              () => removeFromCategory(row.id, description),
              `${row.name} removido da categoria. O motivo foi enviado ao atleta.`,
            ),
        });
        return;
      // Aprovar = remover a inscrição e liberar a vaga. Sem estorno: a devolução é
      // combinada fora da plataforma, e o diálogo repete isso antes do clique final.
      case 'cancel-approve':
        this.pendingConfirm.set({
          title: 'Aprovar o cancelamento',
          message: `A inscrição de ${row.name} sai e a vaga é liberada. A nexaGO não estorna o valor — combine a devolução direto com o atleta.`,
          confirmLabel: 'Aprovar e liberar vaga',
          run: () =>
            void this.run(
              `cancel-approve:${row.id}`,
              () => respondCancellationRequest(row.id, true, note ?? ''),
              `Cancelamento de ${row.name} aprovado. Combine a devolução do valor com o atleta.`,
            ),
        });
        return;
    }
  }

  /** Confirmação da troca de lado: destino, vagas ocupadas lá e a diferença de taxa quando a
   *  dupla já pagou — o valor pago fica como está e o organizador acerta a diferença à mão. */
  private confirmQualifyMove(row: InscricaoRow): void {
    const move = row.qualifyMove;
    const tournament = this.tournament();
    if (!move || !tournament) return;
    const target = tournament.categories.find((c) => c.id === move.toCategoryId);
    const mainId = move.toSide === 'main' ? move.toCategoryId : row.categoriaId;
    const occupied = this.inscriptions().filter(
      (i) => i.categoryId === move.toCategoryId && i.paymentStatus !== 'waitlist',
    ).length;
    const confirm = qualifySideMoveConfirm({
      teamName: row.name,
      toSide: move.toSide,
      mainName: tournament.categories.find((c) => c.id === mainId)?.name ?? row.categoria,
      capacity: target?.maxTeams ?? null,
      occupied,
      paidAmount: row.paidAmount,
      targetFee: target?.entryFee ?? 0,
    });
    this.pendingConfirm.set({
      ...confirm,
      destructive: false,
      run: () =>
        void this.run(
          `qualify-move:${row.id}`,
          () => moveQualifySide(row.id),
          (result) =>
            result.toSide === 'qualify'
              ? `${row.name} agora joga o qualify.`
              : `${row.name} entrou direto na chave principal.`,
        ),
    });
  }

  /** `okMessage` aceita função porque nem toda ação sabe o resultado antes de rodar — criar
   *  inscrição, por exemplo, só descobre no retorno se fundiu com uma reserva existente. */
  private async run<T>(
    key: string,
    action: () => Promise<T>,
    okMessage: string | ((result: T) => string),
  ): Promise<void> {
    this.busy.set(true);
    this.busyKey.set(key);
    this.feedback.set(null);
    try {
      const result = await action();
      this.pendingConfirm.set(null);
      this.feedback.set({
        ok: true,
        message: typeof okMessage === 'function' ? okMessage(result) : okMessage,
      });
      // Sem recarga manual: o que a ação gravou volta pelo listener — e a lista para de piscar
      // o esqueleto inteiro a cada pagamento confirmado.
      this.actionsFor.set(null);
    } catch (e) {
      this.pendingConfirm.set(null);
      this.feedback.set({ ok: false, message: (e as Error).message || 'Operação falhou.' });
    } finally {
      this.busy.set(false);
      this.busyKey.set(null);
    }
  }

  /** Exporta o que está na tela (mesmos filtros e busca), separado por `;` e com BOM — é assim
   *  que o Excel em pt-BR abre o arquivo já nas colunas certas e com acento. */
  protected exportCsv(): void {
    const head = [
      this.words().csvHead,
      'Atletas',
      'Nomes completos',
      'E-mails',
      'Telefones',
      'Categoria',
      'Inscrita em',
      'Pagamento',
      'Termo de imagem',
      'Cancelamento',
    ];
    const lines = this.filtered().map((r) => [
      r.name,
      r.athletes.map((a) => a.name).join(' | '),
      // Mesmo separador e MESMA ordem da coluna "Atletas": quem lê a planilha casa nome, e-mail
      // e telefone com o atleta pela posição, então o dado que falta ocupa a posição com '—'.
      r.athletes.map((a) => a.fullName || '—').join(' | '),
      r.athletes.map((a) => a.email || '—').join(' | '),
      r.athletes.map((a) => (a.phone ? formatPhoneBR(a.phone) : '—')).join(' | '),
      r.categoria,
      r.dateLong,
      PAY_LABEL[r.pay] + (r.payNote ? ` (${r.payNote})` : ''),
      LGPD_LABEL[r.lgpd],
      r.cancelPending ? `Solicitado${r.cancelReason ? `: ${r.cancelReason}` : ''}` : '',
    ]);
    const csv = [head, ...lines].map((cols) => cols.map(csvCell).join(';')).join('\r\n');
    const name = this.tournament()?.name ?? 'torneio';
    const slug = normalizeSearch(name).replace(/[^a-z0-9]+/g, '-').replace(/(^-|-$)/g, '') || 'torneio';
    downloadFile(`inscricoes-${slug}.csv`, new Blob(['\uFEFF' + csv], { type: 'text/csv;charset=utf-8;' }));
    this.feedback.set({ ok: true, message: `${lines.length} inscrições exportadas.` });
  }
}

/** O estado pra onde a inscrição volta depende do que havia ANTES da baixa (declaração dos
 *  atletas, fila, parcela já paga) — quem sabe isso é o servidor, então a mensagem segue o
 *  `outcome` dele em vez de adivinhar pela linha na tela. */
function revertedMessage(name: string, outcome: string | undefined, declaredBy: string): string {
  const base = `Pagamento de ${name} revertido.`;
  switch (outcome) {
    case 'toVerify':
      return `${base} A inscrição voltou para “A conferir” — a declaração ${declaredBy} continua valendo.`;
    case 'waitlist':
      return `${base} A inscrição voltou para a lista de espera.`;
    case 'paid':
      return `${base} A inscrição voltou ao pagamento que já constava antes da confirmação.`;
    default:
      return `${base} A inscrição voltou para “Pendente”.`;
  }
}

/** Uids de todo mundo que está inscrito — a lista que a busca de contatos precisa cobrir. */
function inscriptionUids(inscriptions: readonly TournamentInscription[]): string[] {
  const uids = new Set<string>();
  for (const insc of inscriptions) for (const p of insc.participants) if (p.uid) uids.add(p.uid);
  return [...uids];
}

function csvCell(value: string): string {
  return /[";\r\n]/.test(value) ? `"${value.replace(/"/g, '""')}"` : value;
}

function downloadFile(filename: string, blob: Blob): void {
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = filename;
  a.click();
  URL.revokeObjectURL(url);
}
