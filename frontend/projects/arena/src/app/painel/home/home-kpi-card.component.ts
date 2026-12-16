import { ChangeDetectionStrategy, Component, input } from '@angular/core';
import { IconComponent, type PanelIconName } from '../ui/icon.component';

export type HomeKpiTone = 'green' | 'red' | 'orange' | 'muted';

/** Indicador do topo do Início: rótulo + ícone colorido, valor grande e uma linha de contexto
 *  (destaque colorido + complemento apagado). Início e Reservas usam este desenho; as outras
 *  telas seguem com o `ar-kpi-card` compacto. */
@Component({
  selector: 'ar-home-kpi-card',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [IconComponent],
  template: `
    <article class="kpi">
      <header class="head">
        <span class="label">{{ label() }}</span>
        <ar-icon [name]="icon()" [size]="18" [filled]="iconFilled()" [class]="'tone-' + iconTone()" />
      </header>
      <div class="body">
        <p class="value" [class]="valueTone() === 'muted' ? '' : 'tone-' + valueTone()">
          {{ value() }}
          @if (valueSuffix()) {
            <span class="value-suffix">{{ valueSuffix() }}</span>
          }
        </p>
        <p class="note">
          @if (note()) {
            <span [class]="'tone-' + noteTone()">{{ note() }}</span>
          }
          @if (noteSuffix()) {
            <span class="suffix">{{ noteSuffix() }}</span>
          }
        </p>
      </div>
    </article>
  `,
  styles: `
    @use 'breakpoints' as ar;

    :host {
      display: block;
      min-width: 0;
    }

    .kpi {
      height: 100%;
      box-sizing: border-box;
      display: flex;
      flex-direction: column;
      justify-content: space-between;
      gap: 12px;
      padding: 16px;
      background: var(--nx-surface-0);
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-4);
    }

    .head {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 8px;
    }

    .label {
      font-family: var(--nx-font-mono);
      font-size: 11px;
      font-weight: 600;
      letter-spacing: 0.1em;
      text-transform: uppercase;
      color: var(--nx-text-dim);
      min-width: 0;
    }

    ar-icon {
      display: inline-flex;
      flex: none;
    }

    .body {
      display: flex;
      flex-direction: column;
      gap: 4px;
    }

    .value {
      margin: 0;
      font-family: var(--nx-font-display);
      font-weight: 700;
      font-size: 36px;
      line-height: 42px;
      letter-spacing: -0.02em;
      font-variant-numeric: tabular-nums;
      color: var(--nx-text);
      overflow-wrap: anywhere;
    }

    .value-suffix {
      margin-left: 2px;
      font-family: var(--nx-font-ui);
      font-weight: 400;
      font-size: 13px;
      letter-spacing: 0;
      color: var(--nx-text-dim);
    }

    .note {
      margin: 0;
      min-height: 18px;
      font-size: 13px;
      line-height: 18px;
      font-variant-numeric: tabular-nums;
    }

    .suffix {
      color: var(--nx-text-dim);
    }

    .note span + .suffix {
      margin-left: 4px;
    }

    .tone-green {
      color: var(--nx-win);
    }

    .tone-red {
      color: var(--nx-live);
    }

    .tone-orange {
      color: var(--nx-orange-500);
    }

    .tone-muted {
      color: var(--nx-text-dim);
    }

    @include ar.below(sm) {
      .kpi {
        padding: 12px;
        gap: 8px;
      }

      .label {
        font-size: 10.5px;
        letter-spacing: 0.06em;
      }

      .value {
        font-size: 26px;
        line-height: 32px;
      }

      .note {
        font-size: 12px;
      }
    }
  `,
})
export class HomeKpiCardComponent {
  readonly label = input.required<string>();
  readonly value = input.required<string>();
  readonly icon = input.required<PanelIconName>();
  readonly iconTone = input<HomeKpiTone>('muted');
  readonly iconFilled = input(false);
  /** Cor do valor grande — `muted` mantém o texto padrão (ex.: faturamento em verde). */
  readonly valueTone = input<HomeKpiTone>('muted');
  /** Complemento apagado ao lado do valor (ex.: "/ 5" na nota média). */
  readonly valueSuffix = input('');
  readonly note = input('');
  readonly noteTone = input<HomeKpiTone>('muted');
  readonly noteSuffix = input('');
}
