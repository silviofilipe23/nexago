import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/arenas/domain/arena_club_providers.dart';
import 'package:nexago_app/features/arenas/domain/arena_club_session.dart';
import 'package:nexago_app/features/arenas/domain/arena_detail_hours_logic.dart';
import 'package:nexago_app/features/arenas/domain/arena_promotion.dart';
import 'package:nexago_app/features/arenas/domain/slots_providers.dart';
import 'package:nexago_app/features/arenas/presentation/widgets/arena_detail/arena_detail_club_strip.dart';
import 'package:nexago_app/features/arenas/presentation/widgets/arena_detail/arena_detail_intro.dart';
import 'package:nexago_app/features/arenas/presentation/widgets/arena_detail/arena_detail_promotions.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  ThemeData? theme,
  List<Override> overrides = const [],
}) {
  return tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: theme ?? AppTheme.dark,
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    ),
  );
}

ArenaPromotion _promo({String label = 'Tarde em dobro', DateTime? until}) {
  return ArenaPromotion(
    id: label,
    active: true,
    label: label,
    courtIds: const [],
    weekdays: const [2, 3, 4],
    startTime: '14:00',
    endTime: '17:00',
    discountPercent: 20,
    validUntil: until,
  );
}

ArenaClubSession _session({
  String id = 's1',
  String date = '2026-12-10',
  int confirmed = 8,
}) {
  return ArenaClubSession(
    id: id,
    clubId: 'c1',
    arenaId: 'a1',
    arenaName: 'Arena',
    clubName: 'Clubinho',
    date: date,
    startTime: '19:00',
    endTime: '21:00',
    courtIds: const ['q1'],
    courtNames: const ['Quadra 1'],
    capacity: 12,
    priceReais: 35,
    cancelWindowHours: 12,
    allowOnsitePayment: true,
    confirmedCount: confirmed,
    pendingCount: 0,
    status: 'scheduled',
    source: 'manual',
  );
}

ArenaDetailIntroHeader _header({
  double rating = 4.6,
  int reviewsCount = 24,
  double? entryPrice = 60,
  int totalCourts = 12,
  int freeCourtsToday = 4,
  ArenaOpenStatus? status = const ArenaOpenStatus(
    isOpen: true,
    label: 'Aberta agora · até 22:00',
  ),
}) {
  return ArenaDetailIntroHeader(
    name: 'Arena Teste',
    location: 'Aparecida de Goiânia, GO · 0,33 km',
    openStatus: status,
    rating: rating,
    reviewsCount: reviewsCount,
    entryPricePerHour: entryPrice,
    totalCourts: totalCourts,
    freeCourtsToday: freeCourtsToday,
  );
}

