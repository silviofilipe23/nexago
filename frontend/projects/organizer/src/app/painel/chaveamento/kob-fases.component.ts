import { kobStageName, kobStageTitle } from '@nexago/king-of-beach';
import { ChangeDetectionStrategy, Component, computed, effect, inject, input, signal, untracked } from '@angular/core';
import { kobErrorDetails } from '../data/kob';
import type { TournamentMatch } from '../data/matches-repository';
import { formatCourtLabel, spTimeLabel } from '../data/schedule-format';
import { DEFAULT_KOB_CONFIG } from '../data/tournament-create.model';
import type { OrganizerTournamentCategory } from '../data/tournament.model';
import { kobGenderOf } from '../podio/kob-podio-view';
import { OgKobPodioComponent } from '../podio/kob-podio.component';
import { OgIconComponent } from '../ui/icon.component';
import { ChaveamentoContextService } from './chaveamento-context.service';
import { KobCorteDialogComponent } from './kob-corte-dialog.component';
import type { KobCutTarget } from './kob-corte-text';
import {
  buildKobCategoryView,
  kobCurrentStage,
  kobDecisive,
  kobFinalOrderToSend,
  kobMatchStarted,
  kobPlacements,
  kobReviewableTie,
  kobStageOf,
  type KobDrift,
  type KobPhaseView,
  type KobStageView,
  type KobTableView,
} from './kob-fases';
import {
  KobClassificadosCardComponent,
  KobFinalCardComponent,
  KobMudancaAlertaComponent,
  KobVagaCardComponent,
  type KobFinalSide,
} from './kob-fases-cards.component';
import { cutShape, kobGroupName, kobShortNames, nameIn, pick, placeAndTime } from './kob-fases-format';
import {
  kobBestPlaceCard,
  kobBuildErrorMessage,
  kobCollapsedLine,
  kobDriftSide,
  kobGameRow,
  kobQualifiedLead,
  kobQualifiedList,
  kobRowNote,
  kobSpansDays,
  kobStageDriftText,
  kobStageLead,
  type KobDriftRow,
  type KobGameRow,
  type KobNote,
} from './kob-fases-text';
import { kobFooter, kobTrail, type KobFooter, type KobFooterAction } from './kob-fases-trilho';
import { KOB_BUTTON_STYLES, KOB_CARD_STYLES } from './kob-fases.styles';
import { KobFasesGateway, type KobAthlete } from './kob-fases.gateway';
import { KobFinalDialogComponent, type KobPartners } from './kob-final-dialog.component';
import { KobGrupoCardComponent } from './kob-grupo-card.component';
import { KobJogosListaComponent } from './kob-jogos-lista.component';
import { kobAthleteNames } from './kob-match-view';
import { KobTrilhoComponent } from './kob-trilho.component';

interface TieRequest {
  target: KobCutTarget;
  ties: string[][];
  proposed: string[];
  /** Quem passa na ordem que o organizador já montou; `null` = começa pela sugerida. */
  current: readonly string[] | null;
  /** Parceiro já escolhido por cada finalista, para reenviar sem perguntar de novo. */
  chosen: ReadonlyMap<string, string>;
}

interface FinalRequest {
  finalists: [string, string];
  initialPartners: KobPartners;
  confirmedOrder: [string, string] | undefined;
}

/** O que foi mandado ao servidor, para a recusa voltar ao ponto certo sem perder escolhas. */
type BuildAttempt =
  | { target: number; confirmedOrder: string[] | undefined }
  | { target: 'final'; finalists: [string, string]; partners: [string, string]; confirmedOrder: [string, string] | undefined };

interface StageAlert {
  /** A fase que precisa ser regerada. */
  stage: number;
  title: string;
  text: string;
  actionLabel: string | null;
  added: KobDriftRow[];
  removed: KobDriftRow[];
}

function partnersOf(attempt: BuildAttempt): ReadonlyMap<string, string> {
  if (attempt.target !== 'final') return new Map();
  return new Map(attempt.finalists.map((id, i) => [id, attempt.partners[i]!] as const));
}

