import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/observability/analytics_service.dart';
import 'package:nexago_app/features/athlete/domain/arena_review_providers.dart';
import 'package:nexago_app/features/athlete/presentation/arena_review_page.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/agenda_pass/agenda_pass_carousel.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/arena_review/arena_review_route.dart';

import '../../../support/recording_analytics.dart';
import '../agenda/agenda_pass_test_support.dart';
import '../agenda/agenda_pendency_test_support.dart';
import '../agenda/athlete_agenda_page_test_support.dart';
import '../arena_review_test_support.dart' show FakeReviewService;
import 'agenda_review_island_test_support.dart';

/// Da ilha para a tela "Avaliar a arena" e de volta.
void main() {
  setUpAll(setUpAgendaPassTests);

  group('ida', () {
    testWidgets('a tela abre pronta, sem carregar a reserva no caminho', (
      tester,
    ) async {
      setAgendaPassSurface(tester);
      await pumpAgendaPage(tester, review: playedReview);
      await settleIsland(tester);
      await tester.tap(islandStar(5));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(ArenaReviewForm), findsOneWidget);
      expect(find.text('Carregando a reserva…'), findsNothing);
      await openFromIsland(tester);
    });

    testWidgets('a tela cresce da ilha', (tester) async {
      setAgendaPassSurface(tester);
      await pumpAgendaPage(tester, review: playedReview);
      await settleIsland(tester);
      final island = tester.getRect(islandCapsule);
      await tester.tap(islandStar(5));
      await openFromIsland(tester);

      final growth = tester.widget<ArenaReviewGrowth>(
        find.byType(ArenaReviewGrowth),
      );
      expect(growth.morphs, isTrue);
      expect(growth.origin.rating, 5);
      expect(growth.origin.island.center.dy, closeTo(island.center.dy, 1));
    });

    testWidgets('com "reduzir movimento" ela só aparece', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      setAgendaPassSurface(tester);
      await pumpAgendaPage(tester, review: playedReview);
      await settleIsland(tester);
      await tester.tap(islandStar(5));
      await openFromIsland(tester);

      final growth = tester.widget<ArenaReviewGrowth>(
        find.byType(ArenaReviewGrowth),
      );
      expect(growth.morphs, isFalse);
      expect(find.byType(ArenaReviewForm), findsOneWidget);
    });

    testWidgets('já avaliada em outro aparelho: a tela avisa', (tester) async {
      setAgendaPassSurface(tester);
      await pumpAgendaPage(
        tester,
        review: playedReview,
        overrides: [
          arenaBookingReviewStatusProvider.overrideWith(
            (ref, id) async => ArenaBookingReviewStatus.reviewed,
          ),
        ],
      );
      await settleIsland(tester);
      await tester.tap(islandStar(5));
      await openFromIsland(tester);

      expect(find.text('Você já avaliou esta reserva'), findsOneWidget);
      expect(find.byType(ArenaReviewForm), findsNothing);
    });
  });

  group('depois de enviar', () {
    testWidgets('confirma numa linha, some em 4 s e o passe sobe', (
      tester,
    ) async {
      final service = FakeReviewService();
      setAgendaPassSurface(tester);
      await pumpAgendaPage(
        tester,
        items: agendaPassFixtureItems(),
        review: playedReview,
        nextReview: otherReview,
        overrides: [arenaReviewServiceProvider.overrideWithValue(service)],
      );
      await settleIsland(tester);
      final before = tester.getTopLeft(find.byType(AgendaPassCarousel)).dy;

      await tester.tap(islandStar(5));
      await openFromIsland(tester);
      await tester.tap(find.byKey(const ValueKey('arena-review-submit')));
      await openFromIsland(tester);
      expect(service.calls.single['rating'], 5);

      await tester.binding.handlePopRoute();
      await openFromIsland(tester);
      expect(find.text('Avaliação enviada'), findsOneWidget);
      expect(find.text('+10 XP'), findsOneWidget);
      expect(
        tester.getSize(find.byKey(const ValueKey('agenda-review-sent'))).height,
        52,
      );

      await tester.pump(const Duration(seconds: 4));
      await settleIsland(tester);
      expect(find.text('Avaliação enviada'), findsNothing);
      expect(find.textContaining('Como foi jogar na'), findsNothing);
      expect(
        tester.getTopLeft(find.byType(AgendaPassCarousel)).dy,
        lessThan(before - 60),
      );
    });

    testWidgets('a próxima da fila entra quando a Agenda é montada de novo', (
      tester,
    ) async {
      setAgendaPassSurface(tester);
      await pumpAgendaPage(
        tester,
        review: agendaPendingReview,
        nextReview: otherReview,
        overrides: [
          locallyReviewedBookingsProvider.overrideWith(
            (ref) => {agendaPendingReview.bookingId},
          ),
        ],
      );
      await settleIsland(tester);
      expect(
        find.text('Como foi jogar na Arena Beach Point Zona Sul?'),
        findsOneWidget,
      );
    });
  });

  group('avisos', () {
    Future<RecordingAnalytics> pumpDismissed(WidgetTester tester) async {
      final analytics = RecordingAnalytics();
      setAgendaPassSurface(tester);
      await pumpAgendaPage(
        tester,
        review: agendaPendingReview,
        overrides: [analyticsServiceProvider.overrideWithValue(analytics)],
      );
      await settleIsland(tester);
      await tester.tap(islandDismiss);
      await settleIsland(tester);
      return analytics;
    }

    testWidgets('a dispensa só conta quando vale', (tester) async {
      final analytics = await pumpDismissed(tester);
      expect(analytics.of(#logArenaReviewPromptDismissed), isEmpty);
      await tester.pump(const Duration(seconds: 6));
      await settleIsland(tester);
      expect(analytics.of(#logArenaReviewPromptDismissed), hasLength(1));
    });

    testWidgets('desfeita, ela não conta', (tester) async {
      final analytics = await pumpDismissed(tester);
      await tester.tap(islandUndo);
      await tester.pump(const Duration(seconds: 10));
      expect(analytics.of(#logArenaReviewPromptDismissed), isEmpty);
    });

    testWidgets('o leitor de tela ouve a dispensa e acha o Desfazer', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpDismissed(tester);

      final notice = tester.getSemantics(find.text('Convite dispensado'));
      expect(notice.flagsCollection.isLiveRegion, isTrue);
      expect(find.bySemanticsLabel('Desfazer'), findsOneWidget);
      await tester.pump(const Duration(seconds: 7));
      semantics.dispose();
    });
  });
}
