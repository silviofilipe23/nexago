import { DestroyRef, Directive, ElementRef, inject, input } from '@angular/core';
import { SidebarRailService } from './sidebar-rail.service';

/**
 * Nome do item no menu recolhido. O rótulo continua no DOM (escondido só da vista), então
 * leitor de tela não depende disto — é pra quem enxerga só o ícone.
 *
 * A etiqueta é desenhada pelo `<nx-rail-tip />` do shell, fora da sidebar: ali dentro o
 * `overflow` da rolagem cortaria qualquer coisa que saísse dos 68px.
 */
@Directive({
  selector: '[nxRailTip]',
  host: {
    '(pointerenter)': 'showOnHover($event)',
    '(focus)': 'showOnKeyboardFocus()',
    '(pointerleave)': 'rail.hideTip()',
    '(blur)': 'rail.hideTip()',
    '(click)': 'rail.hideTip()',
  },
})
export class RailTipDirective {
  protected readonly rail = inject(SidebarRailService);
  private readonly el: ElementRef<HTMLElement> = inject(ElementRef);

  readonly nxRailTip = input.required<string>();

  constructor() {
    inject(DestroyRef).onDestroy(() => this.rail.releaseTip(this.el.nativeElement));
  }

  /** No dedo não há "passar por cima": o toque mostraria a etiqueta e o clique do mesmo
   *  toque a apagaria — um lampejo. Fica pra mouse e caneta. */
  protected showOnHover(event: PointerEvent): void {
    if (event.pointerType !== 'touch') this.show();
  }

  /** Clique também dá foco, e ali a etiqueta já veio (e já foi) com o ponteiro. */
  protected showOnKeyboardFocus(): void {
    if (this.el.nativeElement.matches(':focus-visible')) this.show();
  }

  private show(): void {
    this.rail.showTip(this.el.nativeElement, this.nxRailTip());
  }
}