/** Rei/Rainha da Praia na aba Chave: o caminho em fases, as tabelas individuais, a geração de
 *  cada fase (com a ordem do empate no corte) e a montagem da final. */
@Component({
  selector: 'og-kob-fases',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [
    OgIconComponent,
    OgKobPodioComponent,
    KobTrilhoComponent,
    KobGrupoCardComponent,
    KobJogosListaComponent,
    KobVagaCardComponent,
    KobClassificadosCardComponent,
    KobMudancaAlertaComponent,
    KobFinalCardComponent,
    KobCorteDialogComponent,
    KobFinalDialogComponent,
  ],
  templateUrl: './kob-fases.component.html',
  styles: [
    KOB_CARD_STYLES,
    KOB_BUTTON_STYLES,
    `
      :host { display: flex; flex-direction: column; gap: 20px; width: 100%; max-width: 1320px; flex: none; }
      .section { display: flex; flex-direction: column; gap: 14px; min-width: 0; }
      .section > header h2 { font-size: 19px; }
      .section > header .sub { margin-top: 3px; }
      .grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(min(100%, 500px), 1fr)); gap: 16px; align-items: start; }
      .slots { padding-bottom: 4px; }
      .slots .intro { display: grid; gap: 4px; padding: 16px 20px 12px; border-bottom: 1px solid var(--nx-line); }
      .past { display: flex; flex-wrap: wrap; align-items: center; gap: 6px 14px; min-height: 64px; box-sizing: border-box; padding: 6px 20px; font-family: var(--nx-font-ui); }
      .past + .past { border-top: 1px solid var(--nx-line); }
      .past > span { flex: 1 1 240px; min-width: 0; }
      .toggle { display: inline-flex; align-items: center; gap: 8px; min-height: 40px; padding: 0 16px; border: 0; border-radius: var(--nx-r-2); background: transparent; color: var(--nx-text-mute); font-family: var(--nx-font-display); font-weight: 600; font-size: 13px; cursor: pointer; }
      .toggle:hover { color: var(--nx-text); background: var(--nx-surface-1); }
      .notice { display: flex; align-items: center; gap: 10px; padding: 12px 16px; border: 1px solid color-mix(in srgb, var(--nx-live) 40%, transparent); border-radius: var(--nx-r-3); font-family: var(--nx-font-ui); font-size: 13px; color: var(--nx-text); }
      .notice og-icon { color: var(--nx-live); }
      .notice.ok { border-color: color-mix(in srgb, var(--nx-win) 40%, transparent); }
      .notice.ok og-icon { color: var(--nx-win); }
    `,
  ],
})
export class KobFasesComponent {
  readonly tournamentId = input.required<string>();
  readonly category = input.required<OrganizerTournamentCategory>();
  /** Partidas do torneio (ou só da categoria): a tela filtra. */
  readonly matches = input.required<readonly TournamentMatch[]>();

  private readonly ctx = inject(ChaveamentoContextService);
  private readonly gateway = inject(KobFasesGateway);

  protected readonly athletes = signal<KobAthlete[] | null>(null);
  protected readonly athletesFailed = signal(false);
  protected readonly busy = signal<KobCutTarget | null>(null);
  /** Recusa da ação em curso; mora no diálogo aberto ou, sem diálogo, no topo. */
  protected readonly error = signal<string | null>(null);
  protected readonly done = signal<string | null>(null);
  protected readonly tieRequest = signal<TieRequest | null>(null);
  protected readonly finalRequest = signal<FinalRequest | null>(null);
  protected readonly opened = signal<ReadonlySet<number>>(new Set());

  /** Troca só quando muda a categoria, não a cada releitura do torneio. */
  private readonly categoryKey = computed(() => `${this.tournamentId()}/${this.category().id}`);
  protected readonly gender = computed(() => kobGenderOf(this.category().gender));
  protected readonly own = computed(() => this.matches().filter((m) => m.categoryId === this.category().id && m.kob));
  protected readonly names = computed<ReadonlyMap<string, string>>(
    () => new Map([...kobAthleteNames(this.own()), ...(this.athletes() ?? []).map((a) => [a.id, a.name] as const)]),
  );
  protected readonly photos = computed(() => new Map((this.athletes() ?? []).map((a) => [a.id, a.photoUrl] as const)));
  private readonly short = computed(() => kobShortNames(this.names()));

