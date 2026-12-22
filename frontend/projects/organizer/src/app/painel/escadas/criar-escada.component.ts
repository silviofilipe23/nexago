import { ChangeDetectionStrategy, Component, computed, inject, signal } from '@angular/core';
import { Router } from '@angular/router';
import { spDayKey } from '../data/auto-schedule-preview';
import { createLadder } from '../data/ladders-repository';
import { OgCardComponent } from '../ui/card.component';
import { OgFormFieldComponent } from '../ui/form-field.component';
import { OgIconComponent } from '../ui/icon.component';
import { OgReviewRowComponent } from '../ui/review-row.component';
import { OgSelectChipsComponent } from '../ui/select-chips.component';
import { OgToggleRowComponent } from '../ui/toggle-row.component';
import { OgWizardShellComponent } from '../ui/wizard-shell.component';
import { friendlyLadderError } from './escada-errors';
import { EscadaVitrineCamposComponent } from './escada-vitrine-campos.component';
import {
  LADDER_SPORTS,
  MAX_DIVISIONS,
  ROUND_WEEK_OPTIONS,
  calendarErrors,
  createPayload,
  divisionErrors,
  emptyLadderDraft,
  formatDayKey,
  identityErrors,
  ladderSportLabel,
  parseFinalRound,
  roundCalendar,
  splitCategories,
  upcomingMondays,
  type LadderDivisionDraft,
  type LadderDraft,
} from './escada.model';

type Step = 1 | 2 | 3 | 4;

const STEP_LABELS = ['Liga', 'Divisões', 'Calendário', 'Revisão'] as const;
const MONDAY_OPTIONS = 16;

/** Wizard curto da liga em escada, o Ranking Escada em que cada rodada é uma etapa (nome, esporte, divisões, categorias, data da 1ª
 *  rodada, duração). Cria o ranking em rascunho; a lista e a publicação vêm depois, na tela
 *  do ranking, porque é lá que o organizador volta várias vezes até os convites fecharem. */
