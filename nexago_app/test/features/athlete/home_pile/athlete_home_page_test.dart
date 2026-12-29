import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/layout/nexa_breakpoints.dart';
import 'package:nexago_app/features/athlete/domain/athlete_shell_providers.dart';
import 'package:nexago_app/features/athlete/domain/home_pile/home_pile_providers.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/athlete_home/athlete_home_tour.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_all_clear.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_card_frame.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_error.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_shelf.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_skeleton.dart';
import 'package:nexago_app/features/home_banners/application/home_banners_providers.dart';
import 'package:nexago_app/features/home_banners/domain/home_banner.dart';
import 'package:nexago_app/features/home_banners/domain/home_banner_logic.dart';

import 'athlete_home_page_test_support.dart';
import 'home_pile_shelf_test_support.dart';
import 'home_pile_sources_test_support.dart';
import 'home_pile_test_support.dart';

const _scrim = Key('home-shelf-scrim');
const _peek = Key('home-shelf-peek');
const _row = Key('home-shelf-row');
const _counter = ValueKey('home-pile-counter');

Finder _card(String id) => find.byKey(ValueKey('home-pile-card-$id'));

HomePileCardFrame _frameOf(WidgetTester tester, String id) => tester.widget(
  find.descendant(of: _card(id), matching: find.byType(HomePileCardFrame)),
);

/// A página com os cartões já pousados: eles chegam um a um.
Future<ProviderContainer> _pumpSettled(
  WidgetTester tester, {
  required PileSources sources,
  ShelfScenario? shelf,
  List<Override> overrides = const [],
}) async {
  final container = await pumpHomePage(
    tester,
    sources: sources,
    shelf: shelf,
    overrides: overrides,
  );
  await pumpHomeMotion(tester);
  return container;
}

Future<void> _openShelf(WidgetTester tester) async {
  await tester.tap(find.byKey(_peek));
  await pumpHomeMotion(tester);
  expect(find.byKey(_scrim), findsOneWidget);
}

/// O voltar do sistema. Devolve se alguém da página o segurou.
Future<bool> _systemBack(WidgetTester tester) async {
  final exits = <MethodCall>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'SystemNavigator.pop') exits.add(call);
    return null;
  });
  await tester.binding.handlePopRoute();
  await pumpHomeMotion(tester);
  messenger.setMockMethodCallHandler(SystemChannels.platform, null);
  return exits.isEmpty;
}