  protected readonly view = computed(() => {
    const { kobOps: ops, kobConfig } = this.category();
    return buildKobCategoryView({
      config: ops?.config ?? kobConfig ?? DEFAULT_KOB_CONFIG,
      groups: ops?.groups ?? [],
      matches: this.own(),
      names: this.names(),
      builtStages: ops?.builtStages ?? [],
      finalSnapshot: ops?.final ?? null,
    });
  });

  protected readonly categoryLink = computed(() => ['/painel/eventos', this.tournamentId(), 'categorias', this.category().id]);
  protected readonly gamesLink = computed(() => [...this.categoryLink(), 'jogos']);
  /** Gerar grupos: a mesma tela que publicou, com as duas confirmações dela. */
  protected readonly groupsLink = computed(() => [...this.categoryLink(), 'seeds']);
  protected readonly trail = computed(() => kobTrail(this.view(), this.gender()));
  protected readonly footer = computed(() => kobFooter(this.view(), this.gender(), this.names()));
  protected readonly athleteIds = computed(() => (this.athletes() ?? []).map((a) => a.id));
  protected readonly placements = computed(() => kobPlacements(this.view()));
  protected readonly hasGroups = computed(() => this.view().stages[0]!.tables.length > 1);
  protected readonly decisive = computed(() => kobDecisive(this.view()));

  /** A fase aberta na tela. */
  private readonly openStage = computed(() => kobCurrentStage(this.view()));
  protected readonly bestPlace = computed(() => kobBestPlaceCard(this.openStage(), this.gender()));
  protected readonly qualified = computed(() => (this.view().nextAction === 'build_stage' ? kobQualifiedList(this.openStage(), this.gender(), this.names()) : []));
  protected readonly qualifiedLead = computed(() => kobQualifiedLead(this.openStage(), this.gender()));
  /** As fases que ainda são só vagas, cada uma com os seus jogos na agenda. */
  protected readonly waitingStages = computed(() => this.view().stages.filter(({ roster }) => roster === null));

  protected readonly isFinalBuilt = computed(() => this.view().finalPartners !== null);
  protected readonly isDone = computed(() => this.view().nextAction === 'done');
  /** Com a final encerrada, todas as fases viram conferência. */
  protected readonly currentStage = computed(() => (this.isDone() ? null : this.openStage()));
  protected readonly pastStages = computed(() => {
    const last = this.currentStage()?.stage ?? Number.MAX_SAFE_INTEGER;
    return this.view().stages.filter(({ stage }) => stage < last).reverse();
  });

  protected readonly stageAlerts = computed<StageAlert[]>(() => {
    const view = this.view();
    return view.stages.slice(1).flatMap((next) => {
      const source = kobStageOf(view, next.stage - 1)!;
      const drift = this.driftOf(source.drift, source);
      if (!drift) return [];
      const title = `A ${kobStageName(source.stage)} mudou depois que a ${kobStageName(next.stage)} foi gerada`;
      const actionLabel = next.started ? null : `Regerar ${kobStageName(next.stage)}`;
      return [{ stage: next.stage, title, text: kobStageDriftText(source, next), actionLabel, ...drift }];
    });
  });
  protected readonly finalDrift = computed(() => this.driftOf(this.decisive().drift, this.decisive()));
  protected readonly finalDriftTitle = computed(() => `A ${kobStageName(this.decisive().stage)} mudou depois que a final foi montada`);
  protected readonly isFinalStarted = computed(() => {
    const final = this.view().final;
    return !!final && kobMatchStarted(final);
  });
  protected readonly finalSides = computed(() => this.buildFinalSides());
  protected readonly finalMeta = computed(() => {
    const final = this.view().final;
    if (!final) return '';
    const parts = [formatCourtLabel(final.court), final.scheduledAt ? spTimeLabel(final.scheduledAt) : '', final.bestOf === 1 ? 'set único' : 'melhor de 3 sets'];
    return parts.filter(Boolean).join(' · ');
  });
  protected readonly finalScoreLink = computed(() => {
    const final = this.view().final;
    return final ? [...this.categoryLink(), 'placar', final.id] : null;
  });
  protected readonly finalSchedule = computed(() => (this.view().final ? placeAndTime(this.view().final!) : ''));

