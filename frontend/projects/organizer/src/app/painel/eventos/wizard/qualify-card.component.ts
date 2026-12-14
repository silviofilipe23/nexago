import { ChangeDetectionStrategy, Component, computed, effect, input, output, signal } from '@angular/core';
import { formatCentsInputValue, parseBRLInputToCents } from '../../data/tournament-collected';
import { qualifyDraftError, type CategoryQualifyDraft, type TournamentCategoryDraft } from '../../data/tournament-create.model';
import { OgCardComponent } from '../../ui/card.component';
import { OgFormFieldComponent } from '../../ui/form-field.component';
import { OgStepperStaticComponent } from '../../ui/stepper-static.component';
import { OgToggleRowComponent } from '../../ui/toggle-row.component';
import { datetimeToInput, inputToDatetime } from './datetime-input';

const DEFAULT_QUALIFY_SPOTS = 4;
const DEFAULT_QUALIFY_CAPACITY = 16;
const SPOTS_RANGE = [1, 32] as const;
const CAPACITY_RANGE = [2, 128] as const;

/** Card "Qualify" do construtor de categoria: liga/desliga a pré-etapa e edita suas vagas,
 *  limite, taxa e início. Só apresenta — quem guarda o rascunho é o wizard (`qualifyChange`). */
@Component({
  selector: 'og-qualify-card',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgCardComponent, OgFormFieldComponent, OgStepperStaticComponent, OgToggleRowComponent],
  template: `
    <og-card>
      <div class="og-qualify-head">
        <div class="og-qualify-head-text">
          <div class="og-card-title">Qualify</div>
          <p class="og-wizard-hint">Pré-etapa que disputa vagas na chave principal</p>
        </div>
        <og-toggle-row
          class="og-qualify-toggle"
          title="Esta categoria tem qualify"
          [desc]="toggleLocked() ? 'O qualify já tem inscritos.' : ''"
          [on]="!!qualify()"
          [disabled]="toggleLocked()"
          (toggled)="onToggle($event)"
        />
      </div>
      @if (qualify(); as q) {
        <div class="og-field-grid" style="margin-top:14px">
          <og-stepper-static label="Vagas via qualify" [value]="'' + q.spots" [disabled]="q.locked" (bump)="bumpSpots(q, $event)" />
          <og-stepper-static label="Limite de inscritos no qualify" [value]="'' + q.capacity" [disabled]="q.locked" (bump)="bumpCapacity(q, $event)" />
        </div>
        @if (q.locked) {
          <p class="og-wizard-hint">A chave do qualify já foi publicada.</p>
        }
        <div class="og-field-grid" style="margin-top:14px">
          <og-form-field label="Taxa do qualify">
            <div class="og-input og-brl-input">
              <span class="og-brl-prefix">R$</span>
              <input type="text" inputmode="decimal" placeholder="0,00" [value]="priceText()" (input)="onPriceInput($any($event.target).value)" />
            </div>
          </og-form-field>
          <og-form-field label="Início do qualify">
            <input
              class="og-input-el"
              type="datetime-local"
              [min]="windowValue(startWindow()?.min)"
              [max]="windowValue(startWindow()?.max)"
              [value]="startsAtValue()"
              aria-describedby="qualify-start-help"
              [attr.aria-invalid]="startError() ? 'true' : null"
              (input)="patch({ startsAt: toDate($any($event.target).value) })"
            />
          </og-form-field>
        </div>
        @if (startError(); as msg) {
          <p id="qualify-start-help" class="og-wizard-error" role="alert">{{ msg }}</p>
        } @else {
          <p id="qualify-start-help" class="og-wizard-hint">Sem horário, o qualify segue a agenda geral do torneio.</p>
        }
        @if (q.startsAt) {
          <button type="button" class="og-ghost-btn" style="margin-top:10px" (click)="patch({ startsAt: null })">Remover horário</button>
        }
        <p class="og-wizard-hint">Chave principal com até {{ category().spots + q.spots }} equipes</p>
        @if (error(); as msg) {
          <p class="og-wizard-error" role="alert">{{ msg }}</p>
        }
      }
    </og-card>
  `,
  styles: `
    .og-qualify-head {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 16px;
      flex-wrap: wrap;
    }
    .og-qualify-head-text {
      display: flex;
      flex-direction: column;
      gap: 4px;
      min-width: 0;
    }
    .og-qualify-head-text .og-wizard-hint {
      margin: 0;
    }
    .og-qualify-toggle {
      flex: none;
      padding: 0;
      border-bottom: none;
    }
    .og-wizard-hint {
      font-family: var(--nx-font-ui);
      font-size: 12px;
      color: var(--nx-text-dim);
      margin: 8px 0 0;
    }
    .og-wizard-error {
      font-family: var(--nx-font-ui);
      font-size: 12.5px;
      color: var(--nx-live);
      margin: 10px 0 0;
    }
    .og-brl-input {
      gap: 8px;
    }
    .og-brl-prefix {
      flex: none;
      font-family: var(--nx-font-mono);
      font-size: 13px;
      color: var(--nx-text-dim);
    }
    .og-brl-input input {
      flex: 1;
      min-width: 0;
      border: none;
      outline: none;
      background: transparent;
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 15px;
      color: var(--nx-text);
    }
    .og-brl-input input:disabled {
      opacity: 0.55;
      cursor: not-allowed;
    }
  `,
})
export class OgQualifyCardComponent {
  readonly category = input.required<TournamentCategoryDraft>();
  /** Taxa efetiva da categoria principal — padrão da taxa do qualify ao ligar. */
  readonly mainPriceCents = input(0);
  /** Ids de qualify que não podem sair do torneio (já têm inscritos/chave publicada). */
  readonly protectedIds = input<readonly string[]>([]);
  /** Período do torneio (mesma janela do início da categoria); `null` = sem limite. */
  readonly startWindow = input<{ min: Date; max: Date } | null>(null);
  readonly startError = input<string | null>(null);
  readonly qualifyChange = output<CategoryQualifyDraft | null>();

