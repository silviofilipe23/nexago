import { ChangeDetectionStrategy, Component, computed, input, output, signal, type OnInit } from '@angular/core';
import { arenaFunctions } from '../data/functions';
import { ModalComponent } from '../ui/modal.component';
import { updateClubSessionCapacity } from './clubs-repository';

const MAX_CAPACITY = 500;

/** Vagas próprias de uma sessão do clubinho. Não desce abaixo de quem já está na lista
 *  (confirmados + aguardando PIX) — o servidor confere de novo dentro da transação. */
@Component({
  selector: 'ar-club-session-capacity-modal',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [ModalComponent],
  template: `
    <ar-modal (close)="closed.emit()">
      <p class="modal-title">Vagas desta sessão</p>
      <p class="modal-text">
        Vale só para esta data — o clubinho e as outras sessões continuam com as vagas delas.
        @if (taken() > 0) {
          Já há {{ taken() }} atleta(s) na lista, então o mínimo é {{ taken() }}.
        }
      </p>
      <div class="field-label">Vagas</div>
      <input
        type="number"
        inputmode="numeric"
        class="input-box"
        [min]="minCapacity()"
        [max]="maxCapacity"
        [value]="value()"
        (input)="value.set($any($event.target).value)"
      />
      @if (error(); as err) {
        <div class="error-banner">{{ err }}</div>
      }
      <div class="modal-actions">
        <button type="button" class="ar-mini-btn" (click)="closed.emit()">Cancelar</button>
        <button type="button" class="ar-mini-btn ar-mini-btn-primary" [disabled]="!canSave() || saving()" (click)="save()">
          {{ saving() ? 'Salvando…' : 'Salvar vagas' }}
        </button>
      </div>
    </ar-modal>
  `,
  styles: `
    .modal-title {
      font-family: var(--nx-font-display);
      font-weight: 700;
      font-size: 16px;
      color: var(--nx-text);
      margin: 0 0 8px;
    }

    .modal-text {
      font-size: 12.5px;
      line-height: 1.55;
      color: var(--nx-text-mute);
      margin: 0 0 16px;
    }

    .field-label {
      font-family: var(--nx-font-mono);
      font-size: 9px;
      letter-spacing: 0.14em;
      text-transform: uppercase;
      color: var(--nx-text-dim);
      margin-bottom: 10px;
    }

    .input-box {
      width: 100%;
      height: 46px;
      border-radius: var(--nx-r-2);
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line);
      color: var(--nx-text);
      font-family: var(--nx-font-ui);
      font-size: 14px;
      padding: 0 14px;
      box-sizing: border-box;
    }

    .input-box:focus {
      outline: none;
      border-color: var(--nx-orange-500);
    }

    .error-banner {
      margin-top: 12px;
      border-radius: var(--nx-r-2);
      border: 1px solid var(--nx-live);
      background: rgba(255, 59, 48, 0.08);
      color: var(--nx-live);
      padding: 10px 14px;
      font-size: 12.5px;
    }

    .modal-actions {
      display: flex;
      flex-wrap: wrap;
      justify-content: flex-end;
      gap: 10px;
      margin-top: 18px;
    }
  `,
})
export class ClubSessionCapacityModalComponent implements OnInit {
  readonly sessionId = input.required<string>();
  readonly capacity = input.required<number>();
  /** Confirmados + aguardando PIX. */
  readonly taken = input.required<number>();
  readonly closed = output<void>();
  readonly saved = output<number>();

  protected readonly maxCapacity = MAX_CAPACITY;
  protected readonly value = signal('');
  protected readonly saving = signal(false);
  protected readonly error = signal<string | null>(null);

  protected readonly minCapacity = computed(() => Math.max(1, this.taken()));
  private readonly parsed = computed(() => Number(this.value()));
  protected readonly canSave = computed(() => {
    const n = this.parsed();
    return Number.isInteger(n) && n >= this.minCapacity() && n <= MAX_CAPACITY && n !== this.capacity();
  });

  ngOnInit(): void {
    this.value.set(String(this.capacity()));
  }

  protected async save(): Promise<void> {
    if (!this.canSave() || this.saving()) return;
    this.saving.set(true);
    this.error.set(null);
    try {
      const capacity = this.parsed();
      await updateClubSessionCapacity(arenaFunctions(), this.sessionId(), capacity);
      this.saved.emit(capacity);
    } catch (err) {
      this.error.set(err instanceof Error ? err.message : 'Não foi possível salvar as vagas.');
    } finally {
      this.saving.set(false);
    }
  }
}
