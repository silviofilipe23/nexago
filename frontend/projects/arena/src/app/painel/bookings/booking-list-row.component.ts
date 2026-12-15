import { ChangeDetectionStrategy, Component, computed, input } from '@angular/core';
import { AvatarComponent } from '../ui/avatar.component';
import {
  attendanceLabel,
  bookingCourtLabel,
  bookingIsActive,
  bookingStatusLabel,
  formatBRL,
  PROFESSOR_BOOKING_TAG,
  professorBookingLabel,
  type ArenaBooking,
} from './arena-booking.model';

type ChipTone = 'orange' | 'green' | 'red' | 'yellow' | 'dim';

const ATTENDANCE_TONE: Record<string, ChipTone> = {
  pending: 'orange',
  confirmed: 'orange',
  checked_in: 'green',
  no_show: 'red',
};

function statusTone(status: string): ChipTone {
  const s = status.toLowerCase().trim();
  if (s === 'canceled' || s === 'cancelled') return 'red';
  if (s === 'completed') return 'dim';
  if (s === 'pending_payment') return 'yellow';
  return 'green';
}

/** Uma linha da lista de Reservas: avatar + cliente, quadra/modalidade, horário, valor, check-in e
 *  status. As colunas vêm de `--bk-cols`, definido pela tela (o cabeçalho usa a mesma grade).
 *
 *  O avatar abre a foto ampliada (`zoomable`) e segura o clique: a linha inteira abre a reserva.
 *  No celular a linha vira um bloco de três faixas (cliente + valor, quadra + horário, selos). */
