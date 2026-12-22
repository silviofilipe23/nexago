import { afterNextRender, ChangeDetectionStrategy, Component, computed, ElementRef, inject, Injector, input, linkedSignal, signal } from '@angular/core';
import { Router } from '@angular/router';
import { ChaveamentoContextService } from '../chaveamento/chaveamento-context.service';
import type { TournamentInscription } from '../data/inscriptions-repository';
import { kobErrorDetails } from '../data/kob';
import {
  friendlyKobGenerationError,
  kobFieldNotice,
  kobGenerationError,
  kobGenerationPlan,
  kobQualifierOptions,
  maxKobGroupCount,
  moveKobAthlete,
  proposeKobGeneration,
  redistributeKobGroups,
  type KobGenerationDraft,
} from '../data/kob-generation';
import { kobQualifierText } from '../data/kob-plan-summary';
import { initialsOf } from '../data/mock-data';
import { generateCategoryBracket } from '../data/organizer-ops.service';
import { DEFAULT_KOB_CONFIG, KOB_MIN_GROUP_SIZE } from '../data/tournament-create.model';
import type { OrganizerTournament, OrganizerTournamentCategory } from '../data/tournament.model';
import { OgConfirmDialogComponent } from '../ui/confirm-dialog.component';
import { OgIconComponent } from '../ui/icon.component';
import { OgPageHeaderComponent } from '../ui/page-header.component';
import { KobGrupoCardComponent, type KobSeededAthlete } from './kob-grupo-card.component';
import { KobPublicarCardComponent } from './kob-publicar-card.component';
import { KobRodadasPreviaComponent } from './kob-rodadas-previa.component';

const DEFAULT_SET_TARGET = 21;

interface PendingRegeneration {
  title: string;
  message: string;
  confirmLabel: string;
  /** `force` apaga resultados: só depois de o servidor avisar que eles existem. */
  force: boolean;
}

/** "Gerar grupos e jogos" do Rei/Rainha da Praia: ocupa o lugar das cabeças de chave. Propõe os
 *  grupos em serpentina, deixa mover atletas e publica pela mesma callable dos outros formatos. */
