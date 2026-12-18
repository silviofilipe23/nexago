import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/arenas/domain/my_booking_item.dart';
import 'package:nexago_app/features/arenas/domain/my_booking_payment.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_providers.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/athlete_home/athlete_home_booking_hero.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/athlete_home/athlete_home_now_hero.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/booking_details/booking_details_team_providers.dart';

// Quarta-feira, 21/10/2026; a reserva é amanhã.
final _now = DateTime(2026, 10, 21, 10);

MyBookingItem _booking(String status) => MyBookingItem(
      id: 'b1',
      arenaName: 'Arena Sol',
      courtName: 'Quadra 3',
      dateRaw: '2026-10-22',
      startTime: '07:00',
      endTime: '08:30',
      rawStatus: status,
      amountReais: 120,
      paymentDisplay: const MyBookingPaymentDisplay(label: 'PIX'),
    );

Future<List<String>> _pump(
  WidgetTester tester,
  String status, {
  BookingDetailsTeamState? team,
  bool story = false,
  String? counter,
}) async {
  final taps = <String>[];
  tester.view.physicalSize = const Size(390, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        athleteProfileProvider.overrideWith((ref) => Stream.value(null)),
        bookingDetailsTeamProvider.overrideWith(
          (ref, id) async =>
              team ??
              const BookingDetailsTeamState(
                members: [],
                confirmedCount: 0,
                totalSlots: 0,
              ),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(20),
            child: AthleteHomeBookingHero(
              booking: _booking(status),
              now: _now,
              counterLabel: counter,
              onDetailsTap: () => taps.add('details'),
              onStoryTap: story ? () => taps.add('story') : null,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
  return taps;
}

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  testWidgets('confirmada com vaga: Convidar + Como chegar, jogadores na linha',
      (tester) async {
    await _pump(
      tester,
      'CONFIRMED',
      team: const BookingDetailsTeamState(
        members: [],
        confirmedCount: 2,
        totalSlots: 4,
      ),
      counter: '2 de 3',
    );
    expect(find.text('Amanhã · 07:00–08:30'), findsOneWidget);
    expect(find.text('Arena Sol'), findsOneWidget);
    expect(find.textContaining('Confirmada'), findsOneWidget);
    expect(find.text('Quadra 3 · 2 de 4 jogadores'), findsOneWidget);
    expect(find.byKey(const Key('home-booking-invite')), findsOneWidget);
    expect(find.byKey(const Key('home-booking-maps')), findsOneWidget);
    expect(find.text('2 de 3'), findsOneWidget);
  });

  testWidgets('confirmada e cheia: Como chegar + Postar no story', (
    tester,
  ) async {
    final taps = await _pump(tester, 'CONFIRMED', story: true);
    expect(find.byKey(const Key('home-booking-invite')), findsNothing);
    await tester.tap(find.byKey(const Key('home-next-booking-story')));
    expect(taps, ['story']);
  });

  testWidgets('pagamento pendente: "Pagar R\$ 120" abre os detalhes', (
    tester,
  ) async {
    final taps = await _pump(tester, 'PENDING_PAYMENT');
    expect(find.text('Pagamento pendente'), findsOneWidget);
    final pay = find.byKey(const Key('home-booking-pay'));
    expect(
      find.descendant(of: pay, matching: find.textContaining('Pagar')),
      findsOneWidget,
    );
    await tester.tap(pay);
    expect(taps, ['details']);
  });

  testWidgets('check-in aberto: chip verde e "Fazer check-in"', (
    tester,
  ) async {
    final taps = await _pump(tester, 'CHECKIN_OPEN');
    expect(find.text('Check-in aberto'), findsOneWidget);
    expect(find.textContaining('Leve um documento'), findsOneWidget);
    await tester.tap(find.byKey(const Key('home-booking-checkin')));
    expect(taps, ['details']);
  });

  testWidgets('pagar na arena: Como chegar em destaque + Detalhes', (
    tester,
  ) async {
    final taps = await _pump(tester, 'PAY_AT_ARENA');
    expect(find.text('Pagar na arena'), findsOneWidget);
    await tester.tap(find.byKey(const Key('home-booking-details')));
    expect(taps, ['details']);
  });

  testWidgets('o toque no card abre os detalhes', (tester) async {
    final taps = await _pump(tester, 'CONFIRMED');
    await tester.tap(find.text('Arena Sol'));
    expect(taps, ['details']);
  });

  BoxDecoration chipDecoration(WidgetTester tester) {
    final chip = find.byType(AthleteHomeNowChip);
    final box = tester.widget<Container>(
      find.descendant(of: chip, matching: find.byType(Container)).first,
    );
    return box.decoration! as BoxDecoration;
  }

  testWidgets(
      'chip escuro tem contorno claro e fundo sólido, não some em '
      'foto escura', (tester) async {
    await _pump(tester, 'CONFIRMED');
    final deco = chipDecoration(tester);
    expect(deco.color, kNowChipDark);
    expect(deco.color!.a, greaterThan(0.85));
    expect(deco.border, isNotNull);
    expect(deco.boxShadow, isNotEmpty);
    // O grafite do fundo fica visivelmente acima do preto da foto.
    expect(
      deco.color!.computeLuminance(),
      greaterThan(const Color(0xFF050505).computeLuminance() * 2),
    );
  });

  testWidgets('chip colorido (check-in) fica sem contorno', (tester) async {
    await _pump(tester, 'CHECKIN_OPEN');
    final deco = chipDecoration(tester);
    expect(deco.color, isNot(kNowChipDark));
    expect(deco.border, isNull);
  });
}
