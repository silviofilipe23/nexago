import { ChangeDetectionStrategy, Component, ElementRef, inject, input } from '@angular/core';

/** Linha de opção única (`role="radio"`). Quem escolhe continua sendo o `(click)` do pai; Enter e
 *  Espaço disparam esse mesmo clique, então o teclado aciona sem o pai mudar nada. Com
 *  `disabled` a linha segue focável (o organizador descobre o porquê pela descrição) mas o
 *  teclado não dispara o clique; o pai continua recusando o clique do mouse. */
@Component({
  selector: 'og-radio-row',
  changeDetection: ChangeDetectionStrategy.OnPush,
  host: {
    class: 'og-radio-row',
    role: 'radio',
    tabindex: '0',
    '[class.selected]': 'selected()',
    '[attr.aria-checked]': 'selected()',
    '[attr.aria-disabled]': 'disabled() || null',
    '(keydown.enter)': 'onKey($event)',
    '(keydown.space)': 'onKey($event)',
  },
  template: `
    <span class="og-radio-dot" aria-hidden="true">
      @if (selected()) {
        <span></span>
      }
    </span>
    <div class="og-radio-body">
      <div class="og-radio-title">{{ title() }}</div>
      @if (desc()) {
        <div class="og-radio-desc">{{ desc() }}</div>
      }
    </div>
    @if (right()) {
      <span class="og-radio-right">{{ right() }}</span>
    }
  `,
})
export class OgRadioRowComponent {
  readonly selected = input(false);
  readonly title = input.required<string>();
  readonly desc = input<string>('');
  readonly right = input<string>('');
  /** Opção indisponível: apagada, `aria-disabled` e sem acionar pelo teclado. */
  readonly disabled = input(false);

  private readonly host = inject<ElementRef<HTMLElement>>(ElementRef);

  /** Espaço rolaria a página; o clique sintético cai no `(click)` que o pai já escuta. */
  protected onKey(event: Event): void {
    event.preventDefault();
    if (!this.disabled()) this.host.nativeElement.click();
  }
}
