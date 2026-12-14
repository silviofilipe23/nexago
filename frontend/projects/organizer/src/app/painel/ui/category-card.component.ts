import { ChangeDetectionStrategy, Component, computed, input, output } from '@angular/core';
import { OgIconComponent } from './icon.component';

/** Card de categoria dentro dos wizards: nome, tags e ações em cima; vagas/preço/formato/início
 *  numa faixa de números embaixo. */
@Component({
  selector: 'og-category-card',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgIconComponent],
  host: {
    class: 'og-category-card',
    role: 'article',
    '[class.highlight]': 'highlight()',
    '[attr.aria-label]': 'name()',
  },
  template: `
    <div class="og-category-card-head">
      <div class="og-category-card-id">
        <h3 class="og-category-card-name">{{ name() }}</h3>
        @if (tags().length > 0) {
          <div class="og-tag-row">
            @for (t of tags(); track t) {
              <span class="og-tag">{{ t }}</span>
            }
          </div>
        }
      </div>
      <div class="og-category-card-actions">
        <button type="button" class="og-mini-btn" (click)="edit.emit()"><og-icon name="edit" [size]="13" />Editar</button>
        @if (removable()) {
          <button type="button" class="og-ghost-btn og-category-card-remove" [attr.aria-label]="'Remover ' + name()" (click)="remove.emit()">Remover</button>
        }
      </div>
    </div>
    <dl class="og-category-card-meta" [style.--og-cat-meta-cols]="metaCols()">
      <div class="og-category-card-meta-item">
        <dt class="og-category-card-meta-label">Vagas</dt>
        <dd class="og-category-card-meta-value">{{ vagas() }}</dd>
      </div>
      <div class="og-category-card-meta-item">
        <dt class="og-category-card-meta-label">Preço</dt>
        <dd class="og-category-card-meta-value mono" [class.custom]="customPrice()">{{ price() }}</dd>
      </div>
      <div class="og-category-card-meta-item">
        <dt class="og-category-card-meta-label">Formato</dt>
        <dd class="og-category-card-meta-value">{{ format() }}</dd>
      </div>
      @if (start()) {
        <div class="og-category-card-meta-item">
          <dt class="og-category-card-meta-label">Início</dt>
          <dd class="og-category-card-meta-value mono small" [class.error]="!!startError()">{{ start() }}</dd>
        </div>
      }
    </dl>
    @if (startError(); as msg) {
      <p class="og-wizard-error og-category-card-error">{{ msg }}</p>
    }
  `,
})
export class OgCategoryCardComponent {
  readonly name = input.required<string>();
  readonly tags = input<string[]>([]);
  readonly vagas = input.required<string>();
  readonly price = input.required<string>();
  /** Preço próprio, diferente do padrão do torneio — o valor ganha a cor de destaque. */
  readonly customPrice = input(false);
  readonly format = input.required<string>();
  /** Início da categoria já formatado; vazio = sem horário próprio (o item some). */
  readonly start = input('');
  /** Início fora do período do torneio (datas mudaram depois): pinta o horário e explica. */
  readonly startError = input<string | null>(null);
  readonly highlight = input(false);
  readonly removable = input(false);
  readonly edit = output<void>();
  readonly remove = output<void>();

  protected readonly metaCols = computed(() => (this.start() ? 4 : 3));
}
