import { ChangeDetectionStrategy, Component, ElementRef, afterEveryRender, inject, input, viewChild } from '@angular/core';

let nextFieldId = 0;

/** Controles nativos que um `<label>` consegue nomear. `file` fica de fora: aparece escondido,
 *  atrás de um botão próprio, e roubaria o rótulo do campo de verdade. */
const LABELABLE_CONTROL = 'input:not([type="hidden"]):not([type="file"]), select, textarea';

/** Rótulo + conteúdo — envolve inputs e seletores dos wizards.
 *
 *  O rótulo nomeia o controle de verdade: com `for` aponta para o id informado; sem ele,
 *  liga-se sozinho ao primeiro input/select/textarea projetado (gerando um id se faltar).
 *  Controles compostos (chips, stepper) não são rotuláveis por `<label>`: eles leem `labelId`
 *  e se nomeiam por `aria-labelledby`. */
@Component({
  selector: 'og-form-field',
  changeDetection: ChangeDetectionStrategy.OnPush,
  host: { class: 'og-field' },
  template: `
    <label #labelEl class="og-field-label" [id]="labelId">{{ label() }}</label>
    <ng-content />
  `,
})
export class OgFormFieldComponent {
  readonly label = input.required<string>();
  /** Id do controle nativo que este rótulo nomeia. Opcional: sem ele, o primeiro controle
   *  projetado é ligado automaticamente. */
  readonly controlId = input('', { alias: 'for' });

  /** Id do rótulo — `aria-labelledby` dos controles compostos projetados aqui dentro. */
  readonly labelId = `og-field-label-${nextFieldId++}`;

  private readonly host = inject<ElementRef<HTMLElement>>(ElementRef);
  private readonly labelEl = viewChild.required<ElementRef<HTMLLabelElement>>('labelEl');

  constructor() {
    // Direto no DOM (sem signal): o controle pode entrar e sair por `@if` a qualquer render,
    // e escrever um signal aqui agendaria outro ciclo de detecção a cada passada.
    afterEveryRender(() => this.linkControl());
  }

  private linkControl(): void {
    const label = this.labelEl().nativeElement;
    const target = this.controlId() || this.projectedControlId();
    if (label.htmlFor !== target) label.htmlFor = target;
  }

  private projectedControlId(): string {
    const control = this.host.nativeElement.querySelector<HTMLElement>(LABELABLE_CONTROL);
    if (!control) return '';
    if (!control.id) control.id = `${this.labelId}-control`;
    return control.id;
  }
}
