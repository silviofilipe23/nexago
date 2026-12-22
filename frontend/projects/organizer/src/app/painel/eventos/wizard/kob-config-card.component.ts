import { ChangeDetectionStrategy, Component, computed, input, output } from '@angular/core';
import { kobPlanSummary } from '../../data/kob-plan-summary';
import type { KobWordGender } from '../../data/kob-words';
import { kobConfigError, type KobDraftConfig } from '../../data/tournament-create.model';
import { OgIconComponent } from '../../ui/icon.component';
import { OgKobPlanoComponent } from '../../ui/kob-plano.component';
import {
  KOB_CONFIG_RANGE,
  kobConfigErrorField,
  kobQualifierChoices,
  kobQualifierHint,
  type KobQualifierChoice,
} from './kob-categoria';

type StepperField = keyof typeof KOB_CONFIG_RANGE;

interface KobStepper {
  field: StepperField;
  label: string;
  less: string;
  more: string;
  hint: string;
}

const RANGE = KOB_CONFIG_RANGE;
const STEPPERS: readonly KobStepper[] = [
  {
    field: 'groupCount',
    label: 'Grupos',
    less: 'Menos grupos',
    more: 'Mais grupos',
    hint: `De ${RANGE.groupCount.min} a ${RANGE.groupCount.max} grupos.`,
  },
  {
    field: 'groupSize',
    label: 'Atletas por grupo',
    less: 'Menos atletas por grupo',
    more: 'Mais atletas por grupo',
    hint: `De ${RANGE.groupSize.min} a ${RANGE.groupSize.max} atletas.`,
  },
  { field: 'pointsPerWin', label: 'Pontos por vitória', less: 'Menos pontos', more: 'Mais pontos', hint: 'Derrota não pontua.' },
];

/** Configuração do Rei/Rainha da Praia no construtor de categoria. Só emite a mudança pedida;
 *  limites, vagas e ajuste dos classificados ficam em `withKobConfig`. */
