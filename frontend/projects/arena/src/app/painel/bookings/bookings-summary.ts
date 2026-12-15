import { bookingIsActive, type ArenaBooking } from './arena-booking.model';

type SummaryBooking = Pick<ArenaBooking, 'status' | 'attendanceStatus' | 'amountReais'>;

/** Presença que ainda espera a recepção: nem check-in feito, nem no-show. Só conta reserva ativa. */
export function pendingCheckInCount(bookings: readonly SummaryBooking[]): number {
  return bookings.filter(
    (b) => bookingIsActive(b) && b.attendanceStatus !== 'checked_in' && b.attendanceStatus !== 'no_show',
  ).length;
}

export interface PaidSplit {
  /** Reservas ativas com valor acima de zero. */
  paid: number;
  /** Reservas ativas sem valor: cortesia, aula, horário fixo já pago no plano. */
  free: number;
}

/** Quebra do faturamento do período: quantas reservas ativas têm valor e quantas saíram de graça. */
export function paidSplit(bookings: readonly SummaryBooking[]): PaidSplit {
  let paid = 0;
  let free = 0;
  for (const b of bookings) {
    if (!bookingIsActive(b)) continue;
    if ((b.amountReais ?? 0) > 0) paid += 1;
    else free += 1;
  }
  return { paid, free };
}

/** "Turma da Manhã (Ana)", "Ana +2" — quem são os mensalistas do período, sem repetir o mesmo
 *  cliente que joga em vários dias. Vazio quando não há nenhum. */
export function recurringCustomersNote(names: readonly string[]): string {
  const unique = [...new Set(names.map((n) => n.trim()).filter(Boolean))];
  if (unique.length === 0) return '';
  if (unique.length === 1) return unique[0]!;
  return `${unique[0]} +${unique.length - 1}`;
}