@Component({
  selector: 'og-kob-grupos-editor',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [
    KobGrupoCardComponent,
    KobPublicarCardComponent,
    KobRodadasPreviaComponent,
    OgConfirmDialogComponent,
    OgIconComponent,
    OgPageHeaderComponent,
  ],
  host: { '(keydown.escape)': 'selectedId.set(null)' },
  template: `
    <og-page-header title="Gerar grupos e jogos" [subtitle]="subtitle()">
      <button type="button" class="og-ghost-btn og-kge-cancel" [disabled]="publishing()" (click)="cancel()">Cancelar</button>
    </og-page-header>

    <div class="og-content">
      @if (draft(); as d) {
        @if (notice(); as n) {
          <div class="og-kge-notice" role="status">
            <og-icon name="info" />
            <div>
              <strong>{{ n.title }}</strong>
              <p>{{ n.text }}</p>
            </div>
          </div>
        }
        <div class="og-kge-layout">
          <div class="og-kge-main">
            <section class="og-kge-config">
              <div>
                <div class="og-kge-label" id="og-kge-groups">Grupos</div>
                <div class="og-kge-stepper" role="group" aria-labelledby="og-kge-groups">
                  <button type="button" aria-label="Menos grupos" [disabled]="publishing() || d.groups.length <= 1" (click)="setGroupCount(d.groups.length - 1)">−</button>
                  <span aria-live="polite">{{ d.groups.length }}</span>
                  <button type="button" aria-label="Mais grupos" [disabled]="publishing() || d.groups.length >= maxGroups()" (click)="setGroupCount(d.groups.length + 1)">+</button>
                </div>
                <p>Divisão: {{ d.sizes.join(' · ') }}</p>
              </div>
              <div>
                <div class="og-kge-label" id="og-kge-qualifiers">Classificam para a segunda fase</div>
                <div class="og-kge-chips" role="group" aria-labelledby="og-kge-qualifiers">
                  @for (q of qualifierOptions(); track q) {
                    <button type="button" [class.active]="q === d.qualifiers" [attr.aria-pressed]="q === d.qualifiers" [disabled]="publishing()" (click)="setQualifiers(q)">
                      {{ q === 0 ? 'Sem segunda fase' : q }}
                    </button>
                  }
                </div>
                <p>{{ qualifierText() }}</p>
              </div>
            </section>

            <section>
              <div class="og-kge-head">
                <div>
                  <h2>Atletas por grupo</h2>
                  <p>Em serpentina, pela ordem de semeadura. Toque em {{ isFemale() ? 'uma' : 'um' }} atleta e escolha o grupo.</p>
                </div>
                <button type="button" class="og-kge-reset" [disabled]="publishing()" (click)="setGroupCount(d.groups.length)">
                  <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
                    <path d="M20 11a8 8 0 0 0-14-4.5L4 8.5" /><path d="M4 4v4.5h4.5" /><path d="M4 13a8 8 0 0 0 14 4.5l2-2" /><path d="M20 20v-4.5h-4.5" />
                  </svg>
                  Refazer a serpentina
                </button>
              </div>
              <div class="og-kge-groups">
                @for (g of d.groups; track g.id) {
                  <og-kob-grupo-card
                    [group]="g"
                    [athletes]="athletesOf(g.teamIds)"
                    [selectedId]="selectedId()"
                    [dropName]="dropNameFor(g.teamIds)"
                    [disabled]="publishing()"
                    (picked)="toggle($event)"
                    (dropped)="moveSelectedTo(g.id)"
                  />
                }
              </div>
              <p class="og-kge-sr" role="status">{{ announcement() }}</p>
            </section>

            <og-kob-rodadas-previa [groups]="d.groups" [names]="names()" [gender]="category().gender" />
          </div>

          <og-kob-publicar-card
            class="og-kge-side"
            [rows]="plan().rows"
            [total]="plan().total"
            [error]="layoutError() ?? serverError()"
            [blocked]="layoutError() !== null"
            [publishing]="publishing()"
            (publish)="requestPublish()"
          />
        </div>
      } @else {
        <section class="og-kge-empty">
          <og-icon name="users" [size]="22" />
          <h2>Faltam atletas para montar os grupos</h2>
          <p>{{ emptyText() }}</p>
        </section>
      }
    </div>

    @if (pending(); as p) {
      <og-confirm-dialog
        [title]="p.title"
        [message]="p.message"
        [confirmLabel]="p.confirmLabel"
        [destructive]="true"
        (confirmed)="confirmRegeneration(p)"
        (cancelled)="pending.set(null)"
      />
    }
  `,
  styleUrl: './kob-grupos-editor.component.scss',
})
export class KobGruposEditorComponent {
  readonly tournament = input.required<OrganizerTournament>();
  readonly category = input.required<OrganizerTournamentCategory>();
  /** Inscrições pagas da categoria, na ordem de semeadura. */
  readonly inscriptions = input.required<readonly TournamentInscription[]>();

  private readonly router = inject(Router);
  private readonly ctx = inject(ChaveamentoContextService);
  private readonly injector = inject(Injector);
  private readonly host = inject<ElementRef<HTMLElement>>(ElementRef);

  /** Callable da geração. Campo, e não o import direto, para o spec trocar sem Firebase. */
  private readonly generateCall: typeof generateCategoryBracket = generateCategoryBracket;

  protected readonly publishing = signal(false);
  protected readonly serverError = signal<string | null>(null);
  protected readonly pending = signal<PendingRegeneration | null>(null);
  protected readonly selectedId = signal<string | null>(null);
  protected readonly announcement = signal('');

