import { ChangeDetectionStrategy, Component, computed, input, output, signal } from '@angular/core';
import { arenaFunctions } from '../data/functions';
import { ModalComponent } from '../ui/modal.component';
import { formatReais, type ClubParticipant } from './club.model';
import { confirmClubParticipantPayment } from './clubs-repository';

/** Confirma o pagamento feito na arena (ou desfaz, quando a vaga já está marcada como paga).
 *  PIX pendente vira vaga paga na arena e o servidor cancela a cobrança online. */
@Component({
  selector: 'ar-club-payment-confirm-modal',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [ModalComponent],
  template: `
    <ar-modal (close)="closed.emit()">
      @if (undo()) {
        <p class="modal-title">Desfazer o pagamento de {{ participant().athleteName }}?</p>
        <p class="modal-text">A vaga continua garantida e volta a aparecer como "a pagar na arena".</p>
      } @else {
        <p class="modal-title">Confirmar pagamento de {{ participant().athleteName }}?</p>
        <p class="modal-text">
          Registra que <strong>{{ amount() }}</strong> foram pagos na arena (dinheiro, cartão ou PIX direto).
          @if (participant().status === 'pending_payment') {
            O PIX gerado no app é cancelado e a vaga fica confirmada.
          }
          Pagamento na arena não passa pela carteira nexaGO.
        </p>
      }
      @if (error(); as err) {
        <div class="error-banner">{{ err }}</div>
      }
      <div class="modal-actions">
        <button type="button" class="ar-mini-btn" (click)="closed.emit()">Voltar</button>
        <button
          type="button"
          class="ar-mini-btn"
          [class.ar-mini-btn-primary]="!undo()"
          [class.danger]="undo()"
          [disabled]="saving() || readOnly()"
          (click)="submit()"
        >
          @if (saving()) {
            Salvando…
          } @else if (undo()) {
            Desfazer pagamento
          } @else {
            Confirmar pagamento
          }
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
      margin: 0;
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

    .ar-mini-btn.danger {
      border-color: rgba(255, 59, 48, 0.4);
      color: var(--nx-live);
    }
  `,
})
export class ClubPaymentConfirmModalComponent {
  readonly sessionId = input.required<string>();
  readonly participant = input.required<ClubParticipant>();
  readonly readOnly = input(false);
  readonly closed = output<void>();
  readonly saved = output<void>();

  protected readonly saving = signal(false);
  protected readonly error = signal<string | null>(null);

  /** Vaga onsite já paga: o modal desfaz a marcação. */
  protected readonly undo = computed(() => this.participant().onsitePaid);
  protected readonly amount = computed(() => formatReais(this.participant().amountReais));

  protected async submit(): Promise<void> {
    if (this.saving() || this.readOnly()) return;
    this.saving.set(true);
    this.error.set(null);
    try {
      await confirmClubParticipantPayment(arenaFunctions(), this.sessionId(), this.participant().id, !this.undo());
      this.saved.emit();
    } catch (err) {
      this.error.set(err instanceof Error ? err.message : 'Não foi possível registrar o pagamento.');
    } finally {
      this.saving.set(false);
    }
  }
}
