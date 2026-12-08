import {
  ChangeDetectionStrategy,
  Component,
  DestroyRef,
  computed,
  effect,
  inject,
  signal,
  untracked,
} from '@angular/core';
import { ActivatedRoute, Router, RouterLink } from '@angular/router';
import { AuthService } from '../auth/auth.service';
import { persistRedirectIntent } from '../auth/redirect-intent';
import { AtPanelShellComponent } from '../painel/at-panel-shell.component';
import { RAFFLE_API } from './data/raffle-api';
import { RaffleEntryCardComponent } from './raffle-entry-card.component';
import { RafflePrizesComponent } from './raffle-prizes.component';
import { RaffleResultComponent } from './raffle-result.component';
import {
  VIEW_STATE_LABELS,
  countdownLabel,
  formatDayTime,
  formatLuckyNumber,
  heroImage,
  isValidRaffleId,
  joinErrorReason,
  joinReadiness,
  missingLabel,
  myWinnings,
  parseInstagramInput,
  prizesSummary,
  raffleErrorMessage,
  raffleReturnPath,
  raffleViewState,
  requirementRows,
  resolveRaffleRef,
  type RequirementAction,
} from './raffle.logic';
import type { Raffle, RaffleEligibility, RaffleEntry } from './raffle.model';

/** A contagem regressiva anda de minuto em minuto: mais que isso só gasta render. */
const CLOCK_TICK_MS = 30_000;

const ACTIONS: Readonly<Record<RequirementAction, { link: string; label: string }>> = {
  profile: { link: '/perfil', label: 'Completar cadastro' },
  phone: { link: '/perfil', label: 'Verificar telefone' },
  tournaments: { link: '/torneios', label: 'Ver torneios' },
  bookings: { link: '/reservar', label: 'Reservar quadra' },
  sports: { link: '/perfil/esportes', label: 'Meus esportes' },
};

/**
 * `/sorteios/:raffleId` — o link público do sorteio nexaGO. Abre SEM login: o visitante vê prêmios,
 * requisitos, prazo e resultado; "Quero participar" leva ao cadastro e volta para cá com o `?ref=`
 * do amigo preservado (na URL e na sessão). Logado, mostra o que já cumpre (`getRaffleEligibility`),
 * pede as confirmações e entra (`joinRaffle`); quem já entrou vê o número da sorte e o convite.
 */
