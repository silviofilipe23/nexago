import { ChangeDetectionStrategy, Component, computed, input, output } from '@angular/core';
import {
  ibsCbsErrors,
  isIbsCbsEmpty,
  type FiscalServiceIbsCbsView,
  type IbsCbsField,
} from './fiscal.model';

interface TaxCodeFieldSpec {
  field: IbsCbsField;
  /** Curto, para os quatro campos alinharem numa linha; o nome por extenso vai no `title`. */
  label: string;
  title: string;
  placeholder: string;
  maxLength: number;
  optional: boolean;
}

const FIELDS: TaxCodeFieldSpec[] = [
  {
    field: 'situacaoTributaria',
    label: 'CST IBS/CBS',
    title: 'Código de situação tributária do IBS e da CBS (3 dígitos)',
    placeholder: '000',
    maxLength: 3,
    optional: false,
  },
  {
    field: 'classificacaoTributaria',
    label: 'cClassTrib',
    title: 'Código de classificação tributária (6 dígitos, começa pelo CST)',
    placeholder: '000001',
    maxLength: 6,
    optional: false,
  },
  {
    field: 'codigoNbs',
    label: 'NBS',
    title: 'Nomenclatura Brasileira de Serviços, ex.: 1.2205.12.00',
    placeholder: '0.0000.00.00',
    maxLength: 12,
    optional: true,
  },
  {
    field: 'codigoIndicadorOperacao',
    label: 'cIndOp',
    title: 'Indicador da operação (6 dígitos)',
    placeholder: '000000',
    maxLength: 6,
    optional: true,
  },
];

type TaxCodesState = 'empty' | 'filled' | 'invalid';

const STATE_LABEL: Record<TaxCodesState, string> = {
  empty: 'Sem códigos',
  filled: 'Códigos informados',
  invalid: 'Códigos com erro',
};

export interface TaxCodeEdit {
  field: IbsCbsField;
  value: string;
}

/**
 * Códigos da reforma tributária (IBS/CBS) de um serviço do catálogo fiscal. Componente de
 * apresentação: recebe os códigos atuais e emite só o campo digitado. Quem junta o campo aos
 * códigos é o assistente, sobre o estado mais recente: montar o objeto aqui, a partir do `value()`
 * recebido, perderia uma digitação feita antes da próxima detecção de mudanças. Fechado por padrão (a maioria das arenas ainda não tem os
 * códigos); o resumo mostra se há códigos e se algum está errado, porque erro aqui trava o
 * "Avançar". Sem `[open]` ligado ao conteúdo: apagar o último campo fecharia o bloco no meio da
 * digitação.
 */
@Component({
  selector: 'ar-fiscal-service-tax-codes',
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <details class="tax-codes">
      <summary>
        <span class="summary-title">Reforma tributária (IBS/CBS)</span>
        <span class="summary-state" [class.filled]="state() === 'filled'" [class.invalid]="state() === 'invalid'">
          {{ stateLabel[state()] }}
        </span>
      </summary>
      <p class="tax-hint">
        Códigos definidos pelo contador da arena, exigidos na nota a partir de 2027. Deixe em branco enquanto não
        tiver: a nota continua saindo como hoje.
      </p>
      <div class="tax-grid">
        @for (f of fields; track f.field) {
          <label class="tax-field" [title]="f.title">
            <span class="field-label">{{ f.label }}{{ f.optional ? ' (opcional)' : '' }}</span>
            <input
              type="text"
              class="input-box mono"
              inputmode="numeric"
              [attr.data-field]="f.field"
              [attr.aria-invalid]="!!errors()[f.field]"
              [placeholder]="f.placeholder"
              [maxLength]="f.maxLength"
              [value]="value()?.[f.field] ?? ''"
              (input)="onInput(f.field, $any($event.target).value)"
            />
            @if (errors()[f.field]; as message) {
              <span class="field-error">{{ message }}</span>
            }
          </label>
        }
      </div>
    </details>
  `,
  styles: `
    @use 'breakpoints' as ar;

    /* Ocupa a linha inteira da grade do serviço, abaixo dos campos dele. */
    :host {
      display: block;
      grid-column: 1 / -1;
    }

    .tax-codes {
      border: 1px dashed var(--nx-line);
      border-radius: var(--nx-r-2);
      padding: 10px 14px;
    }

    summary {
      display: flex;
      align-items: center;
      gap: 10px;
      cursor: pointer;
      font-size: 12.5px;
      color: var(--nx-text-mute);
    }

    .summary-title {
      font-family: var(--nx-font-display);
      font-weight: 600;
    }

    .summary-state {
      font-family: var(--nx-font-mono);
      font-size: 10px;
      letter-spacing: 0.08em;
      text-transform: uppercase;
      color: var(--nx-text-dim);
    }

    .summary-state.filled {
      color: var(--nx-win);
    }

    .summary-state.invalid {
      color: var(--nx-live);
    }

    .tax-hint {
      font-size: 12px;
      line-height: 1.5;
      color: var(--nx-text-dim);
      margin: 10px 0 12px;
    }

    .tax-grid {
      display: grid;
      grid-template-columns: repeat(4, minmax(0, 1fr));
      gap: 10px;

      @include ar.below(md) {
        grid-template-columns: 1fr 1fr;
      }

      @include ar.below(sm) {
        grid-template-columns: 1fr;
      }
    }

    .tax-field {
      display: flex;
      flex-direction: column;
      min-width: 0;
    }

    .field-label {
      font-family: var(--nx-font-mono);
      font-size: 9px;
      letter-spacing: 0.14em;
      text-transform: uppercase;
      color: var(--nx-text-dim);
      margin-bottom: 6px;
    }

    .input-box {
      width: 100%;
      height: 40px;
      border-radius: var(--nx-r-2);
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line);
      color: var(--nx-text);
      font-family: var(--nx-font-mono);
      font-size: 13px;
      padding: 0 12px;
      box-sizing: border-box;
    }

    .input-box:focus {
      outline: none;
      border-color: var(--nx-orange-500);
    }

    .input-box[aria-invalid='true'] {
      border-color: var(--nx-live);
    }

    .field-error {
      margin-top: 6px;
      font-size: 11.5px;
      color: var(--nx-live);
    }
  `,
})
export class FiscalServiceTaxCodesComponent {
  readonly value = input<FiscalServiceIbsCbsView | null | undefined>(null);
  readonly edit = output<TaxCodeEdit>();

  protected readonly fields = FIELDS;
  protected readonly stateLabel = STATE_LABEL;
  protected readonly errors = computed(() => ibsCbsErrors(this.value()));
  protected readonly state = computed<TaxCodesState>(() => {
    if (isIbsCbsEmpty(this.value())) return 'empty';
    return Object.keys(this.errors()).length ? 'invalid' : 'filled';
  });

  protected onInput(field: IbsCbsField, value: string): void {
    this.edit.emit({ field, value });
  }
}