@Component({
  selector: 'og-criar-escada',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [
    OgWizardShellComponent,
    OgCardComponent,
    OgFormFieldComponent,
    OgSelectChipsComponent,
    OgToggleRowComponent,
    OgReviewRowComponent,
    OgIconComponent,
    EscadaVitrineCamposComponent,
  ],
  template: `
    <og-wizard-shell
      flow="Liga em escada"
      [steps]="stepLabels"
      [step]="step()"
      [unlockedUpTo]="unlockedUpTo()"
      [title]="titles[step() - 1]!"
      [subtitle]="subtitles[step() - 1]!"
      [ctaLabel]="step() === 4 ? 'Criar liga' : 'Continuar'"
      [ctaDisabled]="stepErrors().length > 0"
      [ctaBusy]="saving()"
      ctaBusyLabel="Criando…"
      busyTitle="Criando a liga…"
      busyDescription="Gravando o rascunho. A lista de atletas vem no próximo passo."
      [showDraft]="false"
      (cta)="onCta()"
      (back)="goToStep(step() - 1)"
      (stepSelected)="goToStep($event)"
    >
      @switch (step()) {
        @case (1) {
          <og-card title="Identidade">
            <og-form-field label="Nome da liga" forId="og-escada-name">
              <input
                id="og-escada-name"
                class="og-input-el"
                maxlength="80"
                [value]="draft().name"
                (input)="patch({ name: $any($event.target).value })"
                placeholder="Ex.: Liga Padel PVA do Leste 2027"
              />
            </og-form-field>
            <div style="margin-top:16px">
              <og-form-field label="Esporte">
                <og-select-chips [options]="sportLabels" [active]="sportLabel()" (changed)="setSport($event)" />
              </og-form-field>
            </div>
          </og-card>
          <og-card title="Na lista de ligas do atleta">
            <og-escada-vitrine-campos [value]="draft()" (changed)="patch($event)" />
          </og-card>
          <p class="og-escada-note">
            Cada rodada é uma etapa da liga e forma grupos de 4 pela posição na lista. O grupo joga 3 jogos de duplas com o parceiro girando, e no
            fim da rodada cada um sobe ou desce até 2 grupos.
          </p>
        }
        @case (2) {
          @for (d of draft().divisions; track $index; let i = $index) {
            <og-card [title]="'Divisão ' + (i + 1)">
              <div class="og-field-grid">
                <og-form-field label="Nome" [forId]="'og-escada-div-' + i">
                  <input
                    [id]="'og-escada-div-' + i"
                    class="og-input-el"
                    maxlength="40"
                    [value]="d.label"
                    (input)="patchDivision(i, { label: $any($event.target).value })"
                    placeholder="Ex.: Masculino"
                  />
                </og-form-field>
                <og-form-field label="Categorias, da mais forte para a mais fraca" [forId]="'og-escada-cat-' + i">
                  <input
                    [id]="'og-escada-cat-' + i"
                    class="og-input-el"
                    [value]="d.categoriesText"
                    (input)="patchDivision(i, { categoriesText: $any($event.target).value })"
                    placeholder="A, B, C"
                  />
                </og-form-field>
              </div>
              <div class="og-escada-div-foot">
                <span class="og-escada-cats">
                  @for (c of categoriesOf(d); track c) {
                    <span class="og-chip">{{ c }}</span>
                  }
                </span>
                @if (draft().divisions.length > 1) {
                  <button type="button" class="og-ghost-btn" (click)="removeDivision(i)">Remover divisão</button>
                }
              </div>
            </og-card>
          }
          @if (draft().divisions.length < maxDivisions) {
            <button type="button" class="og-mini-btn og-escada-add" (click)="addDivision()">
              <og-icon name="plus" [size]="14" />Adicionar divisão
            </button>
          }
          <p class="og-escada-note">
            Cada divisão tem lista e grupos próprios, no mesmo calendário. Quem termina a rodada no Grupo 1 passa para a primeira
            categoria da divisão.
          </p>
        }
        @case (3) {
          <og-card title="Rodadas">
            <div class="og-field-grid">
              <og-form-field label="Início da 1ª rodada (segunda-feira)" forId="og-escada-start">
                <select id="og-escada-start" class="og-select-el" (change)="patch({ firstRoundStartsOn: $any($event.target).value })">
                  @for (m of mondays; track m) {
                    <option [value]="m" [selected]="m === draft().firstRoundStartsOn">{{ formatDay(m) }}</option>
                  }
                </select>
              </og-form-field>
              <og-form-field label="Duração de cada rodada">
                <og-select-chips [options]="weekLabels" [active]="weekLabel(draft().roundWeeks)" (changed)="setWeeks($event)" />
              </og-form-field>
              <og-form-field label="Número de rodadas (vazio = sem fim definido)" forId="og-escada-final">
                <input
                  id="og-escada-final"
                  class="og-input-el og-input-mono"
                  inputmode="numeric"
                  [value]="draft().finalRoundText"
                  (input)="patch({ finalRoundText: $any($event.target).value })"
                  placeholder="Ex.: 15"
                />
              </og-form-field>
            </div>
            <div style="margin-top:16px">
              <og-toggle-row
                title="Aceitar novatos durante a temporada"
                desc="Quem entra pelo link depois da 1ª rodada vai para o fim da lista na rodada seguinte."
                [on]="draft().acceptsNewcomers"
                (toggled)="patch({ acceptsNewcomers: $event })"
              />
            </div>
          </og-card>
          <div class="og-banner">
            Rodada 1: de <strong>{{ formatDay(draft().firstRoundStartsOn) }}</strong> a {{ formatDay(calendar().lastDay) }}.
            Ela fecha sozinha às 12h de {{ formatDay(calendar().closesOn) }} e a próxima é publicada. O grupo tem até o fim de
            {{ formatDay(calendar().proposalBy) }} para propor uma data, senão o responsável leva W.O.
          </div>
        }
        @case (4) {
          <og-card title="Revisão">
            <og-review-row label="Nome" [value]="draft().name.trim()" (edit)="goToStep(1)" />
            <og-review-row label="Esporte" [value]="sportLabel()" (edit)="goToStep(1)" />
            <og-review-row label="Cidade" [value]="placeSummary()" (edit)="goToStep(1)" />
            <og-review-row label="Para os atletas" [value]="draft().listed ? 'Aparece na lista de ligas' : 'Só por link'" (edit)="goToStep(1)" />
            <og-review-row label="Divisões" [value]="divisionsSummary()" (edit)="goToStep(2)" />
            <og-review-row label="1ª rodada" [value]="formatDay(draft().firstRoundStartsOn)" (edit)="goToStep(3)" />
            <og-review-row label="Cada rodada" [value]="weekLabel(draft().roundWeeks)" (edit)="goToStep(3)" />
            <og-review-row label="Etapas (rodadas)" [value]="finalRoundSummary()" (edit)="goToStep(3)" />
            <og-review-row label="Novatos" [value]="draft().acceptsNewcomers ? 'Aceita durante a temporada' : 'Só a lista inicial'" (edit)="goToStep(3)" />
          </og-card>
          <p class="og-escada-note">
            {{ listedNote() }} Nenhum atleta é avisado ainda: depois de criar, você importa a lista e publica a 1ª rodada.
          </p>
        }
      }

      @if (stepErrors().length > 0 && touched()) {
        <div class="og-banner" role="status">
          @for (e of stepErrors(); track e) {
            <div>{{ e }}</div>
          }
        </div>
      }
      @if (error(); as msg) {
        <div class="og-alert" role="alert">{{ msg }}</div>
      }
    </og-wizard-shell>
  `,
  styles: `
    .og-escada-note {
      margin: 0;
      font-family: var(--nx-font-ui);
      font-size: 13px;
      line-height: 1.5;
      color: var(--nx-text-mute);
    }
    .og-escada-div-foot {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 12px;
      margin-top: 12px;
    }
    .og-escada-cats {
      display: flex;
      gap: 6px;
      flex-wrap: wrap;
    }
    .og-escada-add {
      align-self: flex-start;
    }
  `,
})
export class CriarEscadaComponent {
  private readonly router = inject(Router);

