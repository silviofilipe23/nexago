import type { KobScoring } from '@nexago/king-of-beach';
import { ChangeDetectionStrategy, Component, computed, input, output } from '@angular/core';
import { kobPlanSummary, kobSpots } from '../../data/kob-plan-summary';
import type { KobStageChain } from '../../data/kob-stage-plan';
import type { KobWordGender } from '../../data/kob-words';
import { kobConfigError, type KobDraftConfig } from '../../data/tournament-create.model';
import { OgIconComponent } from '../../ui/icon.component';
import { OgKobFasesEditorComponent } from '../../ui/kob-fases-editor.component';
import { OgKobPlanoComponent } from '../../ui/kob-plano.component';
import { OgKobStepperComponent } from '../../ui/kob-stepper.component';
import { KOB_CONFIG_RANGE, kobConfigErrorField } from './kob-categoria';
import { OgKobPlacaresComponent } from './kob-placares.component';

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
 *  limites, vagas e ajuste das fases ficam em `withKobConfig`. */
@Component({
  selector: 'og-kob-config-card',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgIconComponent, OgKobFasesEditorComponent, OgKobPlacaresComponent, OgKobPlanoComponent, OgKobStepperComponent],
  template: `
    <div class="kc-steppers">
      @for (s of steppers; track s.field) {
        <og-kob-stepper
          [label]="s.label"
          [value]="config()[s.field]"
          [min]="range[s.field].min"
          [max]="range[s.field].max"
          [less]="s.less"
          [more]="s.more"
          [hint]="s.hint"
          [error]="errorField() === s.field ? error() : null"
          (valueChange)="set(s.field, $event)"
        />
      }
    </div>

    @if (partialRotation()) {
      <div class="kc-notice" role="status">
        <og-icon name="info" [size]="17" />
        <span>{{ partialRotationText() }}</span>
      </div>
    }

    <og-kob-fases-editor [chain]="config()" [athletes]="spots()" [firstGroupCount]="config().groupCount" (chainChange)="setStages($event)" />
    @if (errorField() === 'qualifiers') {
      <p class="kc-error" role="alert">{{ error() }}</p>
    }

    @if (scoring(); as base) {
      <og-kob-placares [config]="config()" [base]="base" (configChange)="configChange.emit($event)" />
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
    .kc-error {
      margin: 0;
      font-family: var(--nx-font-ui);
      font-size: 12.5px;
      line-height: 1.5;
      color: var(--nx-live);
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
  /** O placar da categoria; `null` quando o esporte não joga set por pontos. */
  readonly scoring = input<Pick<KobScoring, 'setTarget' | 'decidingSetTarget'> | null>(null);
  readonly configChange = output<Partial<KobDraftConfig>>();

  protected readonly steppers = STEPPERS;
  protected readonly range = KOB_CONFIG_RANGE;
  protected readonly spots = computed(() => kobSpots(this.config()));
  protected readonly error = computed(() => kobConfigError(this.config()));
  protected readonly errorField = computed(() => kobConfigErrorField(this.config()));
  protected readonly partialRotation = computed(() => kobPlanSummary(this.config(), this.gender()).partialRotation);
  protected readonly partialRotationText = computed(() =>
    this.gender() === 'female'
      ? 'Com 6 ou 7 atletas no grupo, cada uma joga 4 vezes e não chega a fazer dupla com todas.'
      : 'Com 6 ou 7 atletas no grupo, cada um joga 4 vezes e não chega a fazer dupla com todos.',
  );

  protected set(field: StepperField, value: number): void {
    this.configChange.emit({ [field]: value });
  }

  /** Plano sem `stages` precisa apagar o anterior. */
  protected setStages(chain: KobStageChain): void {
    this.configChange.emit({ stages: undefined, ...chain });
  }
}
