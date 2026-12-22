import { ChangeDetectionStrategy, Component, computed, input, output } from '@angular/core';

/** Número com − e + nas telas do Rei/Rainha da Praia. No limite o botão continua focável, só não
 *  responde. */
@Component({
  selector: 'og-kob-stepper',
  changeDetection: ChangeDetectionStrategy.OnPush,
  host: { role: 'group', '[attr.aria-label]': 'label()' },
  template: `
    <div class="label">{{ label() }}</div>
    <div class="stepper">
      <button type="button" [attr.aria-label]="less()" [attr.aria-disabled]="atMin() || null" (click)="bump(-1)">−</button>
      <span class="value" aria-live="polite">{{ value() }}</span>
      <button type="button" [attr.aria-label]="more()" [attr.aria-disabled]="atMax() || null" (click)="bump(1)">+</button>
    </div>
    @if (error(); as message) {
      <p class="error" role="alert">{{ message }}</p>
    } @else if (hint()) {
      <p>{{ hint() }}</p>
    }
  `,
  styles: `
    :host { display: block; min-width: 0; font-family: var(--nx-font-ui); }
    .label { margin-bottom: 8px; font-size: 13px; font-weight: 600; color: var(--nx-text); }
    .stepper { display: flex; align-items: center; gap: 6px; padding: 4px; border: 1px solid var(--nx-line-strong); border-radius: var(--nx-r-3); background: var(--nx-bg); }
    button { flex: none; width: 44px; height: 44px; border: 1px solid var(--nx-line); border-radius: var(--nx-r-2); background: var(--nx-surface-1); color: var(--nx-text); font-family: var(--nx-font-display); font-size: 20px; cursor: pointer; }
    button[aria-disabled='true'] { opacity: 0.35; cursor: not-allowed; }
    button:focus-visible { outline: 2px solid var(--nx-orange-500); outline-offset: 2px; }
    .value { flex: 1; text-align: center; font-family: var(--nx-font-mono); font-weight: 600; font-size: 18px; color: var(--nx-text); font-variant-numeric: tabular-nums; }
    p { margin: 6px 0 0; font-size: 12.5px; line-height: 1.5; color: var(--nx-text-mute); }
    .error { color: var(--nx-live); }
  `,
})
export class OgKobStepperComponent {
  readonly label = input.required<string>();
  readonly value = input.required<number>();
  readonly min = input.required<number>();
  readonly max = input.required<number>();
  /** Nome dos botões para quem usa leitor de tela: "Menos grupos", "Mais grupos". */
  readonly less = input.required<string>();
  readonly more = input.required<string>();
  readonly hint = input('');
  readonly error = input<string | null>(null);
  readonly disabled = input(false);
  readonly valueChange = output<number>();

  protected readonly atMin = computed(() => this.disabled() || this.value() <= this.min());
  protected readonly atMax = computed(() => this.disabled() || this.value() >= this.max());

  protected bump(delta: 1 | -1): void {
    if (delta < 0 ? this.atMin() : this.atMax()) return;
    this.valueChange.emit(this.value() + delta);
  }
}