  protected readonly stepLabels = STEP_LABELS;
  protected readonly titles = ['Nova liga em escada', 'Divisões e categorias', 'Calendário', 'Revisar e criar'];
  protected readonly subtitles = [
    'Ranking Escada: lista única, grupos de 4 e sobe e desce a cada rodada, que é uma etapa da liga.',
    'Ex.: Masculino com categorias A, B e C.',
    'Rodadas começam na segunda às 00h, no horário de Brasília.',
    'Confira antes de criar. A data da 1ª rodada ainda pode mudar enquanto for rascunho.',
  ];
  protected readonly sportLabels = LADDER_SPORTS.map((s) => s.label);
  protected readonly weekLabels = ROUND_WEEK_OPTIONS.map((w) => this.weekLabel(w));
  protected readonly maxDivisions = MAX_DIVISIONS;

  private readonly today = spDayKey(new Date());
  protected readonly mondays = upcomingMondays(this.today, MONDAY_OPTIONS);

  protected readonly step = signal<Step>(1);
  private readonly furthest = signal<Step>(1);
  protected readonly draft = signal<LadderDraft>(emptyLadderDraft(this.mondays[0]!));
  protected readonly saving = signal(false);
  protected readonly error = signal<string | null>(null);
  /** Só mostra os erros depois que o organizador mexeu em algo: campo vazio no primeiro
   *  passo não é erro ainda, é o começo. */
  protected readonly touched = signal(false);

