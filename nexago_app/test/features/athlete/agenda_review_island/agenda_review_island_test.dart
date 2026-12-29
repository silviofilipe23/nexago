import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/arena_review.dart';
import 'package:nexago_app/features/athlete/domain/arena_review_providers.dart';
import 'package:nexago_app/features/athlete/domain/athlete_shell_providers.dart';
import 'package:nexago_app/features/athlete/presentation/arena_review_page.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/agenda_pass/agenda_pass_carousel.dart';

import '../agenda/agenda_pass_test_support.dart';
import '../agenda/agenda_pendency_test_support.dart';
import '../agenda/athlete_agenda_page_test_support.dart';
import 'agenda_review_island_test_support.dart';

void main() {
  setUpAll(setUpAgendaPassTests);

  group('convite', () {
    testWidgets('fica no lugar da pílula, com a reserva e as cinco estrelas', (
      tester,
    ) async {
      setAgendaPassSurface(tester);
      await pumpAgendaPage(
        tester,
        items: agendaPassFixtureItems(),
        review: agendaPendingReview,
      );
      await settleIsland(tester);

      expect(find.text('Precisa de você'), findsNothing);
      expect(
        find.text('Como foi jogar na\nArena\u00a0Litoral?'),
        findsOneWidget,
      );
      expect(find.text('HÁ 3 DIAS'), findsOneWidget);
      expect(find.text('Quadra 1'), findsOneWidget);
      expect(find.text('09:00 – 10:00'), findsOneWidget);
      for (var star = 1; star <= 5; star++) {
        final size = tester.getSize(islandStar(star));
        expect(size.width, greaterThanOrEqualTo(44));
        expect(size.height, greaterThanOrEqualTo(44));
      }
    });

    testWidgets('com pendências, fica embaixo da pílula e o passe cede', (
      tester,
    ) async {
      setAgendaPassSurface(tester);
      await pumpAgendaPage(
        tester,
        items: agendaPassFixtureItems(),
        pendencies: agendaThreePendencies,
        review: agendaPendingReview,
      );
      await settleIsland(tester);

      final pill = tester.getRect(
        find.byKey(const Key('agenda-pendency-stack')),
      );
      final island = tester.getRect(islandCapsule);
      final deck = tester.getRect(find.byType(AgendaPassCarousel));
      expect(island.top, greaterThan(pill.bottom));
      expect(island.height, 80);
      expect(deck.top, greaterThan(island.bottom));
      expect(tester.takeException(), isNull);
    });

    testWidgets('sem reserva para avaliar, não ocupa lugar', (tester) async {
      setAgendaPassSurface(tester);
      await pumpAgendaPage(tester, items: agendaPassFixtureItems());
      await settleIsland(tester);
      expect(islandCapsule, findsNothing);
    });

    testWidgets('leitor de tela: pergunta, notas e "Agora não"', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      setAgendaPassSurface(tester);
      await pumpAgendaPage(tester, review: agendaPendingReview);
      await settleIsland(tester);

      expect(
        find.bySemanticsLabel(
          'Como foi jogar na Arena Litoral? Há 3 dias, Quadra 1, '
          '09:00 – 10:00',
        ),
        findsOneWidget,
      );
      expect(
        tester.getSemantics(islandStar(4)),
        matchesSemantics(
          label: 'Dar nota 4 de 5',
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
          hasTapAction: true,
        ),
      );
      expect(find.bySemanticsLabel('Agora não'), findsOneWidget);
      semantics.dispose();
    });
  });

  group('nota', () {
    testWidgets('tocar na estrela abre a avaliação com ela marcada', (
      tester,
    ) async {
      setAgendaPassSurface(tester);
      await pumpAgendaPage(
        tester,
        items: agendaPassFixtureItems(),
        review: agendaPendingReview,
      );
      await settleIsland(tester);
      await tester.tap(islandStar(4));
      await openFromIsland(tester);

      final page = tester.widget<ArenaReviewPage>(find.byType(ArenaReviewPage));
      expect(page.bookingId, 'reserva-09');
      expect(page.initialRating, 4);
    });

    testWidgets('deslizar acende com o dedo e soltar fixa', (tester) async {
      final haptics = hapticsOf(tester);
      setAgendaPassSurface(tester);
      await pumpAgendaPage(tester, review: agendaPendingReview);
      await settleIsland(tester);

      final finger = await tester.startGesture(tester.getCenter(islandStar(1)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Péssimo'), findsOneWidget);
      expect(find.text('Solte para avaliar'), findsOneWidget);
      for (final star in [2, 3, 4]) {
        await finger.moveTo(tester.getCenter(islandStar(star)));
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Bom'), findsOneWidget);
      expect(find.byType(ArenaReviewPage), findsNothing);
      expect(
        haptics,
        List.filled(4, 'HapticFeedbackType.selectionClick'),
        reason: 'uma vibração leve por estrela cruzada',
      );

      await finger.up();
      expect(haptics.last, 'HapticFeedbackType.mediumImpact');
      await openFromIsland(tester);
      final page = tester.widget<ArenaReviewPage>(find.byType(ArenaReviewPage));
      expect(page.initialRating, 4);
    });

    testWidgets('soltar fora da faixa desiste', (tester) async {
      setAgendaPassSurface(tester);
      await pumpAgendaPage(tester, review: agendaPendingReview);
      await settleIsland(tester);

      final start = tester.getCenter(islandStar(2));
      final finger = await tester.startGesture(start);
      await finger.moveTo(tester.getCenter(islandStar(3)));
      await finger.moveTo(
        tester.getCenter(islandStar(3)) + const Offset(0, 120),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Solte para avaliar'), findsNothing);
      await finger.up();
      await openFromIsland(tester);

      expect(find.byType(ArenaReviewPage), findsNothing);
      expect(find.textContaining('Como foi jogar na'), findsOneWidget);
    });

    testWidgets('puxar para baixo a partir das estrelas atualiza a agenda, '
        'não dá nota', (tester) async {
      setAgendaPassSurface(tester);
      await pumpAgendaPage(tester, review: agendaPendingReview);
      await settleIsland(tester);

      await tester.dragFrom(
        tester.getCenter(islandStar(3)),
        const Offset(0, 260),
      );
      await tester.pump();
      expect(find.byType(RefreshProgressIndicator), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));
      expect(find.byType(ArenaReviewPage), findsNothing);
      expect(find.textContaining('Como foi jogar na'), findsOneWidget);
    });

    testWidgets('voltar sem enviar devolve o convite sem nota', (tester) async {
      setAgendaPassSurface(tester);
      await pumpAgendaPage(tester, review: agendaPendingReview);
      await settleIsland(tester);
      await tester.tap(islandStar(2));
      await openFromIsland(tester);
      await tester.binding.handlePopRoute();
      await openFromIsland(tester);

      expect(find.byType(ArenaReviewPage), findsNothing);
      expect(find.textContaining('Como foi jogar na'), findsOneWidget);
      expect(find.text('Ruim'), findsNothing);
    });
  });

  group('"Agora não"', () {
    Future<FakeReviewPromptStore> pumpInvite(
      WidgetTester tester, {
      PendingArenaReview? nextReview,
    }) async {
      final store = FakeReviewPromptStore();
      setAgendaPassSurface(tester);
      await pumpAgendaPage(
        tester,
        items: agendaPassFixtureItems(),
        review: agendaPendingReview,
        nextReview: nextReview,
        overrides: [arenaReviewPromptStoreProvider.overrideWithValue(store)],
      );
      await settleIsland(tester);
      return store;
    }

    testWidgets('X avisa, Desfazer devolve e nada é gravado', (tester) async {
      final store = await pumpInvite(tester);
      await tester.tap(islandDismiss);
      await settleIsland(tester);

      expect(find.text('Convite dispensado'), findsOneWidget);
      expect(
        find.text('Dá para avaliar no detalhe da reserva'),
        findsOneWidget,
      );
      expect(find.textContaining('Como foi jogar na'), findsNothing);

      await tester.tap(islandUndo);
      await settleIsland(tester);
      expect(find.textContaining('Como foi jogar na'), findsOneWidget);
      await tester.pump(const Duration(seconds: 10));
      expect(store.ids, isEmpty);
    });

    testWidgets('passados os 6 segundos, grava e a próxima não entra', (
      tester,
    ) async {
      final store = await pumpInvite(tester, nextReview: otherReview);
      await tester.tap(islandDismiss);
      await tester.pump(const Duration(seconds: 5));
      expect(store.ids, isEmpty);
      await tester.pump(const Duration(seconds: 2));
      await settleIsland(tester);

      expect(store.ids, {'reserva-09'});
      expect(find.text('Convite dispensado'), findsNothing);
      expect(find.textContaining('Como foi jogar na'), findsNothing);
      expect(islandCapsule, findsNothing);
    });

    for (final (name, move) in const [
      ('para a direita', Offset(140, 0)),
      ('para a esquerda', Offset(-140, 0)),
      ('para cima', Offset(0, -80)),
    ]) {
      testWidgets('deslizar $name a partir da foto dispensa', (tester) async {
        await pumpInvite(tester);
        final photo = tester.getTopLeft(islandCapsule) + const Offset(50, 40);
        await tester.dragFrom(photo, move);
        await settleIsland(tester);
        expect(find.text('Convite dispensado'), findsOneWidget);
      });
    }

    testWidgets('um empurrão curto volta ao lugar', (tester) async {
      await pumpInvite(tester);
      final rest = tester.getTopLeft(islandCapsule);
      await tester.timedDragFrom(
        rest + const Offset(50, 40),
        const Offset(50, 0),
        const Duration(milliseconds: 600),
      );
      await settleIsland(tester);
      expect(find.text('Convite dispensado'), findsNothing);
      expect(find.textContaining('Como foi jogar na'), findsOneWidget);
    });

    testWidgets('trocar de aba antes dos 6 segundos já vale', (tester) async {
      final store = FakeReviewPromptStore();
      setAgendaPassSurface(tester);
      final container = await pumpAgendaPage(
        tester,
        review: agendaPendingReview,
        overrides: [arenaReviewPromptStoreProvider.overrideWithValue(store)],
      );
      final tab = container.read(athleteShellTabIndexProvider.notifier);
      tab.state = athleteShellAgendaTabIndex;
      await settleIsland(tester);
      await tester.tap(islandDismiss);
      await tester.pump();
      tab.state = 0;
      await tester.pump();
      await tester.pump();
      expect(store.ids, {'reserva-09'});
      await settleIsland(tester);
    });

    testWidgets('fechar a Agenda antes dos 6 segundos também', (tester) async {
      final store = await pumpInvite(tester);
      await tester.tap(islandDismiss);
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(store.ids, {'reserva-09'});
      expect(tester.takeException(), isNull);
    });
  });

  group('cabe', () {
    for (final fit in agendaFitScenarios) {
      for (final pendencies in [false, true]) {
        testWidgets(
          '${fit.size} × ${fit.scale}${pendencies ? ' com pendências' : ''}',
          (tester) async {
            setAgendaFitScenario(tester, fit);
            await pumpAgendaPage(
              tester,
              items: agendaPassFixtureItems(),
              pendencies: pendencies ? agendaThreePendencies : const [],
              review: otherReview,
            );
            await settleIsland(tester);
            expect(tester.takeException(), isNull);

            final capsule = tester.getRect(islandCapsule);
            expect(
              tester.getRect(islandStar(5)).right,
              lessThanOrEqualTo(capsule.right),
            );
            final question = tester.getRect(
              find.textContaining('Como foi jogar na'),
            );
            expect(
              question.bottom,
              lessThanOrEqualTo(tester.getRect(islandStar(1)).top + 10),
            );

            await tester.tap(islandDismiss);
            await settleIsland(tester);
            expect(tester.takeException(), isNull);
            await tester.pump(const Duration(seconds: 7));
          },
        );
      }
    }
  });
}
