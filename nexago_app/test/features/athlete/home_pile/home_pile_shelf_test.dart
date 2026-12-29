import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/athlete_shell_providers.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_shelf.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_shelf_data.dart';
import 'package:nexago_app/features/athlete_plus/presentation/widgets/athlete_plus_waitlist_card.dart';

import 'home_pile_shelf_test_support.dart';

Finder _tab(HomePileShelfTab tab) =>
    find.byKey(Key('home-shelf-tab-${tab.name}'));
final Finder _peek = find.byKey(const Key('home-shelf-peek'));
final Finder _toggle = find.byKey(const Key('home-shelf-toggle'));
final Finder _row = find.byKey(const Key('home-shelf-row'));

bool _isSelected(WidgetTester tester, HomePileShelfTab tab) =>
    tester.getSemantics(_tab(tab)).flagsCollection.isSelected.toBoolOrNull() ??
    false;

Future<HomePileShelfController> _pumpOpen(
  WidgetTester tester,
  ShelfScenario scenario, {
  bool hideNews = false,
}) async {
  setShelfSurface(tester);
  final controller = await pumpShelf(tester, scenario, hideNews: hideNews);
  controller.open();
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  setUpAll(setUpShelfTests);
  setUp(resetAthletePlusCardShownLog);

  group('conteúdo', () {
    testWidgets('nada para mostrar: some, e o véu não prende a página', (
      tester,
    ) async {
      setShelfSurface(tester);
      final controller = await pumpShelf(tester, ShelfScenario());
      controller.open();
      await tester.pumpAndSettle();

      expect(_peek, findsNothing);
      expect(find.byKey(const Key('home-shortcut-reserve')), findsOneWidget);
      expect(controller.progress.value, 0);
      expect(find.byKey(const Key('home-shelf-scrim')), findsNothing);
    });

    testWidgets('só aparecem as abas com conteúdo', (tester) async {
      await _pumpOpen(
        tester,
        ShelfScenario(
          tournaments: [shelfTournament('a')],
          posts: [shelfPost('p')],
        ),
      );

      expect(_tab(HomePileShelfTab.live), findsNothing);
      expect(_tab(HomePileShelfTab.tournaments), findsOneWidget);
      expect(_tab(HomePileShelfTab.forYou), findsNothing);
      expect(_tab(HomePileShelfTab.read), findsOneWidget);
    });

    testWidgets('recolhida não monta cartão nem conta novidade ou nexaGO+', (
      tester,
    ) async {
      setShelfSurface(tester);
      final scenario = ShelfScenario(news: [shelfNews('n1')], showsPlus: true);
      await pumpShelf(tester, scenario);
      await tester.pumpAndSettle();

      expect(_row, findsNothing);
      expect(scenario.news.calls, isEmpty);
      expect(scenario.analytics.calls, isEmpty);
    });

    testWidgets('puxar e desistir não conta nada como visto', (tester) async {
      setShelfSurface(tester);
      final scenario = ShelfScenario(news: [shelfNews('n1')], showsPlus: true);
      final controller = await pumpShelf(tester, scenario);
      final finger = await tester.startGesture(tester.getCenter(_peek));
      await finger.moveBy(const Offset(0, -30));
      await finger.moveBy(const Offset(0, -60));
      await tester.pump();
      expect(controller.progress.value, greaterThan(0));
      await tester.pump(const Duration(milliseconds: 300));
      await finger.up();
      await tester.pumpAndSettle();

      expect(controller.progress.value, 0);
      expect(scenario.news.calls, isEmpty);
      expect(scenario.analytics.calls, isEmpty);
    });

    testWidgets('torneios falharam: diz e tenta de novo', (tester) async {
      var attempts = 0;
      await _pumpOpen(
        tester,
        ShelfScenario(
          tournamentStream: () {
            attempts++;
            return attempts == 1
                ? Stream.error(Exception('sem rede'))
                : Stream.value([shelfTournament('a')]);
          },
          leagueStream: () => attempts > 1
              ? Stream.value(const [])
              : Stream.error(Exception('sem rede')),
        ),
      );
      expect(
        find.text('Não foi possível carregar torneios e ligas.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Tentar de novo'));
      await tester.pumpAndSettle();
      expect(attempts, 2);
      expect(find.text('Open de Verão'), findsWidgets);
    });

    testWidgets('torneios carregando seguram a aba com o esqueleto', (
      tester,
    ) async {
      final pending = StreamController<Never>();
      addTearDown(pending.close);
      await _pumpOpen(
        tester,
        ShelfScenario(tournamentStream: () => pending.stream),
      );
      expect(_tab(HomePileShelfTab.tournaments), findsOneWidget);
      expect(
        find.bySemanticsLabel('Carregando torneios e ligas'),
        findsWidgets,
      );
    });
  });

  group('novidades', () {
    testWidgets('hideNews esconde a novidade e, sem mais nada, a aba', (
      tester,
    ) async {
      final scenario = ShelfScenario(
        tournaments: [shelfTournament('a')],
        news: [shelfNews('n1')],
      );
      await _pumpOpen(tester, scenario, hideNews: true);

      expect(_tab(HomePileShelfTab.forYou), findsNothing);
      expect(find.byKey(const Key('home-news-card-n1')), findsNothing);
      expect(scenario.news.calls, isEmpty);
    });

    testWidgets('aberta conta como vista; o X dispensa e tira da fileira', (
      tester,
    ) async {
      final scenario = ShelfScenario(
        tournaments: [shelfTournament('a')],
        news: [shelfNews('n1')],
      );
      await _pumpOpen(tester, scenario);
      await tester.tap(_tab(HomePileShelfTab.forYou));
      await tester.pumpAndSettle();
      expect(scenario.news.calls, ['n1:seen']);

      await tester.tap(find.byKey(const Key('home-news-dismiss-n1')));
      await tester.pumpAndSettle();
      expect(scenario.news.calls, ['n1:seen', 'n1:dismissed']);
      expect(_tab(HomePileShelfTab.forYou), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('passar por ela a caminho de outra aba não conta', (
      tester,
    ) async {
      final scenario = ShelfScenario(
        tournaments: [for (final id in 'abcd'.split('')) shelfTournament(id)],
        news: [shelfNews('n1')],
        posts: [shelfPost('p1'), shelfPost('p2'), shelfPost('p3')],
      );
      await _pumpOpen(tester, scenario);
      await tester.tap(_tab(HomePileShelfTab.read));
      await tester.pumpAndSettle();

      expect(scenario.news.calls, isEmpty);
    });

    testWidgets('tocar grava o toque e leva ao destino', (tester) async {
      final scenario = ShelfScenario(news: [shelfNews('n1')]);
      await _pumpOpen(tester, scenario);
      await tester.tap(find.byKey(const Key('home-news-card-n1')));
      await tester.pumpAndSettle();
      expect(scenario.news.calls, ['n1:seen', 'n1:clicked']);
      expect(find.text('friendlyMatchHub'), findsOneWidget);
    });
  });

  testWidgets('nexaGO+ registra "exibido" uma vez, ao abrir', (tester) async {
    final scenario = ShelfScenario(showsPlus: true);
    final controller = await _pumpOpen(tester, scenario);
    controller.close();
    await tester.pumpAndSettle();
    controller.open();
    await tester.pumpAndSettle();

    expect(scenario.analytics.of(#logAthletePlusCardShown), hasLength(1));
  });

  group('folha', () {
    testWidgets('tocar na linha abre, a seta fecha', (tester) async {
      setShelfSurface(tester);
      final controller = await pumpShelf(tester, ShelfScenario.full());
      await tester.tap(_peek);
      await tester.pumpAndSettle();
      expect(controller.progress.value, 1);

      await tester.tap(_toggle);
      await tester.pumpAndSettle();
      expect(controller.progress.value, 0);

      await tester.tap(_toggle);
      await tester.pumpAndSettle();
      expect(controller.progress.value, 1);
    });

    testWidgets('acompanha o dedo ponto a ponto e encaixa', (tester) async {
      setShelfSurface(tester);
      final controller = await pumpShelf(tester, ShelfScenario.full());
      final top = tester.getTopLeft(_peek).dy;
      final finger = await tester.startGesture(tester.getCenter(_peek));
      await finger.moveBy(const Offset(0, -40));
      await tester.pump();
      final caught = tester.getTopLeft(_peek).dy;
      await finger.moveBy(const Offset(0, -100));
      await tester.pump();
      expect(tester.getTopLeft(_peek).dy, closeTo(caught - 100, 0.5));

      // Parado antes de soltar: decide a posição, ainda abaixo da metade.
      await tester.pump(const Duration(milliseconds: 300));
      await finger.up();
      await tester.pumpAndSettle();
      expect(controller.progress.value, 0);
      expect(tester.getTopLeft(_peek).dy, top);
    });

    testWidgets('peteleco para cima abre; para baixo, pelos cartões, fecha', (
      tester,
    ) async {
      setShelfSurface(tester);
      final controller = await pumpShelf(tester, ShelfScenario.full());
      await tester.fling(_peek, const Offset(0, -60), 1200);
      await tester.pumpAndSettle();
      expect(controller.progress.value, 1);

      await tester.fling(_row, const Offset(0, 60), 1200);
      await tester.pumpAndSettle();
      expect(controller.progress.value, 0);
    });

    testWidgets('deslizar para o lado move os cartões, não a folha', (
      tester,
    ) async {
      final controller = await _pumpOpen(tester, ShelfScenario.full());
      await tester.drag(_row, const Offset(-260, 12));
      await tester.pump();
      expect(controller.progress.value, 1);
      await tester.pumpAndSettle();

      // Encaixa no começo do segundo cartão.
      final scroll = tester.state<ScrollableState>(
        find.descendant(of: _row, matching: find.byType(Scrollable)),
      );
      expect(scroll.position.pixels, closeTo(246, 0.5));
    });

    testWidgets('fora da folha o toque chega à pilha; aberta, volta para ela', (
      tester,
    ) async {
      setShelfSurface(tester);
      var pileTaps = 0;
      final controller = await pumpShelf(
        tester,
        ShelfScenario.full(),
        onPileTap: () => pileTaps++,
      );
      await tester.tapAt(const Offset(195, 200));
      expect(pileTaps, 1);

      controller.open();
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Voltar para a pilha'), findsOneWidget);
      await tester.tapAt(const Offset(195, 200));
      await tester.pumpAndSettle();
      expect((pileTaps, controller.progress.value), (1, 0));
    });

    testWidgets('recolhida ocupa só o que promete à página', (tester) async {
      setShelfSurface(tester);
      await pumpShelf(tester, ShelfScenario.full());
      final context = tester.element(find.byType(HomePileShelf));
      final resting = HomePileShelfMetrics.restingExtentOf(
        context,
        clearance: shelfTabBarHeight,
        hasShelf: true,
      );
      expect(tester.getTopLeft(_peek).dy, closeTo(844 - resting, 1));
      // As medidas do desenho: a folha recolhida começa em 598.
      expect(844 - resting, greaterThanOrEqualTo(598));
    });

    testWidgets('reduzir movimento: abre num quadro', (tester) async {
      setShelfSurface(tester, reducesMotion: true);
      final controller = await pumpShelf(tester, ShelfScenario.full());
      await tester.tap(_peek);
      expect(controller.progress.value, 1);
    });
  });

  group('voltar do sistema', () {
    testWidgets('fecha a prateleira aberta em vez de sair', (tester) async {
      final controller = await _pumpOpen(tester, ShelfScenario.full());
      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.pumpAndSettle();
      expect(controller.progress.value, 0);
    });

    testWidgets('em outra aba do app não mexe nela', (tester) async {
      final controller = await _pumpOpen(tester, ShelfScenario.full());
      final container = ProviderScope.containerOf(
        tester.element(find.byType(HomePileShelf)),
      );
      container.read(athleteShellTabIndexProvider.notifier).state = 1;
      await tester.pump();
      final scope = tester.widget<PopScope<Object?>>(
        find.descendant(
          of: find.byType(HomePileShelf),
          matching: find.byWidgetPredicate((w) => w is PopScope),
        ),
      );
      expect(scope.canPop, isTrue);
      expect(controller.isOpen.value, isTrue);
    });
  });

  group('abas', () {
    testWidgets('tocar leva ao grupo; deslizar troca a aba', (tester) async {
      await _pumpOpen(tester, ShelfScenario.full());
      expect(_isSelected(tester, HomePileShelfTab.live), isTrue);

      await tester.tap(_tab(HomePileShelfTab.read));
      await tester.pumpAndSettle();
      expect(_isSelected(tester, HomePileShelfTab.read), isTrue);
      expect(find.byKey(const Key('home-blog-p1')), findsOneWidget);

      await tester.drag(_row, const Offset(700, 0));
      await tester.pumpAndSettle();
      expect(_isSelected(tester, HomePileShelfTab.read), isFalse);
      expect(_isSelected(tester, HomePileShelfTab.forYou), isTrue);
    });
  });

  group('destinos', () {
    testWidgets('torneio', (tester) async {
      await _pumpOpen(
        tester,
        ShelfScenario(tournaments: [shelfTournament('open')]),
      );
      await tester.tap(find.bySemanticsLabel(RegExp('^Open de Verão,')));
      await tester.pumpAndSettle();
      expect(find.text('tournamentDetail open'), findsOneWidget);
    });

    testWidgets('mais torneios', (tester) async {
      await _pumpOpen(
        tester,
        ShelfScenario(tournaments: [shelfTournament('open')]),
      );
      await tester.tap(find.bySemanticsLabel('Mais torneios'));
      await tester.pumpAndSettle();
      expect(find.text('tournamentDiscoveryList'), findsOneWidget);
    });

    testWidgets('partida seguida', (tester) async {
      await _pumpOpen(
        tester,
        ShelfScenario(matches: {'m1': shelfMatchCard('m1')}),
      );
      await tester.tap(find.byKey(const Key('athlete-home-followed-m1')));
      await tester.pumpAndSettle();
      expect(find.text('athleteMatchDetail m1'), findsOneWidget);
    });
  });

  group('não estoura', () {
    for (final brightness in Brightness.values) {
      for (final (size, scale) in const [
        (Size(320, 568), 1.0),
        (Size(320, 568), 1.3),
        (Size(320, 568), 2.0),
        (Size(390, 844), 1.3),
        (Size(844, 390), 1.0),
        (Size(1024, 1366), 1.0),
      ]) {
        testWidgets('${brightness.name} $size fonte $scale', (tester) async {
          setShelfSurface(tester, size: size, textScale: scale);
          final controller = await pumpShelf(
            tester,
            ShelfScenario.full(),
            brightness: brightness,
          );
          expect(tester.takeException(), isNull);
          controller.open();
          await tester.pumpAndSettle();
          for (final tab in HomePileShelfTab.values) {
            await tester.tap(_tab(tab));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }
        });
      }
    }
  });
}
