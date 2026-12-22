import { afterNextRender, DestroyRef, Directive, ElementRef, inject } from '@angular/core';
import { DOCUMENT } from '@angular/common';

const FOCUSABLE = 'a[href], button:not([disabled]), input:not([disabled]), select:not([disabled]), textarea:not([disabled]), [tabindex]:not([tabindex="-1"])';

/** Diálogo modal: o foco entra nele ao abrir, o Tab não sai e, ao fechar, volta para quem abriu. */
@Directive({
  selector: '[ogKobDialogFocus]',
  host: { tabindex: '-1', '(keydown.tab)': 'cycle($event, false)', '(keydown.shift.tab)': 'cycle($event, true)' },
})
export class KobDialogFocusDirective {
  private readonly host = inject<ElementRef<HTMLElement>>(ElementRef).nativeElement;
  private readonly document = inject(DOCUMENT);

  constructor() {
    const opener = this.document.activeElement;
    afterNextRender(() => this.host.focus());
    inject(DestroyRef).onDestroy(() => {
      if (opener instanceof HTMLElement && opener.isConnected) opener.focus();
    });
  }

  protected cycle(event: Event, isBackwards: boolean): void {
    const items = [...this.host.querySelectorAll<HTMLElement>(FOCUSABLE)];
    const first = items[0];
    const last = items[items.length - 1];
    if (!first || !last) return;
    const active = this.document.activeElement;
    if (isBackwards && (active === first || active === this.host)) {
      event.preventDefault();
      last.focus();
    } else if (!isBackwards && active === last) {
      event.preventDefault();
      first.focus();
    }
  }
}
