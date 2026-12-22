import { ChangeDetectionStrategy, Component, input, output } from '@angular/core';
import { OgIconComponent, type OgIconName } from '../../ui/icon.component';
import type { CategoryStructureSummary } from './categoria-resumo';

/** Uma linha da lista de especificações do resumo. `tone` muda só a cor do valor. */
export interface CategorySummarySpec {
  label: string;
  value: string;
  tone?: 'mono' | 'win' | 'dim' | 'error';
}

/** Coluna fixa do construtor de categoria: nome, tags, estrutura prevista, números-chave e as
 *  ações de salvar. Só apresenta — o wizard calcula tudo e decide o que salvar. */
@Component({
  selector: 'og-categoria-resumo',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgIconComponent],
  host: { class: 'og-card og-cat-resumo' },
  template: `
    <header class="og-cat-resumo-head">
      @if (icon(); as name) {
        <span class="og-cat-resumo-icon"><og-icon [name]="name" [size]="22" /></span>
      }
      <div class="og-cat-resumo-kicker">Resumo da categoria</div>
      <h2 class="og-cat-resumo-name">{{ name() }}</h2>
      @if (tags().length > 0) {
        <div class="og-tag-row">
          @for (t of tags(); track t) {
            <span class="og-tag">{{ t }}</span>
          }
        </div>
      }
    </header>

    @if (structure(); as s) {
      <section class="og-cat-resumo-structure" aria-label="Estrutura prevista">
        <div class="og-cat-resumo-structure-head">
          <span class="og-cat-resumo-label">Estrutura prevista</span>
          <span class="og-cat-resumo-format">{{ formatLabel() }}</span>
        </div>
        <p class="og-cat-resumo-structure-title">{{ s.title }}</p>
        <p class="og-cat-resumo-structure-detail">{{ s.detail }}</p>
      </section>
    }

    <dl class="og-cat-resumo-specs">
      @for (spec of specs(); track spec.label) {
        <div class="og-cat-resumo-spec">
          <dt>{{ spec.label }}</dt>
          <dd [class]="'tone-' + (spec.tone ?? 'text')">{{ spec.value }}</dd>
        </div>
      }
    </dl>

    <div class="og-cat-resumo-actions">
      <button type="button" class="og-mini-btn og-mini-btn-primary" [disabled]="saveDisabled()" (click)="save.emit()">
        <og-icon name="check" [size]="15" />Salvar categoria
      </button>
      <button type="button" class="og-mini-btn" [disabled]="saveDisabled()" (click)="saveAndNew.emit()">
        <og-icon name="plus" [size]="15" />Salvar e criar outra
      </button>
      @if (note()) {
        <p class="og-cat-resumo-note">{{ note() }}</p>
      }
    </div>
  `,
  styles: `
    :host {
      gap: 18px;
    }
    .og-cat-resumo-head {
      display: flex;
      flex-direction: column;
      gap: 8px;
    }
    .og-cat-resumo-icon {
      display: grid;
      place-items: center;
      width: 44px;
      height: 44px;
      border-radius: var(--nx-r-3);
      background: var(--nx-surface-2);
      color: var(--nx-text);
    }
    .og-cat-resumo-note {
      margin: 6px 0 0;
      font-family: var(--nx-font-ui);
      font-size: 12.5px;
      line-height: 1.5;
      color: var(--nx-text-mute);
    }
    .og-cat-resumo-kicker,
    .og-cat-resumo-label {
      font-family: var(--nx-font-mono);
      font-size: 10px;
      font-weight: 600;
      letter-spacing: 0.16em;
      text-transform: uppercase;
    }
    .og-cat-resumo-kicker {
      color: var(--nx-orange-500);
    }
    .og-cat-resumo-label {
      color: var(--nx-text-mute);
    }
    .og-cat-resumo-name {
      margin: 0;
      font-family: var(--nx-font-display);
      font-weight: 700;
      font-size: 20px;
      line-height: 1.25;
      letter-spacing: -0.01em;
      color: var(--nx-text);
      overflow-wrap: anywhere;
    }
    .og-cat-resumo-structure {
      display: flex;
      flex-direction: column;
      gap: 6px;
      padding: 14px;
      border-radius: var(--nx-r-3);
      background: var(--nx-bg);
      border: 1px solid var(--nx-line);
    }
    .og-cat-resumo-structure-head {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 8px;
    }
    .og-cat-resumo-format {
      font-family: var(--nx-font-display);
      font-size: 11.5px;
      font-weight: 600;
      color: var(--nx-orange-500);
      text-align: right;
    }
    .og-cat-resumo-structure-title {
      margin: 0;
      font-family: var(--nx-font-display);
      font-weight: 700;
      font-size: 15px;
      color: var(--nx-text);
      font-variant-numeric: tabular-nums;
    }
    .og-cat-resumo-structure-detail {
      margin: 0;
      font-family: var(--nx-font-ui);
      font-size: 12.5px;
      line-height: 1.45;
      color: var(--nx-text-mute);
      font-variant-numeric: tabular-nums;
    }
    .og-cat-resumo-specs {
      margin: 0;
      padding-top: 14px;
      border-top: 1px solid var(--nx-line);
      display: flex;
      flex-direction: column;
      gap: 10px;
    }
    .og-cat-resumo-spec {
      display: flex;
      align-items: baseline;
      justify-content: space-between;
      gap: 12px;
    }
    .og-cat-resumo-spec dt {
      flex: none;
      font-family: var(--nx-font-ui);
      font-size: 12.5px;
      color: var(--nx-text-mute);
    }
    .og-cat-resumo-spec dd {
      margin: 0;
      min-width: 0;
      text-align: right;
      font-family: var(--nx-font-ui);
      font-size: 13px;
      color: var(--nx-text);
      font-variant-numeric: tabular-nums;
    }
    .og-cat-resumo-spec dd.tone-mono {
      font-family: var(--nx-font-mono);
      font-weight: 500;
    }
    .og-cat-resumo-spec dd.tone-win {
      font-family: var(--nx-font-display);
      font-weight: 700;
      font-size: 15px;
      color: var(--nx-win);
    }
    .og-cat-resumo-spec dd.tone-dim {
      color: var(--nx-text-mute);
    }
    .og-cat-resumo-spec dd.tone-error {
      color: var(--nx-live);
    }
    .og-cat-resumo-actions {
      display: flex;
      flex-direction: column;
      gap: 8px;
      padding-top: 14px;
      border-top: 1px solid var(--nx-line);
    }
    .og-cat-resumo-actions .og-mini-btn {
      width: 100%;
      height: 42px;
      justify-content: center;
      font-size: 13.5px;
    }
    .og-cat-resumo-actions .og-mini-btn:disabled {
      opacity: 0.5;
      cursor: not-allowed;
    }
  `,
})
export class OgCategoriaResumoComponent {
  readonly name = input.required<string>();
  readonly tags = input<readonly string[]>([]);
  readonly formatLabel = input<string>('');
  readonly structure = input<CategoryStructureSummary | null>(null);
  readonly specs = input<readonly CategorySummarySpec[]>([]);
  readonly saveDisabled = input(false);
  readonly icon = input<OgIconName | null>(null);
  /** Aviso abaixo das ações de salvar. */
  readonly note = input('');

  readonly save = output<void>();
  readonly saveAndNew = output<void>();
}
