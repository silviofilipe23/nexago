import { ChangeDetectionStrategy, Component, computed, input, linkedSignal, output } from '@angular/core';
import type { PrizeDrawRules } from '../data/prize-draw.model';
import { OgCardComponent } from '../ui/card.component';
import { OgToggleRowComponent } from '../ui/toggle-row.component';
import { fromDateTimeLocal, toDateTimeLocal } from './brindes-datetime';

export interface PrizeRulesChange {
  readonly rules: PrizeDrawRules;
  readonly drawAt: number | null;
}

/**
 * Regras do sorteio (A1). Cada toggle grava na hora; o horário tem botão próprio. Depois que
 * o sorteio começa (`live`/`closed`) o servidor recusa mudança, então tudo trava aqui também.
 * Sem "avisar atletas da cidade": fora desta entrega.
 */
@Component({
  selector: 'og-brindes-rules-card',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [OgCardComponent, OgToggleRowComponent],
  template: `
    <og-card title="Regras do sorteio">
      <og-toggle-row
        title="Um brinde por atleta"
        desc="Quem já ganhou sai das próximas rodadas."
        [on]="rules().onePrizePerAthlete"
        [disabled]="locked() || busy()"
        (toggled)="emit({ onePrizePerAthlete: $event })"
      />
      <og-toggle-row
        title="Precisa estar presente"
        desc="Ganhador ausente: você sorteia de novo, com registro."
        [on]="rules().requirePresence"
        [disabled]="locked() || busy()"
        (toggled)="emit({ requirePresence: $event })"
      />
      <div class="rc-time">
        <label class="og-field-label" for="rc-draw-at">Horário previsto do sorteio</label>
        <div class="rc-time-row">
          <input
            id="rc-draw-at"
            class="og-input-el"
            type="datetime-local"
            [value]="drawAtLocal()"
            [disabled]="locked() || busy()"
            (input)="drawAtLocal.set($any($event.target).value)"
          />
          <button type="button" class="og-mini-btn" [disabled]="!timeDirty() || locked() || busy()" (click)="saveTime()">
            Salvar
          </button>
        </div>
        <span class="rc-hint">Informativo: aparece no app e no telão. Quem começa o sorteio é você, no console.</span>
      </div>
      @if (locked()) {
        <p class="rc-hint">O sorteio já começou: as regras não mudam mais.</p>
      }
    </og-card>
  `,
  styles: `
    .rc-time {
      display: flex;
      flex-direction: column;
      gap: 8px;
      margin-top: 14px;
    }
    .rc-time-row {
      display: flex;
      gap: 8px;
      align-items: center;
    }
    .rc-time-row input {
      flex: 1;
      min-width: 0;
      color-scheme: dark;
    }
    .rc-hint {
      margin: 0;
      font-size: 12px;
      color: var(--nx-text-dim);
      line-height: 1.5;
    }
  `,
})
export class BrindesRulesCardComponent {
  readonly rules = input.required<PrizeDrawRules>();
  readonly drawAt = input<number | null>(null);
  readonly locked = input(false);
  readonly busy = input(false);
  readonly changed = output<PrizeRulesChange>();

  protected readonly drawAtLocal = linkedSignal(() => toDateTimeLocal(this.drawAt()));
  protected readonly timeDirty = computed(() => fromDateTimeLocal(this.drawAtLocal()) !== this.drawAt());

  protected emit(patch: Partial<PrizeDrawRules>): void {
    this.changed.emit({ rules: { ...this.rules(), ...patch }, drawAt: this.drawAt() });
  }

  protected saveTime(): void {
    this.changed.emit({ rules: this.rules(), drawAt: fromDateTimeLocal(this.drawAtLocal()) });
  }
}
