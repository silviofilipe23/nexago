import { ChangeDetectionStrategy, Component, input, output } from '@angular/core';
import { OgIconComponent } from './icon.component';

/** Linha rótulo/valor + "Editar" — tela de revisão final dos wizards. `edit` leva ao passo
 *  da linha; telas que não escutam o output mantêm o botão só visual. */
@Component({
  selector: 'og-review-row',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgIconComponent],
  host: { class: 'og-review-row' },
  template: `
    <div class="og-review-label">{{ label() }}</div>
    <div class="og-review-value" [class.win]="tone() === 'win'">{{ value() }}</div>
    <button type="button" class="og-review-edit" [attr.aria-label]="'Editar ' + label()" (click)="edit.emit()">
      <og-icon name="edit" [size]="12" />Editar
    </button>
  `,
})
export class OgReviewRowComponent {
  readonly label = input.required<string>();
  readonly value = input.required<string>();
  readonly tone = input<'win' | null>(null);
  readonly edit = output<void>();
}
