import { ChangeDetectionStrategy, Component, DestroyRef, computed, inject, signal } from '@angular/core';
import { ActivatedRoute, RouterLink } from '@angular/router';
import { AuthService } from '../auth/auth.service';
import { AtPanelShellComponent } from '../painel/at-panel-shell.component';
import { VOTING_API } from './data/voting-api';
import { watchUntilDestroyed } from './data/watch-until-destroyed';
import { votingErrorMessage, type VotingPhase, type VotingStandings } from './voting.logic';
import { votingCategoryEntries, votingReturnPath, type VotingTournamentInfo } from './voting-view.logic';

const LOAD_ERROR = 'Não foi possível carregar a votação. Tente de novo.';

const PHASE_TAG: Readonly<Record<VotingPhase, string>> = {
  waiting: 'Em breve',
  open: 'Votação aberta',
  final_stretch: 'Reta final',
  closed: 'Encerrada',
  announced: 'Resultado',
  cancelled: '',
};

const isPermissionDenied = (e: unknown) => (e as { code?: unknown } | null)?.code === 'permission-denied';

/**
 * `/votacao/:tournamentId` — as categorias do torneio com votação do destaque (o card A1, no portal).
 * Aberta a visitante; cada categoria leva à sua página de votar ou de resultado.
 */
@Component({
  selector: 'app-votacao-torneio',
  imports: [RouterLink, AtPanelShellComponent],
  templateUrl: './votacao-torneio.component.html',
  styleUrl: './votacao-torneio.component.scss',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class VotacaoTorneioComponent {
  private readonly api = inject(VOTING_API);
  private readonly auth = inject(AuthService);
  private readonly destroyRef = inject(DestroyRef);

  protected readonly tournamentId = inject(ActivatedRoute).snapshot.paramMap.get('tournamentId') ?? '';

  /** `undefined` = carregando. */
  private readonly byCat = signal<Record<string, VotingStandings> | undefined>(undefined);
  private readonly info = signal<VotingTournamentInfo | null | undefined>(undefined);
  protected readonly loadError = signal<string | null>(null);

  protected readonly guest = computed(() => this.auth.authReady() && !this.auth.isAuthenticated());
  protected readonly accountLabel = computed(() => this.auth.user()?.displayName?.trim() || 'Atleta');
  protected readonly loading = computed(() => this.byCat() === undefined || this.info() === undefined);
  protected readonly tournamentName = computed(() => this.info()?.name ?? '');
  protected readonly entries = computed(() => {
    const info = this.info();
    const byCat = this.byCat();
    return info && byCat ? votingCategoryEntries(info, byCat) : [];
  });
  protected readonly phaseTag = PHASE_TAG;

  constructor() {
    if (!this.api || !this.tournamentId) {
      this.byCat.set({});
      this.info.set(null);
      return;
    }
    const onError = (e: unknown) => {
      if (isPermissionDenied(e)) this.byCat.set({});
      else if (this.byCat() === undefined) this.loadError.set(votingErrorMessage(e, LOAD_ERROR));
    };
    watchUntilDestroyed(
      this.api.watchStandings(
        this.tournamentId,
        (byCat) => {
          this.loadError.set(null);
          this.byCat.set(byCat);
        },
        onError,
      ),
      this.destroyRef,
      onError,
    );
    void this.loadTournament();
  }

  private async loadTournament(): Promise<void> {
    try {
      this.info.set((await this.api?.fetchTournamentInfo(this.tournamentId)) ?? null);
    } catch (e) {
      if (isPermissionDenied(e)) this.info.set(null);
      else this.loadError.set(votingErrorMessage(e, LOAD_ERROR));
    }
  }

  protected categoryPath(categoryId: string): string {
    return votingReturnPath(this.tournamentId, categoryId);
  }

  protected reload(): void {
    location.reload();
  }
}