  protected readonly qualify = computed(() => this.category().qualify);
  /** Só muda quando o qualify troca de id — editar campos não notifica. */
  private readonly qualifyId = computed(() => this.qualify()?.categoryId ?? null);
  protected readonly toggleLocked = computed(() => {
    const q = this.qualify();
    return !!q && this.protectedIds().includes(q.categoryId);
  });
  protected readonly error = computed(() => qualifyDraftError(this.category()));
  protected readonly startsAtValue = computed(() => datetimeToInput(this.qualify()?.startsAt ?? null));

  /** Texto digitado na taxa; `null` = mostra o valor gravado. */
  private readonly typedPrice = signal<string | null>(null);
  protected readonly priceText = computed(() => this.typedPrice() ?? formatCentsInputValue(this.qualify()?.priceCents ?? 0));

  protected readonly toDate = inputToDatetime;
  protected windowValue(d: Date | undefined): string {
    return d ? datetimeToInput(d) : '';
  }

  constructor() {
    // Outra categoria (ou outro qualify) no construtor: o texto digitado da taxa não vale mais.
    effect(() => {
      this.qualifyId();
      this.typedPrice.set(null);
    });
  }

  protected onToggle(on: boolean): void {
    if (!on) {
      this.typedPrice.set(null);
      this.qualifyChange.emit(null);
      return;
    }
    this.qualifyChange.emit({
      categoryId: `${Date.now()}`,
      spots: DEFAULT_QUALIFY_SPOTS,
      capacity: DEFAULT_QUALIFY_CAPACITY,
      priceCents: this.mainPriceCents(),
      startsAt: null,
      promotedCount: 0,
      locked: false,
    });
  }

  protected bumpSpots(q: CategoryQualifyDraft, delta: number): void {
    this.patch({ spots: clamp(q.spots + delta, SPOTS_RANGE) });
  }

  protected bumpCapacity(q: CategoryQualifyDraft, delta: number): void {
    this.patch({ capacity: clamp(q.capacity + delta, CAPACITY_RANGE) });
  }

  protected onPriceInput(value: string): void {
    this.typedPrice.set(value);
    this.patch({ priceCents: parseBRLInputToCents(value) });
  }

  protected patch(partial: Partial<CategoryQualifyDraft>): void {
    const q = this.qualify();
    if (q) this.qualifyChange.emit({ ...q, ...partial });
  }
}

function clamp(value: number, [min, max]: readonly [number, number]): number {
  return Math.min(Math.max(value, min), max);
}
