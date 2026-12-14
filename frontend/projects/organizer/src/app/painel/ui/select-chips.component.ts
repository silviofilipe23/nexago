import { ChangeDetectionStrategy, Component, inject, input, output } from '@angular/core';
import { OgFormFieldComponent } from './form-field.component';

/** Seletor de opção única em chips. Cada chip é um `<button>` com `aria-pressed`, então o
 *  teclado alcança e aciona (Tab, Enter, Espaço). Dentro de um `og-form-field` o grupo se nomeia
 *  pelo rótulo do campo; fora dele, por `ariaLabel`. Clicar num chip emite `changed` com a opção —
 *  telas mock antigas que não escutam o output continuam visuais como antes. */
@Component({
  selector: 'og-select-chips',
  changeDetection: ChangeDetectionStrategy.OnPush,
  host: {
    class: 'og-select-chips',
    role: 'group',
    '[attr.aria-labelledby]': 'ariaLabel() ? null : (field?.labelId ?? null)',
    '[attr.aria-label]': 'ariaLabel() || null',
  },
  template: `
    @for (o of options(); track o) {
      <button type="button" class="og-select-chip" [class.active]="o === active()" [attr.aria-pressed]="o === active()" (click)="changed.emit(o)">
        {{ o }}
      </button>
    }
  `,
})
export class OgSelectChipsComponent {
  readonly options = input.required<string[]>();
  readonly active = input<string>('');
  /** Nome do grupo quando ele não está dentro de um `og-form-field`. */
  readonly ariaLabel = input<string>('');
  readonly changed = output<string>();

  protected readonly field = inject(OgFormFieldComponent, { optional: true });
}
