import { ChangeDetectionStrategy, Component, DestroyRef, computed, effect, inject, signal, untracked } from '@angular/core';
import { ActivatedRoute, Router, RouterLink } from '@angular/router';
import { AuthService } from '../auth/auth.service';
import { persistRedirectIntent } from '../auth/redirect-intent';
import { AtPanelShellComponent } from '../painel/at-panel-shell.component';
import { PhoneVerificationComponent } from '../shared/phone-verification/phone-verification.component';
import { VOTING_API } from './data/voting-api';
import { watchUntilDestroyed } from './data/watch-until-destroyed';
import {
  votingBallotView,
  votingErrorMessage,
  votingScreenState,
  type VotingMyBallot,
  type VotingStandings,
} from './voting.logic';
import {
  shareVotingLink,
  votingCandidateName,
  votingCandidateRows,
  votingCategoryName,
  votingDecidedText,
  votingFinalRows,
  votingPartialRows,
  votingReturnPath,
  votingWinnerNames,
  type VotingTournamentInfo,
} from './voting-view.logic';

type Screen = 'loading' | 'error' | 'sms' | ReturnType<typeof votingScreenState>;

/** W1 fechado: quantos atletas aparecem antes do "Ver os N atletas" quando não há parcial. */
const W1_COLLAPSED = 4;
const LOAD_ERROR = 'Não foi possível carregar a votação. Tente de novo.';
const VOTE_ERROR = 'Não foi possível registrar seu voto. Tente de novo.';
const SMS_RETRY = 'Seu celular ainda não foi confirmado. Tente de novo.';

const isPermissionDenied = (e: unknown) => (e as { code?: unknown } | null)?.code === 'permission-denied';

/**
 * `/votacao/:tournamentId/:categoryId` — votar no destaque da categoria. Aberta a visitante (W1:
 * parcial ou placar escondido, e "Entrar para votar"); logado, escolhe (A2), vê o voto registrado
 * (A3), a reta final (A4), confirma o celular por SMS quando o servidor pede (A5) e, depois do
 * anúncio, o resultado (R1). Tudo ao vivo pelos listeners: a fase muda sem recarregar.
 */
