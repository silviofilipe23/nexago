import { ChangeDetectionStrategy, Component, input, output } from '@angular/core';
import { OgIconComponent } from '../../ui/icon.component';
import type { RegistrationSummary } from './inscricoes-resumo';

/** Coluna fixa do passo "Inscrições": janela, recebimento, garantia da vaga e regras ligadas.
 *  Só apresenta — o wizard calcula e grava. */
@Component({
  selector: 'og-inscricoes-resumo',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgIconComponent],
  template: `
    <section class="og-card og-step-aside-card" aria-labelledby="og-reg-summary-title">
      <header class="og-step-aside-head">
        <div class="og-step-aside-kicker">Resumo de inscrições</div>
        <h2 id="og-reg-summary-title" class="og-step-aside-title">Política de vagas</h2>
      </header>

      <dl class="og-step-summary-rows">
        <div class="og-step-summary-row">
          <dt>Abertura</dt>
          <dd class="mono">{{ summary().opensAt }}</dd>
        </div>
        <div class="og-step-summary-row">
          <dt>Encerramento</dt>
          <dd class="mono">{{ summary().closesAt }}</dd>
        </div>
        <div class="og-step-summary-row">
          <dt>Recebimento</dt>
          <dd [class.win]="summary().paymentInApp">{{ summary().payment }}</dd>
        </div>
        <div class="og-step-summary-row">
          <dt>Garantia da vaga</dt>
          <dd [class.accent]="summary().holdEnabled" [class.dim]="!summary().holdEnabled">{{ summary().hold }}</dd>
        </div>
      </dl>

      @if (summary().rules.length > 0) {
        <ul class="og-reg-summary-badges" aria-label="Regras de vaga ativas">
          @for (r of summary().rules; track r) {
            <li>{{ r }}</li>
          }
        </ul>
      }

      <button type="button" class="og-mini-btn og-mini-btn-primary og-step-aside-cta" [disabled]="ctaDisabled()" (click)="cta.emit()">
        {{ ctaLabel() }}<og-icon name="chevron" [size]="15" />
      </button>
    </section>
  `,
  styles: `
    :host {
      display: block;
    }
    .og-reg-summary-badges {
      list-style: none;
      margin: 0;
      padding: 12px 0 0;
      border-top: 1px solid var(--nx-line);
      display: flex;
      flex-wrap: wrap;
      gap: 6px;
    }
    .og-reg-summary-badges li {
      padding: 3px 10px;
      border-radius: 999px;
      border: 1px solid var(--nx-line);
      background: var(--nx-surface-1);
      font-family: var(--nx-font-ui);
      font-weight: 600;
      font-size: 11.5px;
      color: var(--nx-text);
    }
  `,
})
export class OgInscricoesResumoComponent {
  readonly summary = input.required<RegistrationSummary>();
  readonly ctaLabel = input.required<string>();
  readonly ctaDisabled = input(false);
  readonly cta = output<void>();
}
