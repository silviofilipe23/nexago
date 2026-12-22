import { ChangeDetectionStrategy, Component, DestroyRef, computed, effect, inject, input, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import type { VotingCategoryConfig, VotingConfig, VotingStandings } from '../data/tournament-voting';
import type { OrganizerTournament, OrganizerTournamentCategory } from '../data/tournament.model';
import { OgCardComponent } from '../ui/card.component';
import { OgConfirmDialogComponent } from '../ui/confirm-dialog.component';
import { OgIconComponent } from '../ui/icon.component';
import { OgPageHeaderComponent } from '../ui/page-header.component';
import { DestaqueConfigApi } from './destaque-config.api';
import {
  DEFAULT_AWARD_NAME,
  FEMALE_AWARD_NAME,
  friendlyVotingError,
  isActivePhase,
  isLockedPhase,
  votableCategories,
} from './destaque-config.logic';
import { votingRulesText } from './voting-rules-text';

type RowDraft = VotingCategoryConfig;

/** Quanto o aviso de sucesso fica na tela; erro fica até o organizador fechar ou agir de novo. */
const SUCCESS_TOAST_MS = 3000;

/** O1 · Ligar e configurar a votação do destaque: liga/desliga, nome do prêmio e prêmio por categoria. */
@Component({
  selector: 'og-destaque-config',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [RouterLink, OgPageHeaderComponent, OgCardComponent, OgConfirmDialogComponent, OgIconComponent],
  templateUrl: './destaque-config.component.html',
  styleUrl: './destaque-config.component.scss',
})
export class DestaqueConfigComponent {
  /** `:id` do torneio (router input binding). */
  readonly id = input.required<string>();

  private readonly api = inject(DestaqueConfigApi);
  private toastTimer: ReturnType<typeof setTimeout> | null = null;

  protected readonly femaleAwardName = FEMALE_AWARD_NAME;
  protected readonly tournament = signal<Pick<OrganizerTournament, 'categories' | 'qualifyLinks'> | null>(null);
  /** `undefined` = ainda carregando; `null` = doc ausente (votação nunca ligada). */
  protected readonly config = signal<VotingConfig | null | undefined>(undefined);
  protected readonly standings = signal<Record<string, VotingStandings>>({});
  protected readonly loadFailed = signal(false);

  protected readonly enabled = signal(false);
  protected readonly awardName = signal(DEFAULT_AWARD_NAME);
  protected readonly rows = signal<Record<string, RowDraft>>({});
  private readonly hydrated = signal(false);

  protected readonly saving = signal(false);
  protected readonly feedback = signal<string | null>(null);
  protected readonly feedbackIsError = signal(false);
  protected readonly confirmNames = signal<string[] | null>(null);
  protected readonly manualCopy = signal(false);

  protected readonly categories = computed(() => {
    const t = this.tournament();
    return t ? votableCategories(t) : [];
  });
  /** Categorias com a votação ligada no rascunho (contador do cabeçalho da tabela). */
  protected readonly activeCount = computed(() => this.categories().filter((c) => this.row(c.id).enabled).length);
  protected readonly loading = computed(() => this.tournament() === null || this.config() === undefined);
  protected readonly effectiveAwardName = computed(() => this.awardName().trim() || DEFAULT_AWARD_NAME);
  protected readonly rulesText = computed(() => votingRulesText(this.effectiveAwardName()));
  protected readonly confirmMessage = computed(() => {
    const names = this.confirmNames() ?? [];
    const subject = names.length === 1 ? 'desta categoria' : 'destas categorias';
    return `Desligar cancela a votação ${subject} (${names.join(', ')}) e ela não volta a abrir.`;
  });

  constructor() {
    inject(DestroyRef).onDestroy(() => this.clearToastTimer());
    effect((onCleanup) => {
      const id = this.id();
      this.hydrated.set(false);
      const stops = [
        this.api.watchTournament(id, (t) => this.tournament.set(t), () => this.loadFailed.set(true)),
        this.api.watchConfig(id, (c) => this.config.set(c), () => this.loadFailed.set(true)),
        this.api.watchStandings(id, (s) => this.standings.set(s), () => this.loadFailed.set(true)),
      ];
      onCleanup(() => stops.forEach((stop) => stop()));
    });
    // Rascunho nasce uma vez com o que está gravado; depois só o organizador mexe.
    effect(() => {
      const config = this.config();
      if (this.hydrated() || this.tournament() === null || config === undefined) return;
      this.enabled.set(config?.enabled ?? false);
      this.awardName.set(config?.awardName || DEFAULT_AWARD_NAME);
      this.rows.set(Object.fromEntries(this.categories().map((c) => [c.id, config?.categories[c.id] ?? emptyRow()])));
      this.hydrated.set(true);
    });
  }

  protected row(categoryId: string): RowDraft {
    return this.rows()[categoryId] ?? emptyRow();
  }

  protected phaseOf(categoryId: string): VotingStandings['phase'] | undefined {
    return this.standings()[categoryId]?.phase;
  }

  protected locked(categoryId: string): boolean {
    return isLockedPhase(this.phaseOf(categoryId));
  }

  protected lockedLabel(categoryId: string): string {
    switch (this.phaseOf(categoryId)) {
      case 'cancelled':
        return 'Cancelada';
      case 'announced':
        return 'Destaque anunciado';
      case 'closed':
        return 'Encerrada';
      default:
        return '';
    }
  }

  protected athletes(categoryId: string): string {
    const n = this.standings()[categoryId]?.candidateCount;
    return n ? String(n) : '—';
  }

  protected isFemale(c: OrganizerTournamentCategory): boolean {
    return c.gender === 'female';
  }

  protected isMixed(c: OrganizerTournamentCategory): boolean {
    return c.gender === 'mixed';
  }

  protected setEnabled(value: boolean): void {
    this.enabled.set(value);
  }

  protected toggleRow(categoryId: string): void {
    if (this.locked(categoryId)) return;
    const row = this.row(categoryId);
    this.patchRow(categoryId, { enabled: !row.enabled });
  }

  protected setPrize(categoryId: string, value: string): void {
    this.patchRow(categoryId, { prizeText: value });
  }

  protected setCustomName(categoryId: string, value: string): void {
    this.patchRow(categoryId, { customAwardName: value });
  }

  protected onAwardName(event: Event): void {
    this.awardName.set((event.target as HTMLInputElement).value);
  }

  protected onText(event: Event, apply: (value: string) => void): void {
    apply((event.target as HTMLInputElement).value);
  }

  protected async save(): Promise<void> {
    if (this.saving()) return;
    const activeOff = this.categories().filter((c) => isActivePhase(this.phaseOf(c.id)) && (!this.enabled() || !this.row(c.id).enabled));
    if (activeOff.length > 0) {
      this.confirmNames.set(activeOff.map((c) => c.name));
      return;
    }
    await this.persist();
  }

  protected async confirmSave(): Promise<void> {
    this.confirmNames.set(null);
    await this.persist();
  }

  protected async copyRules(): Promise<void> {
    try {
      await navigator.clipboard.writeText(this.rulesText());
      this.manualCopy.set(false);
      this.showFeedback('Texto copiado.', false);
    } catch {
      this.manualCopy.set(true);
      this.showFeedback('Seu navegador não deixou copiar. Selecione o texto abaixo e copie manualmente.', true);
    }
  }

  private patchRow(categoryId: string, patch: Partial<RowDraft>): void {
    this.rows.update((rows) => ({ ...rows, [categoryId]: { ...this.row(categoryId), ...patch } }));
  }

  private payload() {
    const categories = Object.fromEntries(
      this.categories()
        .filter((c) => !this.locked(c.id))
        .map((c) => {
          const row = this.row(c.id);
          const custom = this.isMixed(c) ? (row.customAwardName ?? '').trim() : '';
          return [c.id, { enabled: row.enabled, prizeText: row.prizeText.trim(), customAwardName: custom || null }];
        }),
    );
    return { tournamentId: this.id(), enabled: this.enabled(), awardName: this.effectiveAwardName(), categories };
  }

  private async persist(): Promise<void> {
    this.saving.set(true);
    try {
      await this.api.save(this.payload());
      this.showFeedback('Configuração salva.', false);
    } catch (e) {
      this.showFeedback(friendlyVotingError(e), true);
    } finally {
      this.saving.set(false);
    }
  }

  protected dismissFeedback(): void {
    this.clearToastTimer();
    this.feedback.set(null);
  }

  private showFeedback(message: string, isError: boolean): void {
    this.clearToastTimer();
    this.feedback.set(message);
    this.feedbackIsError.set(isError);
    if (!isError) this.toastTimer = setTimeout(() => this.feedback.set(null), SUCCESS_TOAST_MS);
  }

  private clearToastTimer(): void {
    if (this.toastTimer !== null) clearTimeout(this.toastTimer);
    this.toastTimer = null;
  }
}

function emptyRow(): RowDraft {
  return { enabled: false, prizeText: '', customAwardName: null };
}