  constructor() {
    effect((onCleanup) => onCleanup(this.ctx.watchMatchesLive(this.tournamentId())));
    effect(() => {
      this.categoryKey();
      untracked(() => {
        this.athletes.set(null);
        this.closeDialogs();
        void this.loadAthletes();
      });
    });
    // Outra aba (ou esta) gerou uma fase: as partidas chegam ao vivo, o torneio precisa ser relido.
    effect(() => {
      const key = this.view().staleSnapshotKey;
      if (key === null) return;
      untracked(() => this.refreshTournament(key));
    });
  }

  protected title(table: KobTableView, phase: KobStageView): string {
    return kobGroupName(table.groupId, phase.tables.length);
  }

  /** Na conferência o cartão perde o cabeçalho da fase: a posterior precisa dizer qual é. */
  protected pastTitle(table: KobTableView, phase: KobStageView): string {
    if (phase.stage === 1) return this.title(table, phase);
    return [this.phaseTitle(phase), phase.tables.length > 1 ? this.title(table, phase) : null].filter(Boolean).join(' · ');
  }

  protected phaseTitle({ stage }: KobStageView): string {
    return kobStageTitle(stage);
  }

  protected phaseLead({ stage }: KobStageView): string {
    return kobStageLead(this.view(), stage, this.gender());
  }

  protected cutLabel(phase: KobStageView): string {
    if (phase !== this.decisive()) return 'linha de corte';
    if (phase.groupCount === 1) return pick(this.gender(), 'as duas primeiras vão à final', 'os dois primeiros vão à final');
    return cutShape(phase).extra === 0 ? pick(this.gender(), 'a primeira vai à final', 'o primeiro vai à final') : 'linha de corte';
  }

  protected notes(table: KobTableView, { stage }: KobStageView): ReadonlyMap<string, KobNote> {
    return new Map(
      table.rows.flatMap((row) => {
        const note = kobRowNote(this.view(), stage, row, this.gender());
        return note ? [[row.teamId, note] as const] : [];
      }),
    );
  }

  protected games(phase: KobPhaseView, groupId: string | null = null): KobGameRow[] {
    const withDay = kobSpansDays(this.own());
    return phase.matches.filter((m) => groupId === null || m.kob?.groupId === groupId).map((m) => kobGameRow(m, this.short(), this.gender(), withDay));
  }

  protected finalSlot(): KobGameRow[] {
    const final = this.view().final;
    return final ? [kobGameRow(final, this.short(), this.gender(), kobSpansDays(this.own()))] : [];
  }

  protected finalSlotText(): string {
    const [who, each] = pick(this.gender(), 'As duas melhores|uma de cada lado, com a parceira que escolherem', 'Os dois melhores|um de cada lado, com o parceiro que escolherem').split('|');
    return `${who} ${this.decisive().stage > 1 ? `da ${kobStageName(this.decisive().stage)}` : 'do grupo'}, ${each}.`;
  }

  protected collapsedLine(phase: KobStageView): string {
    return kobCollapsedLine(phase, this.short());
  }

  protected toggle(stage: number): void {
    this.opened.update((current) => new Set(current.has(stage) ? [...current].filter((s) => s !== stage) : [...current, stage]));
  }

  protected act(action: KobFooterAction | NonNullable<KobFooter['secondary']>['action']): void {
    if (action === 'review_tie') this.reviewTie();
    if (action === 'build_stage') void this.buildStage(this.view().nextStage);
    if (action === 'build_final' || action === 'swap_partners') this.openFinal();
    if (action === 'podium') document.getElementById('kob-podio')?.scrollIntoView({ behavior: 'smooth', block: 'start' });
  }

