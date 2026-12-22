import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/arenas/domain/my_booking_item.dart';
import 'package:nexago_app/features/arenas/domain/my_booking_payment.dart';
import 'package:nexago_app/features/arenas/domain/my_bookings_providers.dart';
import 'package:nexago_app/features/athlete/domain/athlete_home_taglines.dart';
import 'package:nexago_app/features/athlete/domain/gamification_models.dart';
import 'package:nexago_app/features/athlete/domain/gamification_providers.dart';
import 'package:nexago_app/features/athlete/presentation/athlete_home_page.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/athlete_home/athlete_home_shortcuts_grid.dart';
import 'package:nexago_app/features/tournaments/domain/athlete_tournament_day_logic.dart';
import 'package:nexago_app/features/tournaments/domain/athlete_tournament_day_providers.dart';

Future<void> _pump(
  WidgetTester tester,
  List<MyBookingItem> bookings, {
  AthleteFocusHomeTarget? focus,
}) async {
  // Tela alta: o hero do Focus tem 440 de altura e os atalhos vêm embaixo.
  tester.view.physicalSize = const Size(390, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        gamificationSummaryProvider.overrideWith(
          (ref) => Stream.value(GamificationSummary.initial()),
        ),
        myBookingsStreamProvider.overrideWith((ref) => Stream.value(bookings)),
        athleteFocusHomeTargetProvider.overrideWith((ref) async => focus),
        athleteNextMatchProvider.overrideWith((ref) async => null),
        athleteCourtCallMatchProvider.overrideWith(
          (ref) => Stream.value(null),
        ),
        athleteEventDayContextProvider.overrideWith(
          (ref) async => AthleteEventDayContext(
            registrations: const [],
            matchesByTournament: const {},
            now: DateTime.now(),
          ),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.dark,
        home: const Scaffold(body: AthleteHomePage()),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  testWidgets('topo sem frase do dia embaixo do nome', (tester) async {
    await _pump(tester, const []);
    expect(find.textContaining('Oi, '), findsOneWidget);
    for (final phrase in athleteHomeTaglines.values.expand((p) => p)) {
      expect(find.text(phrase), findsNothing, reason: phrase);
    }
  });

  testWidgets('sem reserva: o card não aparece', (tester) async {
    await _pump(tester, const []);
    expect(find.byKey(const Key('home-next-booking')), findsNothing);
    expect(find.text('Sem próxima reserva agendada.'), findsNothing);
  });

  testWidgets('com reserva futura: o card grande aparece, sem "1 de N"', (
    tester,
  ) async {
    await _pump(tester, [_futureBooking()]);
    expect(find.byKey(const Key('home-next-booking')), findsOneWidget);
    expect(find.text('Arena Sol'), findsOneWidget);
    expect(find.textContaining('Quadra 2'), findsOneWidget);
    expect(find.byKey(const Key('home-booking-maps')), findsOneWidget);
    // Um card só: sem contador nem pontinhos.
    expect(find.byKey(const Key('home-now-counter')), findsNothing);
    expect(find.byKey(const Key('home-now-pager')), findsNothing);
  });

  testWidgets('dia do evento: o Focus é o 1º card e a reserva vem depois',
      (tester) async {
    await _pump(
      tester,
      [_futureBooking()],
      focus: const AthleteFocusHomeTarget(
        tournamentId: 't1',
        tournamentName: 'Copa Sol',
      ),
    );

    expect(find.byKey(const Key('home-focus-card-cta')), findsOneWidget);
    expect(find.text('1 de 2'), findsOneWidget);
    expect(find.textContaining('Depois: reserva'), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(const Key('home-focus-card-cta'))).dy,
      lessThan(tester.getTopLeft(find.byType(AthleteHomeShortcutsGrid)).dy),
    );

    // Desliza: a reserva é o 2º card, e no último não há "Depois".
    await tester.drag(
      find.byKey(const Key('home-now-carousel')),
      const Offset(-400, 0),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('home-next-booking')), findsOneWidget);
    expect(find.text('2 de 2'), findsOneWidget);
    expect(find.byKey(const Key('home-now-later')), findsNothing);
  });

  testWidgets('fora do dia do evento: sem card do Focus', (tester) async {
    await _pump(tester, [_futureBooking()]);
    expect(find.byKey(const Key('home-focus-card-cta')), findsNothing);
  });
}

MyBookingItem _futureBooking() {
  final d = DateTime.now().add(const Duration(days: 2));
  final key =
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  return MyBookingItem(
    id: 'b1',
    arenaName: 'Arena Sol',
    courtName: 'Quadra 2',
    dateRaw: key,
    startTime: '19:00',
    endTime: '20:00',
    rawStatus: 'confirmed',
    paymentDisplay: const MyBookingPaymentDisplay(label: 'PIX'),
  );
}