@Component({
  selector: 'ar-booking-list-row',
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [AvatarComponent],
  host: {
    '[class.canceled]': '!active()',
  },
  template: `
    <div class="cell client">
      <ar-avatar
        [name]="customer()"
        [photoUrl]="photoUrl()"
        [size]="36"
        zoomable
        [personRole]="booking().bookedAsProfessor ? 'Professor' : 'Atleta'"
        [meta]="zoomMeta()"
      />
      <div class="client-text">
        <span class="name">{{ customer() }}</span>
        @if (booking().bookedAsProfessor || booking().isRecurring) {
          <span class="tags">
            @if (booking().bookedAsProfessor) {
              <span class="tag tag-blue" [title]="professorHint()">{{ professorTag }}</span>
            }
            @if (booking().isRecurring) {
              <span class="tag">Mensalista</span>
            }
          </span>
        }
      </div>
    </div>
    <div class="cell slot">{{ courtLine() }}</div>
    <div class="cell time"><span class="time-chip">{{ booking().startTime }}–{{ booking().endTime }}</span></div>
    <div class="cell amount" [class.zero]="!booking().amountReais">{{ amount() }}</div>
    <div class="chips">
      <div class="cell checkin">
        <span class="chip outline" [class]="'tone-' + attendanceTone()">{{ attendance() }}</span>
      </div>
      <div class="cell status">
        <span class="chip filled" [class]="'tone-' + statusChipTone()">{{ status() }}</span>
      </div>
    </div>
  `,
  styles: `
    @use 'breakpoints' as ar;

    :host {
      display: grid;
      grid-template-columns: var(--bk-cols);
      column-gap: 16px;
      align-items: center;
      padding: 16px 24px;
      cursor: pointer;
      transition: background var(--nx-d-fast) var(--nx-ease-out);
      outline: none;
    }

    :host(:hover) {
      background: var(--nx-surface-1);
    }

    :host(:focus-visible) {
      background: var(--nx-surface-1);
      box-shadow: inset 3px 0 0 var(--nx-orange-500);
    }

    :host(.canceled) .client,
    :host(.canceled) .slot,
    :host(.canceled) .time,
    :host(.canceled) .amount {
      opacity: 0.55;
    }

    .cell {
      min-width: 0;
    }

    /* No desktop os dois selos são colunas da grade; no celular viram uma faixa só. */
    .chips {
      display: contents;
    }

    .client {
      display: flex;
      align-items: center;
      gap: 12px;
    }

    .client-text {
      display: flex;
      align-items: center;
      gap: 8px;
      min-width: 0;
    }

    .name {
      min-width: 0;
      font-family: var(--nx-font-display);
      font-weight: 600;
      font-size: 15px;
      line-height: 22px;
      color: var(--nx-text);
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }

    .tags {
      display: inline-flex;
      gap: 6px;
      flex: none;
    }

    .tag {
      padding: 2px 8px;
      border-radius: var(--nx-r-pill);
      background: var(--nx-surface-2);
      font-size: 11px;
      font-weight: 600;
      line-height: 14px;
      color: var(--nx-text-mute);
      white-space: nowrap;
    }

    .tag-blue {
      background: rgba(91, 155, 255, 0.12);
      color: #5b9bff;
    }

    .slot {
      font-size: 14px;
      line-height: 20px;
      color: var(--nx-text-mute);
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }

    .time-chip {
      display: inline-block;
      padding: 4px 8px;
      border-radius: var(--nx-r-2);
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line);
      font-family: var(--nx-font-mono);
      font-size: 13.5px;
      font-weight: 500;
      line-height: 20px;
      font-variant-numeric: tabular-nums;
      color: var(--nx-text);
      white-space: nowrap;
    }

    .amount {
      text-align: right;
      font-family: var(--nx-font-mono);
      font-size: 14px;
      font-weight: 500;
      font-variant-numeric: tabular-nums;
      color: var(--nx-text);
      white-space: nowrap;
    }

    .amount.zero {
      color: var(--nx-text-dim);
    }

    .chip {
      display: inline-flex;
      align-items: center;
      padding: 4px 12px;
      border-radius: var(--nx-r-pill);
      font-family: var(--nx-font-mono);
      font-size: 11px;
      font-weight: 600;
      line-height: 14px;
      white-space: nowrap;
    }

    .chip.outline {
      background: var(--nx-surface-1);
      border: 1px solid var(--nx-line-strong);
      letter-spacing: 0.1em;
      text-transform: uppercase;
    }

    .chip.outline.tone-orange {
      border-color: var(--nx-orange-500);
      color: var(--nx-orange-500);
    }

    .chip.outline.tone-green {
      border-color: rgba(43, 209, 126, 0.5);
      color: var(--nx-win);
    }

    .chip.outline.tone-red {
      border-color: rgba(255, 59, 48, 0.5);
      color: var(--nx-live);
    }

    .chip.outline.tone-dim {
      color: var(--nx-text-mute);
    }

    .chip.filled {
      border: 1px solid transparent;
      font-family: var(--nx-font-display);
      font-size: 12px;
    }

    .chip.filled.tone-green {
      background: rgba(43, 209, 126, 0.14);
      color: var(--nx-win);
    }

    .chip.filled.tone-red {
      background: rgba(255, 59, 48, 0.12);
      color: var(--nx-live);
    }

    .chip.filled.tone-yellow {
      background: rgba(244, 197, 67, 0.14);
      color: var(--nx-pending);
    }

    .chip.filled.tone-dim {
      background: var(--nx-surface-2);
      color: var(--nx-text-mute);
    }

    /* Abaixo de 1180px a barra lateral come a largura e as seis colunas não cabem. */
    @include ar.below(lg) {
      :host {
        grid-template-columns: minmax(0, 1fr) auto;
        grid-template-areas:
          'client amount'
          'slot time'
          'chips chips';
        row-gap: 10px;
        padding: 14px var(--ar-pad-page-x, 16px);
      }

      .client {
        grid-area: client;
      }

      .amount {
        grid-area: amount;
      }

      .slot {
        grid-area: slot;
        white-space: normal;
      }

      .time {
        grid-area: time;
        justify-self: end;
      }

      .chips {
        grid-area: chips;
        display: flex;
        flex-wrap: wrap;
        gap: 8px;
      }
    }
  `,
})
export class BookingListRowComponent {
  readonly booking = input.required<ArenaBooking>();
  /** Nome que a recepção vê (cliente de balcão ou apelido/nome do atleta). */
  readonly customer = input.required<string>();
  readonly photoUrl = input<string | null>(null);

  protected readonly professorTag = PROFESSOR_BOOKING_TAG;

  protected readonly active = computed(() => bookingIsActive(this.booking()));
  protected readonly courtLine = computed(() => {
    const b = this.booking();
    const court = bookingCourtLabel(b);
    return b.sportLabel ? `${court} · ${b.sportLabel}` : court;
  });
  protected readonly zoomMeta = computed(() => {
    const b = this.booking();
    return `${bookingCourtLabel(b)} · ${b.startTime}–${b.endTime}`;
  });
  protected readonly amount = computed(() => formatBRL(this.booking().amountReais));
  protected readonly attendance = computed(() => attendanceLabel(this.booking().attendanceStatus));
  protected readonly attendanceTone = computed<ChipTone>(() =>
    this.active() ? (ATTENDANCE_TONE[this.booking().attendanceStatus] ?? 'orange') : 'dim',
  );
  protected readonly status = computed(() => bookingStatusLabel(this.booking().status));
  protected readonly statusChipTone = computed(() => statusTone(this.booking().status));
  protected readonly professorHint = computed(() => professorBookingLabel(this.booking()) ?? '');
}
