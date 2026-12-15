import { ChangeDetectionStrategy, Component, input, output } from '@angular/core';
import { OgIconComponent } from '../../ui/icon.component';
import type { ReviewSummary } from './revisao-resumo';

/** Coluna fixa do passo "Revisão": capa com a visibilidade, os números do torneio e os dois
 *  jeitos de gravar (publicar/salvar e rascunho). Só apresenta — o wizard calcula e grava. */
@Component({
  selector: 'og-revisao-resumo',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgIconComponent],
  template: `
    <section class="og-card og-review-aside" aria-labelledby="og-review-aside-title">
      <div class="og-review-aside-cover" [style.background-image]="summary().coverUrl ? 'url(&quot;' + summary().coverUrl + '&quot;)' : null">
        <div class="og-review-aside-scrim" aria-hidden="true"></div>
        <span class="og-review-aside-badge">{{ summary().visibility }}</span>
      </div>

      <div class="og-review-aside-body">
        <header class="og-step-aside-head">
          <div class="og-step-aside-kicker" [class.warn]="!summary().ready">{{ summary().kicker }}</div>
          <h2 id="og-review-aside-title" class="og-step-aside-title">{{ summary().title }}</h2>
          <p class="og-review-aside-place">{{ summary().place }}</p>
        </header>

        <dl class="og-step-summary-rows">
          <div class="og-step-summary-row">
            <dt>Categorias</dt>
            <dd>{{ summary().categories }}</dd>
          </div>
          <div class="og-step-summary-row">
            <dt>Premiação total</dt>
            <dd [class.win]="summary().cashPrizes" [class.dim]="!summary().cashPrizes">{{ summary().prize }}</dd>
          </div>
          <div class="og-step-summary-row">
            <dt>Equipes visíveis</dt>
            <dd>{{ summary().teams }}</dd>
          </div>
        </dl>

        <div class="og-review-aside-actions">
          <button type="button" class="og-mini-btn og-mini-btn-primary og-step-aside-cta" [disabled]="ctaDisabled()" (click)="cta.emit()">
            <og-icon name="check" [size]="16" />{{ ctaLabel() }}
          </button>
          <button type="button" class="og-review-aside-draft" [disabled]="ctaDisabled()" (click)="saveDraft.emit()">Salvar rascunho</button>
        </div>
      </div>
    </section>
  `,
  styles: `
    :host {
      display: block;
    }
    .og-review-aside {
      padding: 0;
      overflow: hidden;
    }
    .og-review-aside-cover {
      position: relative;
      height: 144px;
      background-color: var(--nx-surface-1);
      background-image: linear-gradient(135deg, rgba(255, 106, 26, 0.35), rgba(255, 106, 26, 0.05));
      background-size: cover;
      background-position: center;
    }
    .og-review-aside-scrim {
      position: absolute;
      inset: 0;
      background: linear-gradient(to top, rgba(10, 10, 12, 0.9), transparent 70%);
    }
    .og-review-aside-badge {
      position: absolute;
      top: 12px;
      left: 12px;
      padding: 4px 12px;
      border-radius: var(--nx-r-pill);
      background: var(--nx-orange-500);
      color: var(--nx-text-on-orange);
      font-family: var(--nx-font-ui);
      font-size: 11px;
      font-weight: 600;
      letter-spacing: 0.02em;
    }
    .og-review-aside-body {
      padding: 24px;
      display: flex;
      flex-direction: column;
      gap: 16px;
    }
    .og-step-aside-kicker.warn {
      color: var(--nx-pending);
    }
    .og-review-aside-place {
      margin: 0;
      font-family: var(--nx-font-ui);
      font-size: 13px;
      line-height: 1.4;
      color: var(--nx-text-mute);
      overflow-wrap: anywhere;
    }
    .og-review-aside-actions {
      display: flex;
      flex-direction: column;
      gap: 8px;
      padding-top: 8px;
      border-top: 1px solid var(--nx-line);
    }
    .og-review-aside-draft {
      width: 100%;
      height: 44px;
      border-radius: var(--nx-r-3);
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line);
      color: var(--nx-text);
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 14px;
      cursor: pointer;
      transition: background var(--nx-d-fast) var(--nx-ease-out);
    }
    .og-review-aside-draft:hover:not(:disabled) {
      background: var(--nx-surface-2);
    }
    .og-review-aside-draft:disabled {
      opacity: 0.55;
      cursor: not-allowed;
    }
    .og-review-aside-draft:focus-visible {
      outline: 2px solid var(--nx-orange-500);
      outline-offset: 2px;
    }
    @container (max-width: 640px) {
      .og-review-aside-body {
        padding: 16px;
      }
    }
  `,
})
export class OgRevisaoResumoComponent {
  readonly summary = input.required<ReviewSummary>();
  readonly ctaLabel = input.required<string>();
  readonly ctaDisabled = input(false);
  readonly cta = output<void>();
  readonly saveDraft = output<void>();
}
