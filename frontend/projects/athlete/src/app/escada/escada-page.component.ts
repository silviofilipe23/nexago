import {
  ChangeDetectionStrategy,
  Component,
  DestroyRef,
  ElementRef,
  afterRenderEffect,
  computed,
  effect,
  inject,
  linkedSignal,
  signal,
  untracked,
  viewChild,
} from '@angular/core';
import { ActivatedRoute, Router, RouterLink } from '@angular/router';
import {
  LADDER_STATUS_LABEL,
  isValidLadderId,
  ladderPublicPath,
  LADDER_STAGE_LABEL,
  ladderSportLabel,
  ladderStageDates,
  ladderStages,
  type LadderEntry,
  type LadderGroupRef,
  type LadderRound,
  type LadderSummary,
} from '@nexago/ladders';
import { AuthService } from '../auth/auth.service';
import { persistRedirectIntent } from '../auth/redirect-intent';
import { AtPanelShellComponent } from '../painel/at-panel-shell.component';
import { LADDER_API } from './data/ladder-api';
import {
  canJoinAsNewcomer,
  joinErrorKind,
  joinedMessage,
  moveAriaLabel,
  ladderErrorMessage,
  ladderHeadline,
  listedCount,
  myEntry,
  rankRows,
} from './escada.logic';
import { APP_DOWNLOAD_URL } from '../shared/app-download';

/**
 * `/ranking-escada/:ladderId` — a página pública do Ranking Escada. Abre SEM login (as rules
 * liberam a leitura de `ladders/**`): posição, foto, categoria, grupo da rodada, a seta de
 * movimento da última rodada, W.O. e o histórico de cada atleta.
 *
 * Logado e na lista, o atleta se vê destacado e é levado ao app, onde marca jogos e lança placar.
 * Ranking aberto a novatos: "Entrar no ranking" (visitante vai ao cadastro e volta para cá).
 */