@Component({
  selector: 'og-kob-config-card',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgIconComponent, OgKobPlanoComponent],
  template: `
    <div class="kc-steppers">
      @for (s of steppers; track s.field) {
        <div class="kc-field" role="group" [attr.aria-label]="s.label">
          <div class="kc-label">{{ s.label }}</div>
          <div class="kc-stepper">
            <button type="button" [attr.aria-label]="s.less" [attr.aria-disabled]="atMin(s.field) || null" (click)="bump(s.field, -1)">−</button>
            <span class="kc-value" aria-live="polite">{{ config()[s.field] }}</span>
            <button type="button" [attr.aria-label]="s.more" [attr.aria-disabled]="atMax(s.field) || null" (click)="bump(s.field, 1)">+</button>
          </div>
          @if (errorField() === s.field) {
            <p class="kc-error" role="alert">{{ error() }}</p>
          } @else {
            <p class="kc-hint">{{ s.hint }}</p>
          }
        </div>
      }
    </div>

    <div>
      <div class="kc-label" id="kob-qualifiers-label">Classificam para a segunda fase</div>
      <div class="kc-chips" role="radiogroup" aria-labelledby="kob-qualifiers-label">
        @for (c of choices(); track c.value) {
          <button
            type="button"
            role="radio"
            class="kc-chip"
            [class.active]="config().qualifiers === c.value"
            [attr.aria-checked]="config().qualifiers === c.value"
            [disabled]="c.disabled"
            (click)="pick(c)"
          >
            {{ c.label }}
          </button>
        }
      </div>
      @if (errorField() === 'qualifiers') {
        <p class="kc-error" role="alert">{{ error() }}</p>
      } @else {
        <p class="kc-hint">{{ qualifierHint() }}</p>
      }
    </div>

    @if (partialRotation()) {
      <div class="kc-notice" role="status">
        <og-icon name="info" [size]="17" />
        <span>{{ partialRotationText() }}</span>
      </div>
    }

    <og-kob-plano class="kc-plan" [config]="config()" [gender]="gender()" />
  `,
  styles: `
    :host {
      display: flex;
      flex-direction: column;
      gap: 20px;
      min-width: 0;
    }
    .kc-steppers {
      display: grid;
      grid-template-columns: repeat(auto-fit, minmax(min(100%, 200px), 1fr));
      gap: 20px;
    }
    .kc-field {
      min-width: 0;
    }
    .kc-label {
      margin-bottom: 8px;
      font-family: var(--nx-font-ui);
      font-size: 13px;
      font-weight: 600;
      color: var(--nx-text);
    }
    .kc-stepper {
      display: flex;
      align-items: center;
      gap: 6px;
      padding: 4px;
      border: 1px solid var(--nx-line-strong);
      border-radius: var(--nx-r-3);
      background: var(--nx-bg);
    }
    .kc-stepper button {
      flex: none;
      width: 44px;
      height: 44px;
      border-radius: var(--nx-r-2);
      border: 1px solid var(--nx-line);
      background: var(--nx-surface-1);
      color: var(--nx-text);
      font-family: var(--nx-font-display);
      font-size: 20px;
      cursor: pointer;
    }
    .kc-stepper button[aria-disabled='true'] {
      opacity: 0.35;
      cursor: not-allowed;
    }
    .kc-value {
      flex: 1;
      text-align: center;
      font-family: var(--nx-font-mono);
      font-weight: 600;
      font-size: 18px;
      color: var(--nx-text);
      font-variant-numeric: tabular-nums;
    }
    .kc-hint,
    .kc-error {
      margin: 6px 0 0;
      font-family: var(--nx-font-ui);
      font-size: 12.5px;
      line-height: 1.5;
      color: var(--nx-text-mute);
    }
    .kc-error {
      color: var(--nx-live);
    }
    .kc-chips {
      display: flex;
      flex-wrap: wrap;
      gap: 8px;
    }
    .kc-chip {
      min-height: 40px;
      padding: 0 16px;
      border-radius: var(--nx-r-pill);
      border: 1px solid var(--nx-line-strong);
      background: var(--nx-surface-1);
      color: var(--nx-text);
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 13px;
      cursor: pointer;
    }
    .kc-chip.active {
      border-color: var(--nx-orange-500);
      background: var(--nx-orange-tint);
      color: var(--nx-orange-400);
    }
    .kc-chip:disabled {
      background: transparent;
      color: var(--nx-text-dim);
      cursor: not-allowed;
    }
    button:focus-visible {
      outline: 2px solid var(--nx-orange-500);
      outline-offset: 2px;
    }
    .kc-notice {
      display: flex;
      align-items: flex-start;
      gap: 10px;
      padding: 13px 15px;
      border-radius: var(--nx-r-3);
      background: color-mix(in srgb, var(--nx-pending) 8%, transparent);
      border: 1px solid color-mix(in srgb, var(--nx-pending) 30%, transparent);
      font-family: var(--nx-font-ui);
      font-size: 13px;
      line-height: 1.5;
      color: var(--nx-text);
    }
    .kc-notice og-icon {
      flex: none;
      margin-top: 1px;
      color: var(--nx-pending);
    }
    .kc-plan {
      padding-top: 20px;
      border-top: 1px solid var(--nx-line);
    }
  `,
})
export class OgKobConfigCardComponent {
  readonly config = input.required<KobDraftConfig>();
  readonly gender = input<KobWordGender>(null);
  readonly configChange = output<Partial<KobDraftConfig>>();

  protected readonly steppers = STEPPERS;
  protected readonly choices = computed(() => kobQualifierChoices(this.config()));
  protected readonly qualifierHint = computed(() => kobQualifierHint(this.config()));
  protected readonly error = computed(() => kobConfigError(this.config()));
  protected readonly errorField = computed(() => kobConfigErrorField(this.config()));
  protected readonly partialRotation = computed(() => kobPlanSummary(this.config(), this.gender()).partialRotation);
  protected readonly partialRotationText = computed(() =>
    this.gender() === 'female'
      ? 'Com 6 ou 7 atletas no grupo, cada uma joga 4 vezes e não chega a fazer dupla com todas.'
      : 'Com 6 ou 7 atletas no grupo, cada um joga 4 vezes e não chega a fazer dupla com todos.',
  );

  protected atMin(field: StepperField): boolean {
    return this.config()[field] <= RANGE[field].min;
  }

  protected atMax(field: StepperField): boolean {
    return this.config()[field] >= RANGE[field].max;
  }

  protected bump(field: StepperField, delta: 1 | -1): void {
    if (delta < 0 ? this.atMin(field) : this.atMax(field)) return;
    this.configChange.emit({ [field]: this.config()[field] + delta });
  }

  protected pick(choice: KobQualifierChoice): void {
    if (!choice.disabled) this.configChange.emit({ qualifiers: choice.value });
  }
}
