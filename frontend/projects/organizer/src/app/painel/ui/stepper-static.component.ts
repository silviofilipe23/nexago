import { ChangeDetectionStrategy, Component, input, output } from '@angular/core';
import { OgIconComponent } from './icon.component';

let nextStepperId = 0;

/** Campo numérico com botões −/+. Os botões são `<button>` (Tab, Enter, Espaço) e emitem `bump`
 *  (+1/−1); o valor é anunciado a cada troca. Desabilitado, os botões saem do teclado e não
 *  emitem — telas mock antigas que não escutam o output continuam visuais como antes. */
@Component({
  selector: 'og-stepper-static',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgIconComponent],
  host: { class: 'og-field' },
  template: `
    <span class="og-field-label" [id]="labelId">{{ label() }}</span>
    <div class="og-stepper" role="group" [attr.aria-labelledby]="labelId" [attr.aria-disabled]="disabled() || null">
      <button type="button" class="og-stepper-btn" [disabled]="disabled()" [attr.aria-label]="'Diminuir ' + label()" (click)="onBump(-1)">
        <span aria-hidden="true">–</span>
      </button>
      <output class="og-stepper-value" aria-live="polite">{{ value() }}<span>{{ suffix() }}</span></output>
      <button type="button" class="og-stepper-btn" [disabled]="disabled()" [attr.aria-label]="'Aumentar ' + label()" (click)="onBump(1)">
        <og-icon name="plus" [size]="16" aria-hidden="true" />
      </button>
    </div>
  `,
})
export class OgStepperStaticComponent {
  readonly label = input.required<string>();
  readonly value = input.required<string>();
  readonly suffix = input<string>('');
  /** Desabilitado: os botões não emitem `bump` e ficam apagados. */
  readonly disabled = input(false);
  readonly bump = output<number>();

  protected readonly labelId = `og-stepper-label-${nextStepperId++}`;

  protected onBump(delta: number): void {
    if (!this.disabled()) this.bump.emit(delta);
  }
}