  protected readonly unlockedUpTo = computed(() => this.furthest());
  protected readonly sportLabel = computed(() => ladderSportLabel(this.draft().sport));
  protected readonly calendar = computed(() =>
    roundCalendar(this.draft().firstRoundStartsOn, this.draft().roundWeeks * 7),
  );
  protected readonly stepErrors = computed(() => {
    const d = this.draft();
    switch (this.step()) {
      case 1:
        return identityErrors(d);
      case 2:
        return divisionErrors(d);
      case 3:
        return calendarErrors(d, this.today);
      default:
        return [...identityErrors(d), ...divisionErrors(d), ...calendarErrors(d, this.today)];
    }
  });
  protected readonly divisionsSummary = computed(() =>
    this.draft()
      .divisions.map((d) => `${d.label.trim()} (${splitCategories(d.categoriesText).join(', ')})`)
      .join(' · '),
  );
  protected readonly finalRoundSummary = computed(() => {
    const n = parseFinalRound(this.draft().finalRoundText);
    return typeof n === 'number' ? `${n} rodadas` : 'Sem fim definido';
  });

  protected readonly placeSummary = computed(() => {
    const { city, state } = this.draft();
    return [city, state].filter(Boolean).join(' · ') || 'Não informada';
  });
  /** Aberta a novatos e visível, a liga já recebe quem quiser entrar antes da 1ª rodada. */
  protected readonly listedNote = computed(() => {
    const d = this.draft();
    if (!d.listed) return 'A liga nasce escondida dos atletas.';
    return d.acceptsNewcomers
      ? 'A liga já aparece para os atletas, e quem tem conta pode entrar pela página dela.'
      : 'A liga já aparece para os atletas.';
  });

  protected formatDay(key: string): string {
    return formatDayKey(key);
  }

  protected weekLabel(weeks: number): string {
    return weeks === 1 ? '1 semana' : `${weeks} semanas`;
  }

  protected categoriesOf(d: LadderDivisionDraft): string[] {
    return splitCategories(d.categoriesText);
  }

  protected patch(change: Partial<LadderDraft>): void {
    this.touched.set(true);
    this.draft.update((d) => ({ ...d, ...change }));
  }

  protected setSport(label: string): void {
    const sport = LADDER_SPORTS.find((s) => s.label === label);
    if (sport) this.patch({ sport: sport.code });
  }

  protected setWeeks(label: string): void {
    const weeks = ROUND_WEEK_OPTIONS.find((w) => this.weekLabel(w) === label);
    if (weeks) this.patch({ roundWeeks: weeks });
  }

  protected patchDivision(index: number, change: Partial<LadderDivisionDraft>): void {
    this.patch({ divisions: this.draft().divisions.map((d, i) => (i === index ? { ...d, ...change } : d)) });
  }

  protected addDivision(): void {
    this.patch({ divisions: [...this.draft().divisions, { label: '', categoriesText: 'A, B, C' }] });
  }

  protected removeDivision(index: number): void {
    this.patch({ divisions: this.draft().divisions.filter((_, i) => i !== index) });
  }

  protected goToStep(target: number): void {
    if (target < 1 || target > 4 || target > this.furthest()) return;
    this.error.set(null);
    this.step.set(target as Step);
  }

  protected onCta(): void {
    this.touched.set(true);
    if (this.stepErrors().length > 0) return;
    if (this.step() < 4) {
      const next = (this.step() + 1) as Step;
      this.furthest.update((f) => (next > f ? next : f));
      this.step.set(next);
      return;
    }
    void this.create();
  }

  private async create(): Promise<void> {
    this.saving.set(true);
    this.error.set(null);
    try {
      const { ladderId } = await createLadder(createPayload(this.draft()));
      await this.router.navigate(['/painel/escadas', ladderId]);
    } catch (e) {
      this.error.set(friendlyLadderError(e, 'Não foi possível criar a liga. Tente de novo em instantes.'));
    } finally {
      this.saving.set(false);
    }
  }
}