  protected readonly athletes = computed<KobSeededAthlete[]>(() => {
    const byTeam = new Map(this.inscriptions().flatMap((i) => (i.teamId ? [[i.teamId, i] as const] : [])));
    return [...byTeam].map(([teamId, inscription], index) => {
      const athlete = inscription.participants[0];
      const name = athlete?.name ?? inscription.teamName;
      return { teamId, name, initials: initialsOf(name), photoUrl: athlete?.photoUrl ?? null, seed: index + 1 };
    });
  });
  private readonly athleteById = computed(() => new Map(this.athletes().map((a) => [a.teamId, a])));
  protected readonly names = computed(() => new Map(this.athletes().map((a) => [a.teamId, a.name])));
  private readonly seeds = computed(() => this.athletes().map((a) => a.teamId));

  private readonly planned = computed(() => this.category().kobConfig ?? DEFAULT_KOB_CONFIG);
  protected readonly draft = linkedSignal<KobGenerationDraft | null>(() => proposeKobGeneration(this.seeds(), this.planned()));

  protected readonly isFemale = computed(() => this.category().gender === 'female');
  protected readonly maxGroups = computed(() => maxKobGroupCount(this.seeds().length));
  protected readonly qualifierOptions = computed(() => kobQualifierOptions(this.seeds().length, this.draft()?.groups.length ?? 1));

  protected readonly qualifierText = computed(() => {
    const draft = this.draft();
    return draft ? kobQualifierText(this.configOf(draft), this.category().gender) : '';
  });
  protected readonly notice = computed(() => {
    const draft = this.draft();
    return draft ? kobFieldNotice(this.seeds().length, this.planned(), draft, this.category().gender) : null;
  });
  protected readonly plan = computed(() => {
    const draft = this.draft();
    return draft ? kobGenerationPlan(draft) : { rows: [], total: 0 };
  });
  protected readonly layoutError = computed(() => {
    const draft = this.draft();
    return draft ? kobGenerationError(draft, this.seeds()) : null;
  });

  private readonly paidLabel = computed(() => {
    const count = this.seeds().length;
    const paid = this.isFemale() ? 'paga' : 'pago';
    return count === 1 ? `1 atleta ${paid}` : `${count} atletas ${paid}s`;
  });

  protected readonly subtitle = computed(() => {
    const { pointsPerWin } = this.planned();
    const points = `${pointsPerWin} ${pointsPerWin === 1 ? 'ponto' : 'pontos'} por vitória`;
    return [this.paidLabel(), this.setsLabel(), points].filter(Boolean).join(' · ');
  });

  protected readonly emptyText = computed(() => {
    const count = this.seeds().length;
    const base = `Um grupo precisa de ao menos ${KOB_MIN_GROUP_SIZE} atletas com inscrição paga.`;
    return count === 0 ? `${base} Ainda não há nenhuma.` : `${base} Por enquanto: ${this.paidLabel()}.`;
  });

  private setsLabel(): string {
    const { bestOf, setTarget } = this.category();
    if (!bestOf) return '';
    const target = setTarget ?? DEFAULT_SET_TARGET;
    return bestOf === 'singleSet' ? `set único até ${target}` : `melhor de 3 sets até ${target}`;
  }

  protected athletesOf(teamIds: readonly string[]): KobSeededAthlete[] {
    return teamIds.flatMap((id) => this.athleteById().get(id) ?? []);
  }

  protected dropNameFor(teamIds: readonly string[]): string | null {
    const id = this.selectedId();
    if (!id || teamIds.includes(id)) return null;
    return this.names().get(id)?.trim().split(/\s+/)[0] ?? null;
  }

  protected toggle(teamId: string): void {
    this.selectedId.update((current) => (current === teamId ? null : teamId));
  }

  protected moveSelectedTo(groupId: string): void {
    const teamId = this.selectedId();
    const draft = this.draft();
    if (!teamId || !draft) return;
    this.applyDraft(moveKobAthlete(draft, teamId, groupId));
    this.announcement.set(`${this.names().get(teamId) ?? 'Atleta'} foi para o Grupo ${groupId}.`);
    this.focusAthlete(teamId);
  }