@Component({
  selector: 'app-escada-page',
  imports: [RouterLink, AtPanelShellComponent],
  templateUrl: './escada-page.component.html',
  styleUrl: './escada-page.component.scss',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class EscadaPageComponent {
  private readonly api = inject(LADDER_API);
  private readonly auth = inject(AuthService);
  private readonly router = inject(Router);
  private readonly destroyRef = inject(DestroyRef);

  protected readonly ladderId = inject(ActivatedRoute).snapshot.paramMap.get('ladderId') ?? '';

  /** `undefined` = carregando; `null` = não existe. */
  protected readonly ladder = signal<LadderSummary | null | undefined>(undefined);
  private readonly entries = signal<LadderEntry[]>([]);
  private readonly round = signal<LadderRound | null>(null);
  private readonly groups = signal<LadderGroupRef[]>([]);
  protected readonly loadError = signal<string | null>(null);
  /** Rodada cujo calendário e grupos já foram pedidos: o snapshot do ranking relê só na troca. */
  private loadedRound: number | null = null;

  protected readonly divisionId = linkedSignal(() => {
    const divisions = this.ladder()?.divisions ?? [];
    const mine = this.mine();
    return mine?.divisionId ?? divisions[0]?.id ?? '';
  });
  protected readonly category = linkedSignal<string, string | null>({
    source: this.divisionId,
    computation: () => null,
  });
  protected readonly openEntry = signal<string | null>(null);

  protected readonly joinDivisionId = linkedSignal(() => this.ladder()?.divisions[0]?.id ?? '');
  protected readonly joining = signal(false);
  protected readonly joinError = signal<string | null>(null);
  protected readonly joinedNote = signal<string | null>(null);

  protected readonly uid = computed(() => this.auth.user()?.uid ?? null);
  protected readonly guest = computed(() => this.auth.authReady() && !this.auth.isAuthenticated());
  protected readonly accountLabel = computed(() => this.auth.user()?.displayName?.trim() || 'Atleta');

  protected readonly mine = computed(() => myEntry(this.entries(), this.uid()));
  protected readonly division = computed(
    () => this.ladder()?.divisions.find((d) => d.id === this.divisionId()) ?? null,
  );
  protected readonly rows = computed(() => {
    const ladder = this.ladder();
    if (!ladder) return [];
    return rankRows(this.entries(), {
      divisionId: this.divisionId(),
      category: this.category(),
      groups: this.groups(),
      currentRound: ladder.status === 'running' ? ladder.currentRound : 0,
      uid: this.uid(),
    });
  });
  protected readonly myRow = computed(() => {
    const mine = this.mine();
    if (!mine) return null;
    return (
      rankRows(this.entries(), {
        divisionId: mine.divisionId,
        category: null,
        groups: this.groups(),
        currentRound: this.ladder()?.status === 'running' ? (this.ladder()?.currentRound ?? 0) : 0,
        uid: this.uid(),
      }).find((r) => r.isMe) ?? null
    );
  });
  protected readonly headline = computed(() => {
    const ladder = this.ladder();
    return ladder ? ladderHeadline(ladder, this.round()) : '';
  });
  protected readonly kicker = computed(() => {
    const ladder = this.ladder();
    if (!ladder) return '';
    return ['Liga em escada', ladderSportLabel(ladder.sport), ladder.city, ladder.seasonYear ? String(ladder.seasonYear) : null]
      .filter(Boolean)
      .join(' · ');
  });
  protected readonly statusLabel = computed(() => {
    const ladder = this.ladder();
    return ladder ? LADDER_STATUS_LABEL[ladder.status] : '';
  });
  /** Cada rodada é uma etapa da liga. */
  protected readonly stages = computed(() => {
    const ladder = this.ladder();
    return ladder ? ladderStages(ladder) : [];
  });
  private readonly stagesList = viewChild<ElementRef<HTMLOListElement>>('stagesList');
  protected readonly stageLabel = LADDER_STAGE_LABEL;
  protected readonly stageDates = ladderStageDates;
  protected readonly athletes = computed(() => listedCount(this.entries()));
  protected readonly canJoin = computed(() => {
    const ladder = this.ladder();
    return !!ladder && canJoinAsNewcomer(ladder, this.mine());
  });

  protected readonly appDownloadUrl = APP_DOWNLOAD_URL;
  protected readonly moveLabel = moveAriaLabel;

  constructor() {
    // Temporada longa: a lista de etapas já abre na rodada em andamento.
    afterRenderEffect(() => {
      this.stages();
      const list = this.stagesList()?.nativeElement;
      const current = list?.querySelector<HTMLElement>('[data-state="current"]');
      if (list && current) list.scrollLeft = current.offsetLeft - list.offsetLeft;
    });

    this.watch();
    // Calendário e grupos da rodada em andamento: lidos uma vez por rodada.
    effect(() => {
      const ladder = this.ladder();
      if (!ladder || ladder.status !== 'running' || ladder.currentRound < 1) return;
      untracked(() => void this.loadRound(ladder.currentRound));
    });
  }

  private watch(): void {
    if (!isValidLadderId(this.ladderId)) {
      this.ladder.set(null);
      return;
    }
    if (!this.api) {
      this.loadError.set('O ranking não está disponível por aqui agora.');
      return;
    }
    const stops: (() => void)[] = [];
    let destroyed = false;
    this.destroyRef.onDestroy(() => {
      destroyed = true;
      stops.forEach((stop) => stop());
    });
    const keep = (unsubscribe: () => void) => (destroyed ? unsubscribe() : stops.push(unsubscribe));
    const fail = (e: unknown) => this.onWatchError(e);
    this.api
      .watchLadder(this.ladderId, (ladder) => {
        this.loadError.set(null);
        this.ladder.set(ladder);
      }, fail)
      .then(keep)
      .catch(fail);
    this.api
      .watchEntries(this.ladderId, (entries) => this.entries.set(entries), fail)
      .then(keep)
      .catch(fail);
  }

  private onWatchError(error: unknown): void {
    if (this.ladder() === undefined) {
      this.loadError.set(ladderErrorMessage(error, 'Não foi possível carregar o ranking. Tente de novo.'));
    }
  }

  private async loadRound(round: number): Promise<void> {
    if (!this.api || this.loadedRound === round) return;
    this.loadedRound = round;
    try {
      const [info, groups] = await Promise.all([
        this.api.fetchRound(this.ladderId, round),
        this.api.fetchRoundGroups(this.ladderId, round),
      ]);
      this.round.set(info);
      this.groups.set(groups);
    } catch {
      // Sem o calendário e os grupos a lista continua de pé; a próxima troca de rodada tenta de novo.
      this.loadedRound = null;
    }
  }

  protected reload(): void {
    location.reload();
  }

  protected selectDivision(id: string): void {
    this.divisionId.set(id);
    this.openEntry.set(null);
  }

  protected selectCategory(category: string | null): void {
    this.category.set(category);
  }

  protected toggleEntry(entryId: string): void {
    this.openEntry.update((current) => (current === entryId ? null : entryId));
  }

  protected onJoinDivision(id: string): void {
    this.joinDivisionId.set(id);
  }

  /** Visitante: cadastro com volta para o ranking. */
  protected goToSignup(): void {
    const redirect = ladderPublicPath(this.ladderId);
    persistRedirectIntent(redirect);
    void this.router.navigate(['/cadastro'], { queryParams: { redirect } });
  }

  protected loginQuery(): { redirect: string } {
    return { redirect: ladderPublicPath(this.ladderId) };
  }

  protected async join(): Promise<void> {
    if (!this.api || this.joining() || !this.joinDivisionId()) return;
    this.joining.set(true);
    this.joinError.set(null);
    try {
      const result = await this.api.join({ ladderId: this.ladderId, divisionId: this.joinDivisionId() });
      this.joinedNote.set(joinedMessage(result.newcomer));
    } catch (e) {
      // Já estava na lista (outra aba, convite aceito): o snapshot mostra a entrada sozinho.
      if (joinErrorKind(e) === 'already_member') return;
      this.joinError.set(ladderErrorMessage(e, 'Não foi possível entrar no ranking. Tente de novo.'));
    } finally {
      this.joining.set(false);
    }
  }
}
