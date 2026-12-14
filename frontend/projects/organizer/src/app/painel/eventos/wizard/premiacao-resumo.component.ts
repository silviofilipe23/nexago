import { ChangeDetectionStrategy, Component, input, output } from '@angular/core';
import { OgIconComponent } from '../../ui/icon.component';
import type { PrizeSummary } from './premiacao-resumo';

/** Coluna fixa do passo "Premiação, regulamento & ranking": total em destaque, uniforme,
 *  tempo técnico (só vôlei de praia) e ranking. Só apresenta — o wizard calcula e grava. */
@Component({
  selector: 'og-premiacao-resumo',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgIconComponent],
  template: `
    <section class="og-card og-step-aside-card" aria-labelledby="og-prize-summary-title">
      <header class="og-step-aside-head">
        <div class="og-step-aside-kicker">Resumo de premiação</div>
        <h2 id="og-prize-summary-title" class="og-prize-summary-total" [class.cash]="summary().cashPrizes">{{ summary().headline }}</h2>
        <p class="og-prize-summary-caption">{{ summary().caption }}</p>
      </header>

      <dl class="og-step-summary-rows">
        <div class="og-step-summary-row">
          <dt>Uniforme</dt>
          <dd [class.dim]="!summary().uniformRequired">{{ summary().uniform }}</dd>
        </div>
        @if (summary().technicalTimeout; as timeout) {
          <div class="og-step-summary-row">
            <dt>Tempo técnico 21º pt</dt>
            <dd [class.dim]="!summary().technicalTimeoutOn">{{ timeout }}</dd>
          </div>
        }
        <div class="og-step-summary-row">
          <dt>Ranking oficial</dt>
          <dd [class.win]="summary().rankingOn" [class.dim]="!summary().rankingOn">{{ summary().ranking }}</dd>
        </div>
      </dl>

      <button type="button" class="og-mini-btn og-mini-btn-primary og-step-aside-cta" [disabled]="ctaDisabled()" (click)="cta.emit()">
        {{ ctaLabel() }}<og-icon name="chevron" [size]="15" />
      </button>
    </section>
  `,
  styles: `
    :host {
      display: block;
    }
    .og-prize-summary-total {
      margin: 0;
      font-family: var(--nx-font-display);
      font-weight: 700;
      font-size: 30px;
      line-height: 1.15;
      letter-spacing: -0.02em;
      color: var(--nx-text);
      font-variant-numeric: tabular-nums;
      overflow-wrap: anywhere;
    }
    .og-prize-summary-total.cash {
      color: var(--nx-win);
    }
    .og-prize-summary-caption {
      margin: 0;
      font-family: var(--nx-font-ui);
      font-size: 13px;
      color: var(--nx-text-mute);
    }
  `,
})
export class OgPremiacaoResumoComponent {
  readonly summary = input.required<PrizeSummary>();
  readonly ctaLabel = input.required<string>();
  readonly ctaDisabled = input(false);
  readonly cta = output<void>();
}