  /** O botão tocado some com a mudança: o foco segue a pessoa, no grupo novo. */
  private focusAthlete(teamId: string): void {
    afterNextRender(
      () => {
        const buttons = this.host.nativeElement.querySelectorAll<HTMLElement>('[data-athlete]');
        [...buttons].find((button) => button.dataset['athlete'] === teamId)?.focus();
      },
      { injector: this.injector },
    );
  }

  /** Também é o "Refazer a serpentina", com a quantidade atual. */
  protected setGroupCount(groupCount: number): void {
    const draft = this.draft();
    if (draft) this.applyDraft(redistributeKobGroups(this.seeds(), groupCount, draft.qualifiers));
  }

  protected setQualifiers(qualifiers: number): void {
    const draft = this.draft();
    if (draft) this.applyDraft({ ...draft, qualifiers });
  }

  private applyDraft(draft: KobGenerationDraft): void {
    this.draft.set(draft);
    this.selectedId.set(null);
    this.serverError.set(null);
  }

  private configOf(draft: KobGenerationDraft): { groupCount: number; groupSize: number; qualifiers: number; pointsPerWin: number } {
    return {
      groupCount: draft.groups.length,
      groupSize: Math.max(...draft.sizes),
      qualifiers: draft.qualifiers,
      pointsPerWin: this.planned().pointsPerWin,
    };
  }

  protected requestPublish(): void {
    if (this.publishing() || this.layoutError()) return;
    if (!this.category().bracketStatus) {
      void this.publish(false);
      return;
    }
    this.pending.set({
      title: 'Refazer os grupos e jogos?',
      message: 'Esta categoria já tem grupos publicados. Os jogos atuais, com horários e quadras, serão trocados pelos novos.',
      confirmLabel: 'Refazer grupos',
      force: false,
    });
  }

  protected confirmRegeneration(pending: PendingRegeneration): void {
    this.pending.set(null);
    void this.publish(pending.force);
  }

  private async publish(force: boolean): Promise<void> {
    const draft = this.draft();
    if (!draft || this.publishing()) return;
    this.publishing.set(true);
    this.serverError.set(null);
    this.selectedId.set(null);
    try {
      await this.generateCall({
        tournamentId: this.tournament().id,
        categoryId: this.category().id,
        format: 'king_of_beach',
        seeds: this.seeds(),
        groupsPreview: draft.groups,
        bracketConfig: this.configOf(draft),
        force,
      });
    } catch (error) {
      this.handlePublishError(error, force);
      this.publishing.set(false);
      return;
    }
    await this.openBracket();
    this.publishing.set(false);
  }

  /** Com jogo iniciado o servidor recusa sem `force`; repetir apaga resultados, então a
   *  mensagem dele vira uma segunda confirmação, como nos outros formatos. */
  private handlePublishError(error: unknown, force: boolean): void {
    const message = friendlyKobGenerationError(error);
    if (kobErrorDetails(error).reason !== 'bracket_has_results' || force) {
      this.serverError.set(message);
      return;
    }
    this.pending.set({
      title: 'Esta categoria já tem jogos iniciados',
      message: `${message} Não há como recuperar.`,
      confirmLabel: 'Refazer e apagar',
      force: true,
    });
  }

  /** Já publicou: falha ao recarregar não vira erro de publicação, o Chaveamento lê de novo. */
  private async openBracket(): Promise<void> {
    const tournamentId = this.tournament().id;
    const categoryId = this.category().id;
    this.ctx.selectTournament(tournamentId);
    this.ctx.selectCategory(categoryId);
    const reloads = await Promise.allSettled([this.ctx.reloadTournaments(), this.ctx.reloadMatches()]);
    const failed = reloads.find((result) => result.status === 'rejected');
    if (failed) console.warn('Gerar grupos: publicado, mas a lista de jogos não recarregou', failed.reason);
    await this.router.navigate(['/painel/eventos', tournamentId, 'categorias', categoryId, 'chave']);
  }

  protected cancel(): void {
    void this.router.navigate(['/painel/eventos', this.tournament().id, 'categorias', this.category().id]);
  }
}