  protected async buildStage(stage: number, confirmedOrder?: string[]): Promise<void> {
    if (this.busy()) return;
    this.start(stage);
    try {
      await this.gateway.buildSecondStage({ ...this.target(), stage, ...(confirmedOrder ? { confirmedOrder } : {}) });
      this.tieRequest.set(null);
      this.done.set(`${kobStageTitle(stage)} gerada. Os horários da agenda ficaram.`);
    } catch (error) {
      this.handleRefusal(error, { target: stage, confirmedOrder });
    } finally {
      this.busy.set(null);
    }
  }

  protected openFinal(): void {
    const view = this.view();
    if (!view.finalists) return;
    this.error.set(null);
    this.done.set(null);
    const { ties } = kobDecisive(view).cut;
    // Quem pagou depois de a tela abrir também pode ser escolhido.
    void this.loadAthletes();
    if (kobDecisive(view).openTies.length > 0) {
      this.tieRequest.set({ target: 'final', ties, proposed: view.finalists, current: null, chosen: new Map() });
      return;
    }
    this.showFinalDialog(view.finalists, kobFinalOrderToSend(view.finalists, ties), this.savedPartners());
  }

  /** Reabre o desempate já confirmado, na ordem em que ele está valendo. */
  private reviewTie(): void {
    const view = this.view();
    const target = kobReviewableTie(view);
    if (target === null) return;
    const { cut } = this.tieSource(target);
    this.error.set(null);
    this.done.set(null);
    const isFinal = target === 'final';
    if (isFinal) void this.loadAthletes();
    this.tieRequest.set({
      target,
      ties: cut.ties,
      proposed: cut.proposed,
      current: isFinal ? view.finalists : (kobStageOf(view, target)?.roster ?? null),
      chosen: isFinal ? this.savedPartners() : new Map(),
    });
  }

  /** A fase cujo empate define quem entra em `target`. */
  protected tieSource(target: KobCutTarget): KobStageView {
    return target === 'final' ? this.decisive() : kobStageOf(this.view(), target - 1)!;
  }

  protected onTieConfirmed(order: string[]): void {
    const request = this.tieRequest();
    if (!request) return;
    if (request.target !== 'final') {
      void this.buildStage(request.target, order);
      return;
    }
    const finalists: [string, string] = [order[0]!, order[1]!];
    const partnerOf = (index: 0 | 1): string | null => {
      const partner = request.chosen.get(finalists[index]) ?? null;
      return partner && !finalists.includes(partner) ? partner : null;
    };
    const partners: KobPartners = [partnerOf(0), partnerOf(1)];
    this.error.set(null);
    if (partners[0] && partners[1]) {
      void this.buildFinal(finalists, [partners[0], partners[1]], finalists);
      return;
    }
    this.tieRequest.set(null);
    this.showFinalDialog(finalists, finalists, new Map(finalists.flatMap((id, i) => (partners[i] ? [[id, partners[i]!] as const] : []))));
  }

  protected async buildFinal(finalists: [string, string], partners: [string, string], confirmedOrder: [string, string] | undefined): Promise<void> {
    if (this.busy()) return;
    this.start('final');
    try {
      await this.gateway.buildFinal({ ...this.target(), partners, ...(confirmedOrder ? { confirmedOrder } : {}) });
      this.closeDialogs();
      this.done.set('Final montada.');
    } catch (error) {
      this.handleRefusal(error, { target: 'final', finalists, partners, confirmedOrder });
    } finally {
      this.busy.set(null);
    }
  }

  protected closeDialogs(): void {
    this.tieRequest.set(null);
    this.finalRequest.set(null);
    this.error.set(null);
  }

