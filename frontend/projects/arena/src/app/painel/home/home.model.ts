import { bookingIsActive, dateKeyOf, type ArenaBooking } from '../bookings/arena-booking.model';

export type ReservationStatus = 'confirmada' | 'pendente' | 'checkin' | 'aula';

export interface ReservationRow {
  id: string;
  time: string;
  court: string;
  client: string;
  sport: string;
  status: ReservationStatus;
}

export interface ReviewRow {
  id: string;
  initials: string;
  name: string;
  rating: number;
  text: string;
  date: string;
}

export function greetingFor(hour: number): string {
  if (hour < 12) return 'Bom dia';
  if (hour < 18) return 'Boa tarde';
  return 'Boa noite';
}

export function dateKeyDaysAgo(n: number, from = new Date()): string {
  const d = new Date(from);
  d.setDate(d.getDate() - n);
  return dateKeyOf(d);
}

const WEEKDAY_FORMAT = new Intl.DateTimeFormat('pt-BR', { weekday: 'short' });

/** "qua." → "QUA" (o eixo X já é caixa-alta no CSS; aqui só tira o ponto). */
export function weekdayShortLabel(dateKey: string): string {
  const [y, m, d] = dateKey.split('-').map(Number);
  if (!y || !m || !d) return dateKey;
  return WEEKDAY_FORMAT.format(new Date(y, m - 1, d)).replace('.', '');
}

export function sumAmountForDay(bookings: readonly ArenaBooking[], dateKey: string): number {
  return bookings.filter((b) => b.dateKey === dateKey && bookingIsActive(b)).reduce((sum, b) => sum + (b.amountReais ?? 0), 0);
}

export function countActiveForDay(bookings: readonly ArenaBooking[], dateKey: string): number {
  return bookings.filter((b) => b.dateKey === dateKey && bookingIsActive(b) && b.classSessionId == null).length;
}

export function reservationStatusOf(b: ArenaBooking): ReservationStatus {
  if (b.classSessionId != null) return 'aula';
  if (b.attendanceStatus === 'checked_in') return 'checkin';
  if (b.attendanceStatus === 'pending') return 'pendente';
  return 'confirmada';
}

export function formatBRL(n: number): string {
  return 'R$ ' + n.toLocaleString('pt-BR', { minimumFractionDigits: 2, maximumFractionDigits: 2 });
}

/** "1 avaliação" / "3 avaliações" — o card dizia "1 avaliações". */
export function pluralize(count: number, singular: string, plural: string): string {
  return `${count} ${count === 1 ? singular : plural}`;
}