void main() {
  group('ArenaDetailIntroHeader', () {
    testWidgets('rating sits beside the name, with no metrics card', (
      tester,
    ) async {
      await _pump(tester, _header());

      expect(find.text('Arena Teste'), findsOneWidget);
      expect(find.textContaining('4,6', findRichText: true), findsOneWidget);
      expect(find.textContaining('(24)', findRichText: true), findsOneWidget);
      final nameY = tester.getCenter(find.text('Arena Teste')).dy;
      final ratingY = tester
          .getCenter(find.textContaining('4,6', findRichText: true))
          .dy;
      expect((nameY - ratingY).abs(), lessThan(8));
      expect(find.textContaining('avaliações'), findsNothing);
    });

    testWidgets('status and location share one line of text', (tester) async {
      await _pump(tester, _header());

      expect(
        find.textContaining('Aberta agora · até 22:00', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          'Aparecida de Goiânia, GO · 0,33 km',
          findRichText: true,
        ),
        findsOneWidget,
      );
    });

    testWidgets('without hours only the location shows', (tester) async {
      await _pump(tester, _header(status: null));

      expect(find.textContaining('Aberta', findRichText: true), findsNothing);
      expect(
        find.textContaining('Aparecida de Goiânia', findRichText: true),
        findsOneWidget,
      );
    });

    testWidgets('price and courts are chips that scroll sideways', (
      tester,
    ) async {
      await _pump(tester, _header());

      expect(find.textContaining('60'), findsOneWidget);
      expect(find.text('/h'), findsOneWidget);
      expect(find.text('12'), findsOneWidget);
      expect(find.text('quadras · 4 livres hoje'), findsOneWidget);
      final scroll = tester.widget<SingleChildScrollView>(
        find.descendant(
          of: find.byType(ArenaDetailIntroHeader),
          matching: find.byType(SingleChildScrollView),
        ),
      );
      expect(scroll.scrollDirection, Axis.horizontal);
    });

    testWidgets('a new arena reads "Nova" and hides empty chips', (
      tester,
    ) async {
      await _pump(
        tester,
        _header(
          rating: 0,
          reviewsCount: 0,
          entryPrice: null,
          totalCourts: 0,
          freeCourtsToday: 0,
        ),
      );

      expect(find.textContaining('Nova', findRichText: true), findsOneWidget);
      expect(find.text('/h'), findsNothing);
      expect(find.textContaining('quadra'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(ArenaDetailIntroHeader),
          matching: find.byType(SingleChildScrollView),
        ),
        findsNothing,
      );
    });
  });

  group('ArenaDetailPromotions', () {
    testWidgets('one-line strip with label, discount and schedule', (
      tester,
    ) async {
      var opened = 0;
      await _pump(
        tester,
        ArenaDetailPromotions(
          arenaId: 'a1',
          onOpenSlots: () => opened++,
          now: DateTime(2026, 11, 19),
        ),
        overrides: [
          arenaPromotionsProvider('a1').overrideWith(
            (ref) => Stream.value([
              _promo(),
              _promo(label: 'Vencida', until: DateTime(2026, 11, 1)),
            ]),
          ),
        ],
      );
      await tester.pump();

      expect(find.text('Tarde em dobro'), findsOneWidget);
      expect(find.text('−20%'), findsOneWidget);
      expect(find.text('Ter–Qui · 14h–17h'), findsOneWidget);
      expect(find.text('PROMOÇÃO'), findsNothing);
      expect(find.text('Vencida'), findsNothing);

      final height = tester
          .getSize(
            find
                .ancestor(
                  of: find.text('Tarde em dobro'),
                  matching: find.byType(InkWell),
                )
                .first,
          )
          .height;
      expect(height, lessThanOrEqualTo(48));

      await tester.tap(find.text('Tarde em dobro'));
      expect(opened, 1);
    });

    testWidgets('without a label the schedule leads', (tester) async {
      await _pump(
        tester,
        ArenaDetailPromotions(
          arenaId: 'a1',
          onOpenSlots: () {},
          now: DateTime(2026, 11, 19),
        ),
        overrides: [
          arenaPromotionsProvider(
            'a1',
          ).overrideWith((ref) => Stream.value([_promo(label: ' ')])),
        ],
      );
      await tester.pump();

      expect(find.text('Promoção'), findsOneWidget);
      expect(find.text('Ter–Qui · 14h–17h'), findsOneWidget);
    });

    testWidgets('renders nothing without promotions', (tester) async {
      await _pump(
        tester,
        ArenaDetailPromotions(arenaId: 'a1', onOpenSlots: () {}),
        overrides: [
          arenaPromotionsProvider(
            'a1',
          ).overrideWith((ref) => Stream.value(const <ArenaPromotion>[])),
        ],
      );
      await tester.pump();

      expect(find.byType(InkWell), findsNothing);
    });
  });

  group('ArenaDetailClubStrip', () {
    testWidgets('shows the next session and opens it', (tester) async {
      ArenaClubSession? opened;
      await _pump(
        tester,
        ArenaDetailClubStrip(arenaId: 'a1', onOpen: (s) => opened = s),
        overrides: [
          arenaUpcomingClubSessionsProvider('a1').overrideWith(
            (ref) => Stream.value([
              _session(),
              _session(id: 's2', date: '2026-12-17'),
            ]),
          ),
        ],
      );
      await tester.pump();

      expect(find.text('Clubinho'), findsOneWidget);
      expect(find.text('4 vagas'), findsOneWidget);
      // O real usa espaço não separável depois do "R$".
      expect(find.text('Qui 10/12 · 19h · R\$\u00a035'), findsOneWidget);
      expect(find.textContaining('17/12'), findsNothing);

      await tester.tap(find.text('Clubinho'));
      expect(opened?.id, 's1');
    });

    testWidgets('a full list still opens, reading "Lista cheia"', (
      tester,
    ) async {
      ArenaClubSession? opened;
      await _pump(
        tester,
        ArenaDetailClubStrip(arenaId: 'a1', onOpen: (s) => opened = s),
        overrides: [
          arenaUpcomingClubSessionsProvider(
            'a1',
          ).overrideWith((ref) => Stream.value([_session(confirmed: 12)])),
        ],
      );
      await tester.pump();

      expect(find.text('Lista cheia'), findsOneWidget);
      await tester.tap(find.text('Lista cheia'));
      expect(opened?.id, 's1');
    });

    testWidgets('renders nothing without upcoming sessions', (tester) async {
      await _pump(
        tester,
        ArenaDetailClubStrip(arenaId: 'a1', onOpen: (_) {}),
        overrides: [
          arenaUpcomingClubSessionsProvider(
            'a1',
          ).overrideWith((ref) => Stream.value(const <ArenaClubSession>[])),
        ],
      );
      await tester.pump();

      expect(find.text('Clubinho'), findsNothing);
    });
  });
}