  protected async loadAthletes(): Promise<void> {
    const { tournamentId, categoryId } = this.target();
    this.athletesFailed.set(false);
    try {
      const athletes = await this.gateway.athletes(tournamentId, categoryId);
      if (categoryId === this.category().id && tournamentId === this.tournamentId()) this.athletes.set(athletes);
    } catch {
      // As tabelas seguem com os nomes gravados nas partidas; só a escolha da dupla precisa da lista.
      this.athletesFailed.set(this.athletes() === null);
    }
  }

  private target(): { tournamentId: string; categoryId: string } {
    return { tournamentId: this.tournamentId(), categoryId: this.category().id };
  }

  private start(action: KobCutTarget): void {
    this.busy.set(action);
    this.error.set(null);
    this.done.set(null);
  }

  /** Empate no corte vira pergunta; qualquer outra recusa vira frase. */
  private handleRefusal(error: unknown, attempt: BuildAttempt): void {
    const { reason, ties, proposed } = kobErrorDetails(error);
    if (reason === 'kob_cut_tie') {
      // Sem empate a resolver, a tabela mudou no meio do caminho: a ordem do diálogo não vale mais.
      if (ties.length === 0 || proposed.length === 0) this.closeDialogs();
      else {
        this.finalRequest.set(null);
        this.tieRequest.set({ target: attempt.target, ties, proposed, current: attempt.confirmedOrder ?? null, chosen: partnersOf(attempt) });
        if (!attempt.confirmedOrder) return;
      }
    } else if (reason === 'kob_invalid_partner' && attempt.target === 'final' && this.tieRequest()) {
      // O diálogo de ordem não escolhe parceiro: volta ao da final, com a ordem confirmada.
      this.tieRequest.set(null);
      void this.loadAthletes();
      this.showFinalDialog(attempt.finalists, attempt.confirmedOrder, partnersOf(attempt));
    }
    this.error.set(kobBuildErrorMessage(error, this.gender()));
  }

  private showFinalDialog(finalists: [string, string], confirmedOrder: [string, string] | undefined, chosen: ReadonlyMap<string, string>): void {
    const first = chosen.get(finalists[0]) ?? null;
    this.finalRequest.set({ finalists, confirmedOrder, initialPartners: [first, first ? (chosen.get(finalists[1]) ?? null) : null] });
  }

  /** As duplas já gravadas, quando os finalistas ainda são os mesmos. */
  private savedPartners(): ReadonlyMap<string, string> {
    const { finalPartners, finalists } = this.view();
    if (!finalPartners || this.decisive().drift || !finalists) return new Map();
    return new Map([[finalists[0], finalPartners[0]], [finalists[1], finalPartners[1]]]);
  }

  private driftOf(drift: KobDrift, phase: KobStageView): { added: KobDriftRow[]; removed: KobDriftRow[] } | null {
    if (!drift) return null;
    const side = (ids: readonly string[]) => kobDriftSide(ids, phase, this.gender(), this.names());
    return { added: side(drift.added), removed: side(drift.removed) };
  }

  private buildFinalSides(): KobFinalSide[] {
    const final = this.view().final;
    const kob = final?.kob;
    if (!final || !kob?.finalists) return [];
    return (['A', 'B'] as const).map((key) => {
      const finalist = kob.finalists![key];
      const ids = [finalist, ...(key === 'A' ? kob.sideA : kob.sideB).filter((id) => id !== finalist)];
      return {
        players: ids.map((id) => ({ id, name: nameIn(this.names(), id), role: id === finalist ? 'Finalista' : pick(this.gender(), 'Parceira escolhida', 'Parceiro escolhido') })),
        scores: final.sets.map((set) => (key === 'A' ? set.a : set.b)),
        won: final.status === 'completed' && final.winnerSide === (key === 'A' ? 1 : 2),
      };
    });
  }

  private refreshTournament(key: string): void {
    const id = this.tournamentId();
    if (!this.gateway.claimRefresh(`${id}/${this.category().id}/${key}`)) return;
    // Torneio alheio (super admin) fica fora da lista do organizador e tem releitura própria.
    if (this.ctx.tournaments().some((t) => t.id === id)) void this.ctx.reloadTournaments().catch(() => undefined);
    else this.ctx.selectTournament(id, { forceReload: true });
  }
}
