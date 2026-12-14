import { ChangeDetectionStrategy, Component, input, output } from '@angular/core';
import { OgIconComponent } from '../../ui/icon.component';
import type { IdentityPreview } from './identidade-previa';

/** Coluna fixa do passo "Identidade": o card de busca simulado + o atalho pro próximo passo.
 *  Só apresenta — o wizard monta a prévia e grava. */
@Component({
  selector: 'og-identidade-previa',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgIconComponent],
  template: `
    <section class="og-card og-step-aside-card" aria-labelledby="og-id-preview-title">
      <header class="og-step-aside-head">
        <div class="og-step-aside-kicker">Prévia na busca</div>
        <h2 id="og-id-preview-title" class="og-step-aside-title">Como os atletas veem</h2>
      </header>

      <article class="og-id-preview" aria-label="Prévia do card do torneio na busca">
        <div class="og-id-preview-cover" [style.background-image]="preview().coverUrl ? 'url(&quot;' + preview().coverUrl + '&quot;)' : null">
          <div class="og-id-preview-scrim" aria-hidden="true"></div>
          <span class="og-id-preview-sport">{{ preview().sport }}</span>
        </div>
        <div class="og-id-preview-body">
          <h3 class="og-id-preview-title" [class.placeholder]="!preview().hasTitle">{{ preview().title }}</h3>
          <p class="og-id-preview-desc" [class.placeholder]="!preview().hasDescription">{{ preview().description }}</p>
          <div class="og-id-preview-foot">
            <span class="og-id-preview-place">{{ preview().place }}</span>
            <span class="og-id-preview-status">Inscrições em breve</span>
          </div>
        </div>
      </article>

      <button type="button" class="og-mini-btn og-mini-btn-primary og-step-aside-cta" [disabled]="ctaDisabled()" (click)="cta.emit()">
        {{ ctaLabel() }}<og-icon name="chevron" [size]="15" />
      </button>
    </section>
  `,
  styles: `
    :host {
      display: block;
    }
    .og-id-preview {
      overflow: hidden;
      border-radius: var(--nx-r-4);
      background: var(--nx-bg);
      border: 1px solid var(--nx-line);
      display: flex;
      flex-direction: column;
    }
    .og-id-preview-cover {
      position: relative;
      height: 160px;
      background-color: var(--nx-surface-1);
      background-image: linear-gradient(135deg, rgba(255, 106, 26, 0.35), rgba(255, 106, 26, 0.05));
      background-size: cover;
      background-position: center;
    }
    .og-id-preview-scrim {
      position: absolute;
      inset: 0;
      background: linear-gradient(to top, rgba(10, 10, 12, 0.85), transparent 60%);
    }
    .og-id-preview-sport {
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
    .og-id-preview-body {
      padding: 16px;
      display: flex;
      flex-direction: column;
      gap: 8px;
    }
    .og-id-preview-title {
      margin: 0;
      font-family: var(--nx-font-display);
      font-weight: 700;
      font-size: 16px;
      line-height: 1.35;
      color: var(--nx-text);
      overflow-wrap: anywhere;
    }
    .og-id-preview-desc {
      margin: 0;
      font-family: var(--nx-font-ui);
      font-size: 13px;
      line-height: 1.4;
      color: var(--nx-text-mute);
      text-wrap: pretty;
      display: -webkit-box;
      -webkit-line-clamp: 3;
      -webkit-box-orient: vertical;
      overflow: hidden;
    }
    .og-id-preview-title.placeholder,
    .og-id-preview-desc.placeholder {
      color: var(--nx-text-dim);
    }
    .og-id-preview-foot {
      display: flex;
      align-items: flex-start;
      justify-content: space-between;
      gap: 12px;
      padding-top: 8px;
      border-top: 1px solid var(--nx-line);
    }
    .og-id-preview-place {
      min-width: 0;
      font-family: var(--nx-font-ui);
      font-size: 12.5px;
      line-height: 1.35;
      color: var(--nx-text-mute);
      overflow-wrap: anywhere;
    }
    .og-id-preview-status {
      flex: none;
      line-height: 1.5;
      font-family: var(--nx-font-ui);
      font-size: 11px;
      font-weight: 600;
      color: var(--nx-orange-500);
    }
  `,
})
export class OgIdentidadePreviaComponent {
  readonly preview = input.required<IdentityPreview>();
  readonly ctaLabel = input.required<string>();
  readonly ctaDisabled = input(false);
  readonly cta = output<void>();
}
