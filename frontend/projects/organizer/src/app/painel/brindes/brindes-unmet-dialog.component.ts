import { ChangeDetectionStrategy, Component, input, output, signal } from '@angular/core';
import type { PrizeRequirement } from '../data/prize-draw.model';
import { requirementLabel } from '../data/prize-draw-selectors';

/**
 * "Não cumpriu" exige dizer QUAL requisito (`unmetRequirementId` é obrigatório no contrato):
 * vai para o registro público. Mesmo visual do `og-confirm-dialog`.
 */
@Component({
  selector: 'og-brindes-unmet-dialog',
  changeDetection: ChangeDetectionStrategy.OnPush,
  host: {
    class: 'og-dialog-backdrop',
    '(click)': 'cancelled.emit()',
    '(document:keydown.escape)': 'cancelled.emit()',
  },
  template: `
    <div class="ud" role="dialog" aria-modal="true" aria-label="Requisito não cumprido" (click)="$event.stopPropagation()">
      <div class="ud-title">Qual requisito {{ winnerName() }} não cumpriu?</div>
      <p class="ud-text">Fica no registro público. A unidade volta ao sorteio e um novo nome sai na hora.</p>
      <div class="ud-options" role="radiogroup">
        @for (req of requirements(); track req.id) {
          <label class="ud-option" [class.selected]="selected() === req.id">
            <input type="radio" name="ud-req" [checked]="selected() === req.id" (change)="selected.set(req.id)" />
            {{ label(req) }}
          </label>
        }
      </div>
      @if (error(); as msg) {
        <p class="ud-error">{{ msg }}</p>
      }
      <div class="ud-actions">
        <button type="button" class="og-mini-btn" [disabled]="busy()" (click)="cancelled.emit()">Voltar</button>
        <button
          type="button"
          class="og-mini-btn og-mini-btn-danger"
          [disabled]="busy() || !selected()"
          (click)="confirm()"
        >
          {{ busy() ? 'Aguarde…' : 'Não cumpriu · sortear de novo' }}
        </button>
      </div>
    </div>
  `,
  styles: `
    :host {
      position: fixed;
      inset: 0;
      z-index: 60;
      display: grid;
      place-items: center;
      padding: 20px;
      background: rgb(7 7 8 / 66%);
    }
    .ud {
      width: min(460px, 100%);
      background: var(--nx-surface-0);
      border: 1px solid var(--nx-line);
      border-radius: var(--nx-r-4);
      padding: 22px;
    }
    .ud-title {
      font-family: var(--nx-font-display);
      font-size: 17px;
      font-weight: 800;
    }
    .ud-text {
      margin: 8px 0 0;
      font-size: 13px;
      line-height: 1.55;
      color: var(--nx-text-mute);
    }
    .ud-options {
      display: flex;
      flex-direction: column;
      gap: 6px;
      margin-top: 14px;
    }
    .ud-option {
      display: flex;
      gap: 10px;
      align-items: center;
      padding: 10px 12px;
      border-radius: 10px;
      border: 1px solid var(--nx-line);
      font-size: 13px;
      cursor: pointer;
    }
    .ud-option.selected {
      border-color: var(--nx-orange-500);
      background: var(--nx-orange-tint);
    }
    .ud-option input {
      accent-color: var(--nx-orange-500);
    }
    .ud-error {
      margin: 10px 0 0;
      font-size: 12.5px;
      color: var(--nx-live);
    }
    .ud-actions {
      display: flex;
      justify-content: flex-end;
      flex-wrap: wrap;
      gap: 8px;
      margin-top: 20px;
    }
  `,
})
export class BrindesUnmetDialogComponent {
  readonly winnerName = input.required<string>();
  readonly requirements = input.required<readonly PrizeRequirement[]>();
  readonly busy = input(false);
  readonly error = input<string | null>(null);
  readonly confirmed = output<string>();
  readonly cancelled = output<void>();

  protected readonly selected = signal<string | null>(null);

  protected label(req: PrizeRequirement): string {
    return requirementLabel(req);
  }

  protected confirm(): void {
    const id = this.selected();
    if (id) this.confirmed.emit(id);
  }
}