@Component({
  selector: 'app-votacao-categoria',
  imports: [RouterLink, AtPanelShellComponent, PhoneVerificationComponent],
  templateUrl: './votacao-categoria.component.html',
  styleUrl: './votacao-categoria.component.scss',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class VotacaoCategoriaComponent {
  private readonly api = inject(VOTING_API);
  private readonly auth = inject(AuthService);
  private readonly router = inject(Router);
  private readonly destroyRef = inject(DestroyRef);

  private readonly params = inject(ActivatedRoute).snapshot.paramMap;
  protected readonly tournamentId = this.params.get('tournamentId') ?? '';
  protected readonly categoryId = this.params.get('categoryId') ?? '';
  protected readonly tournamentPath = votingReturnPath(this.tournamentId);
  private readonly returnPath = votingReturnPath(this.tournamentId, this.categoryId);

  /** `undefined` = carregando; `null` = não existe. */
  protected readonly standing = signal<VotingStandings | null | undefined>(undefined);
  private readonly info = signal<VotingTournamentInfo | null | undefined>(undefined);
  private readonly ballot = signal<VotingMyBallot | null | undefined>(undefined);
  /** Voto que acabou de contar, até o listener do voto trazer o doc. */
  private readonly localBallot = signal<VotingMyBallot | null>(null);
  protected readonly loadError = signal<string | null>(null);

  protected readonly query = signal('');
  protected readonly showAll = signal(false);
  private readonly selected = signal<string | null>(null);
  private readonly changing = signal(false);
  protected readonly voting = signal(false);
  protected readonly voteError = signal<string | null>(null);
  protected readonly smsCandidateUid = signal<string | null>(null);
  protected readonly shareNotice = signal<string | null>(null);

  protected readonly uid = computed(() => this.auth.user()?.uid ?? null);
  private readonly signedIn = computed(() => this.auth.isAuthenticated() && this.uid() !== null);
  protected readonly guest = computed(() => this.auth.authReady() && !this.auth.isAuthenticated());

  private readonly myBallot = computed(() => this.localBallot() ?? this.ballot() ?? null);
  private readonly candidateUids = computed(() => this.standing()?.candidates.map((c) => c.uid) ?? []);
  protected readonly ballotView = computed(() => votingBallotView(this.myBallot(), this.candidateUids()));
  protected readonly chosenUid = computed(() => this.selected() ?? this.ballotView().preselectedUid);

  protected readonly categoryName = computed(() => votingCategoryName(this.info(), this.categoryId));
  protected readonly tournamentName = computed(() => this.info()?.name ?? '');

  private readonly loading = computed(() => {
    const standing = this.standing();
    if (!this.auth.authReady() || standing === undefined || this.info() === undefined) return true;
    return standing !== null && this.signedIn() && this.ballot() === undefined;
  });

  protected readonly screen = computed<Screen>(() => {
    if (this.loadError()) return 'error';
    if (this.loading()) return 'loading';
    const state = votingScreenState({
      signedIn: this.signedIn(),
      tournamentFound: this.info() !== null,
      standings: this.standing() ?? null,
      myBallot: this.myBallot(),
      candidateUids: this.candidateUids(),
    });
    const voting = state === 'choose' || state === 'voted' || state === 'final_stretch';
    if (voting && this.smsCandidateUid()) return 'sms';
    return state === 'voted' && this.changing() ? 'choose' : state;
  });

  protected readonly rows = computed(() => {
    const standings = this.standing();
    if (!standings) return [];
    return votingCandidateRows({
      standings,
      viewerUid: this.uid(),
      query: this.query(),
      showPct: standings.phase === 'open',
    });
  });

  /** W1: a parcial (líderes) ou os primeiros atletas, até "Ver os N atletas". */
  protected readonly guestRows = computed(() => {
    const standings = this.standing();
    if (!standings) return [];
    const all = votingCandidateRows({ standings, viewerUid: null, query: '', showPct: standings.phase === 'open' });
    if (this.showAll()) return all;
    const leaders = all.filter((r) => r.pct !== null);
    return leaders.length > 0 ? leaders : all.slice(0, W1_COLLAPSED);
  });

  protected readonly partialRows = computed(() => {
    const standings = this.standing();
    return standings ? votingPartialRows(standings) : [];
  });
  protected readonly finalRows = computed(() => {
    const standings = this.standing();
    return standings ? votingFinalRows(standings) : [];
  });
  protected readonly winnerNames = computed(() => votingWinnerNames(this.standing()?.winners ?? []));
  protected readonly decidedText = computed(() => {
    const standings = this.standing();
    return standings ? votingDecidedText(standings) : '';
  });

  /** Quem joga na categoria vale 3 aqui. */
  protected readonly weighsThree = computed(() => {
    const uid = this.uid();
    return uid !== null && this.candidateUids().includes(uid);
  });

  protected readonly chosenName = computed(() => this.nameOf(this.chosenUid()));
  protected readonly votedName = computed(() => this.nameOf(this.ballotView().preselectedUid));
  protected readonly smsCandidateName = computed(() => this.nameOf(this.smsCandidateUid()));
  /** Reta final com o voto atual marcado: nada a confirmar até escolher outro. */
  protected readonly keepsCurrentVote = computed(
    () => this.ballotView().voted && this.chosenUid() === this.ballotView().preselectedUid,
  );
  /** Voto contado (não pendente): A3, encerrada e R1. */
  protected readonly countedVote = computed(() => {
    const ballot = this.myBallot();
    if (!this.signedIn() || !ballot || ballot.pendingPhone) return null;
    const name = this.nameOf(ballot.candidateUid);
    return name ? { name, weight: ballot.weight } : null;
  });

  /** R1, vencedor único: "categoria · dupla com X". */
  protected readonly winnerSubtitle = computed(() => {
    const winners = this.standing()?.winners ?? [];
    const teamLabel = winners.length === 1 ? winners[0].teamLabel : '';
    return teamLabel ? `${this.categoryName()} · ${teamLabel}` : this.categoryName();
  });
  protected readonly profileLink = computed(() => {
    const winners = this.standing()?.winners ?? [];
    if (winners.length !== 1 || !winners[0].uid) return null;
    return { path: ['/atletas', winners[0].uid], firstName: winners[0].name.trim().split(/\s+/)[0] ?? '' };
  });
  protected readonly accountLabel = computed(() => this.auth.user()?.displayName?.trim() || 'Atleta');

  constructor() {
    this.watchStanding();
    void this.loadTournament();

    let stopBallot: (() => void) | null = null;
    effect(() => {
      const uid = this.uid();
      untracked(() => {
        stopBallot?.();
        stopBallot = null;
        this.localBallot.set(null);
        this.ballot.set(uid && this.api ? undefined : null);
        if (uid && this.api) stopBallot = this.watchBallot(uid);
      });
    });
  }

  private nameOf(uid: string | null): string | null {
    const standings = this.standing();
    return uid && standings ? votingCandidateName(standings, uid) : null;
  }

  private watchStanding(): void {
    if (!this.api || !this.tournamentId || !this.categoryId) {
      this.standing.set(null);
      return;
    }
    const onError = (e: unknown) => {
      if (isPermissionDenied(e)) this.standing.set(null);
      else if (this.standing() === undefined) this.loadError.set(votingErrorMessage(e, LOAD_ERROR));
    };
    watchUntilDestroyed(
      this.api.watchStanding(
        this.tournamentId,
        this.categoryId,
        (s) => {
          this.loadError.set(null);
          this.standing.set(s);
        },
        onError,
      ),
      this.destroyRef,
      onError,
    );
  }

  private watchBallot(uid: string): () => void {
    // Sem o voto (rules, rede) ainda dá para votar: trata como "sem voto".
    const onError = () => this.ballot.set(null);
    return watchUntilDestroyed(
      this.api!.watchMyBallot(
        this.tournamentId,
        this.categoryId,
        uid,
        (b) => {
          this.localBallot.set(null);
          this.ballot.set(b);
        },
        onError,
      ),
      this.destroyRef,
      onError,
    );
  }

  private async loadTournament(): Promise<void> {
    if (!this.api || !this.tournamentId) {
      this.info.set(null);
      return;
    }
    try {
      this.info.set(await this.api.fetchTournamentInfo(this.tournamentId));
    } catch (e) {
      if (isPermissionDenied(e)) this.info.set(null);
      else this.loadError.set(votingErrorMessage(e, LOAD_ERROR));
    }
  }

  protected setQuery(value: string): void {
    this.query.set(value);
  }

  protected choose(uid: string): void {
    this.selected.set(uid);
    this.voteError.set(null);
  }

  protected startChange(): void {
    this.changing.set(true);
    this.selected.set(null);
  }

  protected confirm(): void {
    const uid = this.chosenUid();
    if (uid) void this.vote(uid);
  }

  /** O servidor só promove o voto pendente com um novo voto (T5-d): vota de novo no mesmo. */
  protected onPhoneVerified(): void {
    const uid = this.smsCandidateUid();
    if (uid) void this.vote(uid);
  }

  protected cancelSms(): void {
    this.smsCandidateUid.set(null);
    this.voteError.set(null);
  }

  private async vote(candidateUid: string): Promise<void> {
    if (!this.api || this.voting()) return;
    const afterSms = this.smsCandidateUid() === candidateUid;
    this.voting.set(true);
    this.voteError.set(null);
    try {
      const result = await this.api.castVote(this.tournamentId, this.categoryId, candidateUid);
      if (result.status === 'counted') {
        this.localBallot.set({ candidateUid, weight: result.weight, pendingPhone: false });
        this.smsCandidateUid.set(null);
        this.changing.set(false);
        this.selected.set(null);
      } else {
        this.smsCandidateUid.set(candidateUid);
        if (afterSms) this.voteError.set(SMS_RETRY);
      }
    } catch (e) {
      this.voteError.set(votingErrorMessage(e, VOTE_ERROR));
    } finally {
      this.voting.set(false);
    }
  }

  protected goToLogin(): void {
    this.goToAuth('/entrar');
  }

  protected goToSignup(): void {
    this.goToAuth('/cadastro');
  }

  private goToAuth(path: string): void {
    persistRedirectIntent(this.returnPath);
    void this.router.navigate([path], { queryParams: { redirect: this.returnPath } });
  }

  protected async share(): Promise<void> {
    const standings = this.standing();
    const outcome = await shareVotingLink(navigator, {
      title: standings?.awardLabel ?? 'Votação nexaGO',
      text: `Vote no destaque da categoria ${this.categoryName()}`,
      url: `${location.origin}${this.returnPath}`,
    });
    if (outcome === 'copied') this.shareNotice.set('Link copiado');
    else if (outcome === 'failed') this.shareNotice.set('Não deu para compartilhar. Copie o endereço da página.');
    else this.shareNotice.set(null);
  }

  protected reload(): void {
    location.reload();
  }
}
