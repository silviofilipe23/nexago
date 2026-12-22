import { ChangeDetectionStrategy, Component, input, output } from '@angular/core';

/** Seletor de opção única em chips. Clicar num chip emite `changed` com a opção — telas mock
 *  antigas que não escutam o output continuam visuais como antes. */
@Component({
  selector: 'og-select-chips',
  changeDetection: ChangeDetectionStrategy.OnPush,
  host: { class: 'og-select-chips' },
  template: `
    @for (o of options(); track o) {
      <span
        class="og-select-chip"
        [class.active]="o === active()"
        [attr.aria-disabled]="isDisabled(o) || null"
        [style.opacity]="isDisabled(o) ? 0.5 : null"
        [style.cursor]="isDisabled(o) ? 'not-allowed' : 'pointer'"
        (click)="pick(o)"
        >{{ o }}</span
      >
    }
  `,
})
export class OgSelectChipsComponent {
  readonly options = input.required<string[]>();
  readonly active = input<string>('');
  /** Opções à mostra que não se pode escolher; a tela explica o motivo ao lado. */
  readonly disabledOptions = input<readonly string[]>([]);
  readonly changed = output<string>();

  protected isDisabled(option: string): boolean {
    return this.disabledOptions().includes(option);
  }

  protected pick(option: string): void {
    if (!this.isDisabled(option)) this.changed.emit(option);
  }
}
