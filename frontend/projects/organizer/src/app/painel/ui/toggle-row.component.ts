import { ChangeDetectionStrategy, Component, input, output } from '@angular/core';

let nextToggleId = 0;

/** Linha título + descrição + switch. A linha inteira é o controle (`role="switch"`): clicar,
 *  Enter ou Espaço alternam e emitem `toggled` com o valor novo — telas mock antigas que não
 *  escutam o output continuam visuais como antes (estado vem só do input `on`). Com `disabled`
 *  nada emite, a linha sai do Tab e o switch fica apagado. */
@Component({
  selector: 'og-toggle-row',
  changeDetection: ChangeDetectionStrategy.OnPush,
  host: {
    class: 'og-toggle-row',
    role: 'switch',
    '[attr.tabindex]': 'disabled() ? -1 : 0',
    '[attr.aria-checked]': 'on()',
    '[attr.aria-labelledby]': 'titleId',
    '[attr.aria-describedby]': 'desc() ? descId : null',
    '(click)': 'onClick()',
    '(keydown.enter)': 'onKey($event)',
    '(keydown.space)': 'onKey($event)',
    '[style.cursor]': 'disabled() ? "not-allowed" : "pointer"',
    '[class.og-toggle-row-disabled]': 'disabled()',
    '[attr.aria-disabled]': 'disabled() || null',
  },
  template: `
    <div class="og-toggle-row-text">
      <div class="og-toggle-row-title" [id]="titleId">{{ title() }}</div>
      @if (desc()) {
        <div class="og-toggle-row-desc" [id]="descId">{{ desc() }}</div>
      }
    </div>
    <span class="og-toggle" [class.on]="on()" aria-hidden="true"></span>
  `,
  styles: `
    :host(.og-toggle-row-disabled) .og-toggle {
      opacity: 0.45;
      cursor: not-allowed;
    }
    :host(.og-toggle-row-disabled) .og-toggle-row-title {
      color: var(--nx-text-mute);
    }
  `,
})
export class OgToggleRowComponent {
  readonly title = input.required<string>();
  readonly desc = input<string>('');
  readonly on = input(false);
  readonly disabled = input(false);
  readonly toggled = output<boolean>();

  protected readonly titleId = `og-toggle-title-${nextToggleId}`;
  protected readonly descId = `og-toggle-desc-${nextToggleId++}`;

  protected onClick(): void {
    if (this.disabled()) return;
    this.toggled.emit(!this.on());
  }

  /** Espaço rolaria a página e Enter não chega como clique num elemento que não é botão. */
  protected onKey(event: Event): void {
    event.preventDefault();
    this.onClick();
  }
}
