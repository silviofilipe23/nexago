import { ChangeDetectionStrategy, Component, input, output } from '@angular/core';
import { OgIconComponent } from '../../ui/icon.component';
import type { LocationSummary } from './local-resumo';

/** Coluna fixa do passo "Local e datas": arena, estrutura, período e capacidade por rodada.
 *  Só apresenta — o wizard calcula e grava. */
@Component({
  selector: 'og-local-resumo',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgIconComponent],
  template: `
    <section class="og-card og-step-aside-card" aria-labelledby="og-loc-summary-title">
      <header class="og-step-aside-head">
        <div class="og-step-aside-kicker">Resumo de local e agenda</div>
        <h2 id="og-loc-summary-title" class="og-step-aside-title">{{ summary().arena }}</h2>
        <p class="og-loc-summary-place">{{ summary().place }}</p>
      </header>

      <dl class="og-loc-summary-rows">
        <div class="og-loc-summary-row">
          <dt>Estrutura</dt>
          <dd>{{ summary().courts }}</dd>
        </div>
        <div class="og-loc-summary-row">
          <dt>Período</dt>
          <dd class="mono">{{ summary().period }}</dd>
        </div>
        <div class="og-loc-summary-row">
          <dt>Abertura dos jogos</dt>
          <dd class="mono" [class.accent]="summary().hasFirstMatch">{{ summary().firstMatch }}</dd>
        </div>
      </dl>

      <div class="og-loc-summary-note">
        <og-icon name="court" [size]="16" />
        <p>{{ summary().capacity }}</p>
      </div>

      <button type="button" class="og-mini-btn og-mini-btn-primary og-step-aside-cta" [disabled]="ctaDisabled()" (click)="cta.emit()">
        {{ ctaLabel() }}<og-icon name="chevron" [size]="15" />
      </button>
    </section>
  `,
  styles: `
    :host {
      display: block;
    }
    .og-loc-summary-place {
      margin: 0;
      font-family: var(--nx-font-ui);
      font-size: 13px;
      color: var(--nx-text-mute);
    }
    .og-loc-summary-rows {
      margin: 0;
      padding-top: 12px;
      border-top: 1px solid var(--nx-line);
      display: flex;
      flex-direction: column;
      gap: 8px;
    }
    .og-loc-summary-row {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 12px;
    }
    .og-loc-summary-row dt {
      font-family: var(--nx-font-ui);
      font-size: 13px;
      color: var(--nx-text-mute);
    }
    .og-loc-summary-row dd {
      margin: 0;
      font-family: var(--nx-font-ui);
      font-weight: 600;
      font-size: 13.5px;
      color: var(--nx-text);
      text-align: right;
      font-variant-numeric: tabular-nums;
    }
    .og-loc-summary-row dd.mono {
      font-family: var(--nx-font-mono);
      font-weight: 500;
      font-size: 13px;
    }
    .og-loc-summary-row dd.accent {
      color: var(--nx-orange-500);
    }
    .og-loc-summary-note {
      display: flex;
      align-items: flex-start;
      gap: 8px;
      padding: 12px;
      border-radius: var(--nx-r-3);
      background: var(--nx-bg);
      border: 1px solid var(--nx-line);
      color: var(--nx-orange-500);
    }
    .og-loc-summary-note og-icon {
      flex: none;
      margin-top: 1px;
    }
    .og-loc-summary-note p {
      margin: 0;
      font-family: var(--nx-font-ui);
      font-size: 13px;
      line-height: 1.4;
      color: var(--nx-text-mute);
      text-wrap: pretty;
    }
  `,
})
export class OgLocalResumoComponent {
  readonly summary = input.required<LocationSummary>();
  readonly ctaLabel = input.required<string>();
  readonly ctaDisabled = input(false);
  readonly cta = output<void>();
}