void main() {
  setUpAll(setUpShelfTests);

  group('fases', () {
    testWidgets('carregando: esqueleto, com topo e doca no lugar', (
      tester,
    ) async {
      setShelfSurface(tester);
      await pumpHomePage(tester, sources: homeLoading());

      expect(find.byType(HomePileSkeleton), findsOneWidget);
      expect(find.text('Oi, Caio'), findsOneWidget);
      expect(find.text('Reservar').hitTestable(), findsOneWidget);
    });

    testWidgets('sem conexão: erro em português e tentar de novo', (
      tester,
    ) async {
      setShelfSurface(tester);
      var answers = false;
      await _pumpSettled(
        tester,
        sources: PileSources(
          openBookings: () => answers
              ? Stream.value([pileBooking()])
              : Stream.error(StateError('sem rede')),
        ),
      );

      expect(find.byType(HomePileError), findsOneWidget);
      expect(find.textContaining('Bad state'), findsNothing);

      answers = true;
      await tester.tap(find.text('Tentar de novo'));
      await pumpHomeData(tester);
      await pumpHomeMotion(tester);
      expect(find.byType(HomePileError), findsNothing);
      expect(find.text('Como chegar').hitTestable(), findsOneWidget);
    });

    testWidgets('dia comum: seis cartões, a reserva na frente', (tester) async {
      setShelfSurface(tester);
      await _pumpSettled(tester, sources: homeCommonDay());

      expect(find.text('1 de 6'), findsWidgets);
      expect(_frameOf(tester, 'booking:b1').isFront, isTrue);
      expect(find.text('Como chegar').hitTestable(), findsOneWidget);
      expect(find.byKey(_scrim), findsNothing);
    });

    testWidgets('conta nova: os primeiros passos', (tester) async {
      setShelfSurface(tester);
      await _pumpSettled(tester, sources: homeNewAccount());

      expect(_frameOf(tester, 'first:reserve').isFront, isTrue);
      expect(find.text('Ver quadras').hitTestable(), findsOneWidget);
    });

    testWidgets('tudo em dia: a prateleira sobe sozinha, sem véu', (
      tester,
    ) async {
      setShelfSurface(tester);
      await _pumpSettled(
        tester,
        sources: homeAllClear(),
        shelf: ShelfScenario.full(),
      );
      await pumpHomeMotion(tester);

      expect(find.text('Tudo em dia').hitTestable(), findsOneWidget);
      expect(find.byKey(_row).hitTestable(), findsOneWidget);
      expect(find.byKey(_scrim), findsNothing);
    });

    testWidgets('tudo em dia sem nada na prateleira: só o recado', (
      tester,
    ) async {
      setShelfSurface(tester);
      await _pumpSettled(
        tester,
        sources: homeAllClear(),
        shelf: ShelfScenario(),
        overrides: [
          homeBannerSlotProvider.overrideWithValue(
            const HomeBannerSlot(HomeBannerFormat.carousel, []),
          ),
        ],
      );
      await pumpHomeMotion(tester);

      expect(find.text('Tudo em dia'), findsOneWidget);
      expect(find.byKey(_row), findsNothing);
    });
  });

  testWidgets('o último cartão termina de sair antes de "Tudo em dia"', (
    tester,
  ) async {
    setShelfSurface(tester);
    await _pumpSettled(
      tester,
      sources: PileSources(bookings: Stream.value([pileBooking()])),
    );
    await tester.tap(find.text('Já vi'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 32));

    expect(_card('booking:b1'), findsOneWidget);
    expect(find.byType(HomePileAllClear), findsNothing);

    await pumpHomeMotion(tester, 3000);
    expect(_card('booking:b1'), findsNothing);
    expect(find.text('Tudo em dia'), findsOneWidget);
  });

  testWidgets('arrastar a reserva é "Já vi"', (tester) async {
    setShelfSurface(tester);
    final common = await _pumpSettled(tester, sources: homeCommonDay());
    await tester.drag(_card('booking:b1'), const Offset(300, 0));
    await pumpHomeMotion(tester);
    expect(common.read(homePileProvider).cards, hasLength(5));
  });

  testWidgets('arrastar o Focus é "Depois": vai para trás e não some', (
    tester,
  ) async {
    setShelfSurface(tester);
    final event = await _pumpSettled(tester, sources: homeTournament());
    await tester.drag(_card('focus:t1'), const Offset(300, 0));
    await pumpHomeMotion(tester);
    final cards = event.read(homePileProvider).cards;
    expect(cards, hasLength(3));
    expect(cards.last.id, 'focus:t1');
  });

  group('retoque na aba Início', () {
    testWidgets('fecha a prateleira', (tester) async {
      setShelfSurface(tester);
      await _pumpSettled(
        tester,
        sources: homeCommonDay(),
        shelf: ShelfScenario.full(),
      );
      await _openShelf(tester);

      await tester.tap(find.text('Início'));
      await pumpHomeMotion(tester);
      expect(find.byKey(_scrim), findsNothing);
      expect(find.text('Como chegar').hitTestable(), findsOneWidget);
    });

    testWidgets('fecha o leque', (tester) async {
      setShelfSurface(tester);
      await _pumpSettled(tester, sources: homeCommonDay());
      await tester.tap(find.byKey(_counter).hitTestable());
      await pumpHomeMotion(tester);
      expect(_frameOf(tester, 'booking:b1').isFanned, isTrue);

      await tester.tap(find.text('Início'));
      await pumpHomeMotion(tester);
      expect(_frameOf(tester, 'booking:b1').isFanned, isFalse);
    });
  });

  testWidgets('abrir a prateleira fecha o leque', (tester) async {
    setShelfSurface(tester);
    await _pumpSettled(
      tester,
      sources: homeCommonDay(),
      shelf: ShelfScenario.full(),
    );
    await tester.tap(find.byKey(_counter).hitTestable());
    await pumpHomeMotion(tester);

    await _openShelf(tester);
    expect(_frameOf(tester, 'booking:b1').isFanned, isFalse);
  });

  testWidgets('voltar do sistema fecha a prateleira; em outra aba, não '
      'segura', (tester) async {
    setShelfSurface(tester);
    final container = await _pumpSettled(
      tester,
      sources: homeCommonDay(),
      shelf: ShelfScenario.full(),
    );
    await _openShelf(tester);
    final tab = container.read(athleteShellTabIndexProvider.notifier);

    tab.state = 1;
    await pumpHomeMotion(tester);
    expect(await _systemBack(tester), isFalse);

    tab.state = athleteShellHomeTabIndex;
    await pumpHomeMotion(tester);
    expect(find.byKey(_scrim), findsOneWidget);
    expect(await _systemBack(tester), isTrue);
    expect(find.byKey(_scrim), findsNothing);
  });

  testWidgets('a barra de abas: rolar a prateleira não encolhe, e voltar à '
      'Início a expande', (tester) async {
    setShelfSurface(tester);
    final container = await _pumpSettled(
      tester,
      sources: homeCommonDay(),
      shelf: ShelfScenario.full(),
    );
    final bar = container
        .read(athleteShellScrollRegistryProvider)
        .tabBarCollapse;
    await _openShelf(tester);
    await tester.drag(find.byKey(_row), const Offset(-300, 0));
    await pumpHomeMotion(tester);
    expect(bar.progress, 0);

    final tab = container.read(athleteShellTabIndexProvider.notifier);
    tab.state = 1;
    await tester.pump();
    bar.handleScrollNotification(
      ScrollUpdateNotification(
        metrics: FixedScrollMetrics(
          minScrollExtent: 0,
          maxScrollExtent: 900,
          pixels: 300,
          viewportDimension: 700,
          axisDirection: AxisDirection.down,
          devicePixelRatio: 1,
        ),
        context: tester.element(find.text('outra aba')),
        scrollDelta: 90,
      ),
    );
    await tester.pump();
    expect(bar.progress, 1);

    tab.state = athleteShellHomeTabIndex;
    await tester.pump();
    expect(bar.progress, 0);
  });

  testWidgets('o alvo do tour é o cartão inteiro do Focus', (tester) async {
    setShelfSurface(tester);
    await _pumpSettled(tester, sources: homeTournament());
    await pumpHomeMotion(tester);

    final target = AthleteHomeTourAnchor.rectOf(AthleteHomeTourTarget.focus);
    final card = tester.getRect(
      find.descendant(
        of: _card('focus:t1'),
        matching: find.byType(HomePileCardFrame),
      ),
    );
    expect(target, isNotNull);
    expect(target!.top, moreOrLessEquals(card.top, epsilon: 1));
    expect(target.bottom, moreOrLessEquals(card.bottom, epsilon: 1));
    expect(target.width, moreOrLessEquals(card.width, epsilon: 1));
  });

  testWidgets('sem Focus na frente, o tour não tem alvo', (tester) async {
    setShelfSurface(tester);
    await _pumpSettled(tester, sources: homeCommonDay());
    expect(AthleteHomeTourAnchor.rectOf(AthleteHomeTourTarget.focus), isNull);
  });

  testWidgets('tablet: a pilha fica na coluna de leitura, centrada', (
    tester,
  ) async {
    setShelfSurface(tester, size: const Size(1180, 1180));
    await _pumpSettled(
      tester,
      sources: homeCommonDay(),
      shelf: ShelfScenario.full(),
    );

    final card = tester.getRect(_card('booking:b1'));
    final column = tester.getRect(find.byType(HomePileShelf));
    expect(card.width, lessThanOrEqualTo(NexaBreakpoints.readableContentWidth));
    expect(card.center.dx, moreOrLessEquals(column.center.dx, epsilon: 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('celular deitado: a prateleira vai para o lado e o botão do '
      'cartão continua ao alcance', (tester) async {
    setShelfSurface(tester, size: const Size(844, 390));
    const insets = FakeViewPadding(top: 20);
    tester.view.padding = insets;
    tester.view.viewPadding = insets;
    await _pumpSettled(
      tester,
      sources: homeCommonDay(),
      shelf: ShelfScenario.full(),
    );

    expect(find.text('Como chegar').hitTestable(), findsOneWidget);
    final card = tester.getRect(_card('booking:b1'));
    expect(
      tester.getTopLeft(find.byKey(_peek)).dx,
      greaterThanOrEqualTo(card.right),
    );
  });
}