@Component({
  selector: 'app-raffle-detail',
  imports: [RouterLink, AtPanelShellComponent, RafflePrizesComponent, RaffleResultComponent, RaffleEntryCardComponent],
  templateUrl: './raffle-detail.component.html',
  styleUrl: './raffle-detail.component.scss',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class RaffleDetailComponent {
  private readonly api = inject(RAFFLE_API);
  private readonly auth = inject(AuthService);
  private readonly router = inject(Router);
  private readonly destroyRef = inject(DestroyRef);

  private readonly route = inject(ActivatedRoute).snapshot;
  protected readonly raffleId = this.route.paramMap.get('raffleId') ?? '';
  private readonly ref = isValidRaffleId(this.raffleId)
    ? resolveRaffleRef(this.raffleId, this.route.queryParamMap.get('ref'))
    : null;

  /** `undefined` = carregando; `null` = não existe (ou ainda é rascunho). */
  protected readonly raffle = signal<Raffle | null | undefined>(undefined);
  protected readonly loadError = signal<string | null>(null);
  private readonly now = signal(Date.now());

  protected readonly eligibility = signal<RaffleEligibility | null>(null);
  protected readonly eligibilityLoading = signal(false);
  protected readonly eligibilityError = signal<string | null>(null);
  private readonly joinedEntry = signal<RaffleEntry | null>(null);
  /** De quem é a checagem carregada (ou pedida): troca de conta relê, o relógio não. */
  private eligibilityUid: string | null = null;

  protected readonly confirmed = signal<ReadonlySet<string>>(new Set());
  protected readonly instagram = signal('');
  protected readonly joining = signal(false);
  protected readonly joinError = signal<string | null>(null);
  protected readonly justJoined = signal(false);

  protected readonly uid = computed(() => this.auth.user()?.uid ?? null);
  protected readonly guest = computed(() => this.auth.authReady() && !this.auth.isAuthenticated());
  protected readonly accountLabel = computed(() => this.auth.user()?.displayName?.trim() || 'Atleta');

  protected readonly state = computed(() => {
    const raffle = this.raffle();
    return raffle ? raffleViewState(raffle, this.now()) : null;
  });
  protected readonly stateLabel = computed(() => {
    const state = this.state();
    return state ? VIEW_STATE_LABELS[state] : '';
  });
  protected readonly hero = computed(() => {
    const raffle = this.raffle();
    return raffle ? heroImage(raffle) : null;
  });
  protected readonly summary = computed(() => {
    const raffle = this.raffle();
    return raffle ? prizesSummary(raffle.prizes) : '';
  });
  protected readonly countdown = computed(() => {
    const raffle = this.raffle();
    return raffle ? countdownLabel(raffle.closesAtMs, this.now()) : null;
  });
  protected readonly entrants = computed(() => (this.raffle()?.entrantCount ?? 0).toLocaleString('pt-BR'));
  protected readonly drawAtLabel = computed(() => {
    const drawAt = this.raffle()?.drawAtMs;
    return drawAt ? formatDayTime(drawAt) : null;
  });

  protected readonly entry = computed(() => this.joinedEntry() ?? this.eligibility()?.entry ?? null);
  protected readonly rows = computed(() =>
    requirementRows(this.raffle()?.requirements ?? [], this.eligibility()?.checks ?? null),
  );
  protected readonly readiness = computed(() =>
    joinReadiness(
      this.raffle()?.requirements ?? [],
      this.eligibility()?.checks ?? [],
      this.confirmed(),
      this.instagram(),
    ),
  );
  protected readonly missingText = computed(() => missingLabel(this.readiness().missing));
  /** Logado, aberto e ainda fora: a lista vira checklist com o botão de entrar. */
  protected readonly canJoin = computed(
    () => this.state() === 'open' && !!this.uid() && !!this.eligibility() && !this.entry(),
  );
  protected readonly wins = computed(() => {
    const raffle = this.raffle();
    return raffle ? myWinnings(raffle, this.uid()) : [];
  });

  protected readonly actions = ACTIONS;
  protected readonly lucky = formatLuckyNumber;

  constructor() {
    this.watchRaffle();
    const tick = setInterval(() => this.now.set(Date.now()), CLOCK_TICK_MS);
    this.destroyRef.onDestroy(() => clearInterval(tick));

    // Com sessão e o sorteio carregado (fora de cancelado): requisitos do atleta e a entrada dele.
    effect(() => {
      const uid = this.uid();
      const raffle = this.raffle();
      const state = this.state();
      if (!uid || !raffle || state === 'cancelled' || state === 'unavailable') return;
      untracked(() => {
        if (this.eligibilityUid === uid) return;
        this.eligibilityUid = uid;
        this.eligibility.set(null);
        this.joinedEntry.set(null);
        void this.loadEligibility();
      });
    });

    effect(() => {
      const uid = this.uid();
      if (!uid || !this.api) return;
      untracked(() => void this.prefillInstagram(uid));
    });
  }

  private watchRaffle(): void {
    if (!isValidRaffleId(this.raffleId)) {
      this.raffle.set(null);
      return;
    }
    if (!this.api) {
      this.loadError.set('O sorteio não está disponível por aqui agora.');
      return;
    }
    let stop: (() => void) | null = null;
    let destroyed = false;
    this.destroyRef.onDestroy(() => {
      destroyed = true;
      stop?.();
    });
    this.api
      .watchRaffle(
        this.raffleId,
        (raffle) => {
          this.loadError.set(null);
          this.raffle.set(raffle);
        },
        (e) => this.onWatchError(e),
      )
      .then((unsubscribe) => (destroyed ? unsubscribe() : (stop = unsubscribe)))
      .catch((e: unknown) => this.onWatchError(e));
  }

  /** Rascunho nega a leitura (rules): para quem abre o link, é o mesmo que não existir. */
  private onWatchError(error: unknown): void {
    const code = (error as { code?: unknown } | null)?.code;
    if (code === 'permission-denied') {
      this.raffle.set(null);
      return;
    }
    if (this.raffle() === undefined) {
      this.loadError.set(raffleErrorMessage(error, 'Não foi possível carregar o sorteio. Tente de novo.'));
    }
  }

  private async loadEligibility(): Promise<void> {
    if (!this.api) return;
    this.eligibilityLoading.set(true);
    this.eligibilityError.set(null);
    try {
      this.eligibility.set(await this.api.getEligibility(this.raffleId));
    } catch (e) {
      this.eligibilityError.set(raffleErrorMessage(e, 'Não foi possível conferir seus requisitos.'));
    } finally {
      this.eligibilityLoading.set(false);
    }
  }

  private async prefillInstagram(uid: string): Promise<void> {
    try {
      const handle = await this.api?.fetchInstagramHandle(uid);
      if (handle && !this.instagram()) this.instagram.set(handle.startsWith('@') ? handle : `@${handle}`);
    } catch {
      /* só pré-preenche: sem o perfil, o atleta digita */
    }
  }

  protected retryEligibility(): void {
    this.eligibility.set(null);
    void this.loadEligibility();
  }

  protected reload(): void {
    location.reload();
  }

  protected toggleConfirmed(requirementId: string, checked: boolean): void {
    this.confirmed.update((current) => {
      const next = new Set(current);
      if (checked) next.add(requirementId);
      else next.delete(requirementId);
      return next;
    });
  }

  protected onInstagramInput(value: string): void {
    this.instagram.set(value);
  }

  protected isConfirmed(requirementId: string): boolean {
    return this.confirmed().has(requirementId);
  }

  /** Visitante: cadastro (a porta de quem chega pelo link) com volta para o sorteio e o `ref`. */
  protected goToSignup(): void {
    const redirect = raffleReturnPath(this.raffleId, this.ref);
    persistRedirectIntent(redirect);
    void this.router.navigate(['/cadastro'], { queryParams: { redirect } });
  }

  protected loginQuery(): { redirect: string } {
    return { redirect: raffleReturnPath(this.raffleId, this.ref) };
  }

  protected async join(): Promise<void> {
    const raffle = this.raffle();
    if (!this.api || !raffle || this.joining() || !this.readiness().ready) return;
    this.joining.set(true);
    this.joinError.set(null);
    const declared = raffle.requirements.filter((r) => this.confirmed().has(r.id)).map((r) => r.id);
    const instagram = this.readiness().needsInstagram ? parseInstagramInput(this.instagram()).handle : null;
    try {
      const result = await this.api.join({
        raffleId: raffle.id,
        declaredRequirementIds: declared,
        instagramHandle: instagram,
        ref: this.ref,
      });
      this.joinedEntry.set(result.entry);
      this.justJoined.set(!result.alreadyJoined);
    } catch (e) {
      this.joinError.set(raffleErrorMessage(e, 'Não foi possível entrar no sorteio. Tente de novo.'));
      // Requisito mudou desde a checagem: relê para a lista mostrar o que falta.
      if (joinErrorReason(e) === 'requirements_unmet') this.retryEligibility();
    } finally {
      this.joining.set(false);
    }
  }
}
