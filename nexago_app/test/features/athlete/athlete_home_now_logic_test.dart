import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/arenas/domain/my_booking_item.dart';
import 'package:nexago_app/features/arenas/domain/my_booking_payment.dart';
import 'package:nexago_app/features/athlete/domain/athlete_home_now_logic.dart';

MyBookingItem _booking(String status, {String end = '08:30'}) => MyBookingItem(
      id: 'b1',
      arenaName: 'Arena Sol',
      courtName: 'Quadra 3',
      dateRaw: '2026-10-23',
      startTime: '07:00',
      endTime: end,
      rawStatus: status,
      paymentDisplay: const MyBookingPaymentDisplay(label: 'PIX'),
    );

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  // Quarta-feira, 21/10/2026.
  final now = DateTime(2026, 10, 21, 10);

  group('situação da reserva', () {
    test('lê o status cru, sem ligar para caixa', () {
      expect(homeBookingHeroStatusOf('confirmed'),
          HomeBookingHeroStatus.confirmed);
      expect(
          homeBookingHeroStatusOf('BOOKED'), HomeBookingHeroStatus.confirmed);
      expect(homeBookingHeroStatusOf('pay_at_arena'),
          HomeBookingHeroStatus.payAtArena);
      expect(homeBookingHeroStatusOf('CHECKIN_OPEN'),
          HomeBookingHeroStatus.checkInOpen);
      expect(homeBookingHeroStatusOf('pending_payment'),
          HomeBookingHeroStatus.pendingPayment);
      expect(
          homeBookingHeroStatusOf('PENDING'), HomeBookingHeroStatus.processing);
      expect(homeBookingHeroStatusOf('???'), HomeBookingHeroStatus.other);
    });

    test('urgente = check-in aberto ou pagamento por fazer', () {
      expect(homeBookingIsUrgent(_booking('CHECKIN_OPEN')), isTrue);
      expect(homeBookingIsUrgent(_booking('PENDING_PAYMENT')), isTrue);
      expect(homeBookingIsUrgent(_booking('PENDING')), isTrue);
      expect(homeBookingIsUrgent(_booking('CONFIRMED')), isFalse);
      expect(homeBookingIsUrgent(_booking('PAY_AT_ARENA')), isFalse);
    });

    test('rótulos', () {
      expect(homeBookingStatusLabel(HomeBookingHeroStatus.confirmed),
          'Confirmada');
      expect(homeBookingStatusLabel(HomeBookingHeroStatus.other), 'Reservada');
    });
  });

  group('ordem dos cards', () {
    test('Focus sempre primeiro', () {
      expect(
        orderHomeNowSlides(
          hasFocus: true,
          hasBooking: true,
          bookingUrgent: false,
          hasTraining: true,
          trainingNeedsPresence: false,
        ),
        [
          AthleteHomeNowSlide.focus,
          AthleteHomeNowSlide.booking,
          AthleteHomeNowSlide.training,
        ],
      );
    });

    test('treino pedindo presença passa à frente da reserva tranquila', () {
      expect(
        orderHomeNowSlides(
          hasFocus: false,
          hasBooking: true,
          bookingUrgent: false,
          hasTraining: true,
          trainingNeedsPresence: true,
        ),
        [AthleteHomeNowSlide.training, AthleteHomeNowSlide.booking],
      );
    });

    test('reserva urgente fica à frente do treino pedindo presença', () {
      expect(
        orderHomeNowSlides(
          hasFocus: false,
          hasBooking: true,
          bookingUrgent: true,
          hasTraining: true,
          trainingNeedsPresence: true,
        ),
        [AthleteHomeNowSlide.booking, AthleteHomeNowSlide.training],
      );
    });

    test('sem nada: lista vazia', () {
      expect(
        orderHomeNowSlides(
          hasFocus: false,
          hasBooking: false,
          bookingUrgent: false,
          hasTraining: false,
          trainingNeedsPresence: false,
        ),
        isEmpty,
      );
    });
  });

  group('rótulos de dia e "Depois:"', () {
    test('hoje, amanhã, dia da semana e data', () {
      expect(homeNowDayLabel(DateTime(2026, 10, 21, 20), now), 'Hoje');
      expect(homeNowDayLabel(DateTime(2026, 10, 22), now), 'Amanhã');
      expect(homeNowDayLabel(DateTime(2026, 10, 27), now), 'Terça');
      expect(homeNowDayLabel(DateTime(2026, 11, 4), now), '4 nov');
    });

    test('quando da reserva com e sem fim', () {
      final start = DateTime(2026, 10, 22, 7);
      expect(homeBookingWhenLabel(_booking('CONFIRMED'), start, now),
          'Amanhã · 07:00–08:30');
      expect(homeBookingWhenLabel(_booking('CONFIRMED', end: ''), start, now),
          'Amanhã · 07:00');
    });

    test('teaser e linha do "Depois:"', () {
      final reserva =
          homeNowTeaser('reserva', DateTime(2026, 10, 22), now, time: '07:00');
      final treino = homeNowTeaser('treino', DateTime(2026, 10, 27), now);
      expect(reserva, 'reserva amanhã 07:00');
      expect(treino, 'treino terça');
      final teasers = ['Modo Focus hoje', reserva, treino];
      expect(homeNowLaterLine(teasers, 0),
          'Depois: reserva amanhã 07:00 · treino terça');
      expect(homeNowLaterLine(teasers, 1), 'Depois: treino terça');
      expect(homeNowLaterLine(teasers, 2), isNull);
    });
  });
}
