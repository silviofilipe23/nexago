import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/ui/app_status_views.dart';
import 'package:nexago_app/features/arenas/domain/arena_search_providers.dart';

import 'favorite_arenas_test_support.dart';

void main() {
  setUpAll(setUpFavoriteArenasTests);

  group('pilha', () {
    testWidgets('seis favoritas chegam fechadas, na ordem', (tester) async {
      useFavoriteArenasScreen(tester);
      final page = FavoriteArenasHarness(tester);
      await page.open();

      expect(page.pile.openId, isNull);
      expect(find.text('6 arenas'), findsOneWidget);
      for (var i = 1; i < sixArenas.length; i++) {
        expect(
          page.topOf(sixArenas[i].id) - page.topOf(sixArenas[i - 1].id),
          closeTo(92, 0.5),
        );
      }
      expect(find.text('Ver arena'), findsNothing);
      expect(page.handle, findsNothing);
    });

    testWidgets('toque abre, toque em outra troca, puxador fecha', (
      tester,
    ) async {
      useFavoriteArenasScreen(tester);
      final haptics = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            haptics.add(call.arguments);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );
      final page = FavoriteArenasHarness(tester);
      await page.open();

      await page.tapStrip('clube-do-sol');
      expect(page.pile.openId, 'clube-do-sol');
      expect(page.topOf('clube-do-sol'), closeTo(114, 0.5));
      expect(page.topOf('beira-lago'), closeTo(530, 0.5));
      expect(find.text('Ver arena'), findsOneWidget);
      expect(find.text('Reservar'), findsNothing);
      expect(haptics, ['HapticFeedbackType.selectionClick']);

      await page.tapStrip('praia-61');
      expect(page.pile.openId, 'praia-61');
      expect(page.topOf('praia-61'), closeTo(114, 0.5));
      expect(page.topOf('clube-do-sol'), greaterThan(500));

      await page.tap(page.handle);
      expect(page.pile.openId, isNull);
      expect(page.topOf('beira-lago'), closeTo(160, 0.5));
      expect(page.opened, isEmpty);
    });

    testWidgets('arrastar para baixo e tocar no fundo também fecham', (
      tester,
    ) async {
      useFavoriteArenasScreen(tester);
      final page = FavoriteArenasHarness(tester);
      await page.open();

      await page.tapStrip('areia-norte');
      await tester.dragFrom(const Offset(195, 300), const Offset(0, 160));
      await page.settle();
      expect(page.pile.openId, isNull);

      await page.tapStrip('areia-norte');
      await tester.tapAt(const Offset(6, 300));
      await page.settle();
      expect(page.pile.openId, isNull);
      expect(page.opened, isEmpty);
    });

    testWidgets('puxar a faixa para cima abre', (tester) async {
      useFavoriteArenasScreen(tester);
      final page = FavoriteArenasHarness(tester);
      await page.open();
      await tester.dragFrom(
        tester.getTopLeft(page.card('praia-61')) + const Offset(120, 40),
        const Offset(0, -140),
      );
      await page.settle();
      expect(page.pile.openId, 'praia-61');
    });

    testWidgets('com o cartão aberto, a foto e o botão abrem o perfil', (
      tester,
    ) async {
      useFavoriteArenasScreen(tester);
      final page = FavoriteArenasHarness(tester);
      await page.open();
      await page.tapStrip('clube-do-sol');
      await tester.tapAt(const Offset(260, 300));
      await page.settle();
      expect(page.opened, hasLength(1));

      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await page.settle();
      await page.tap(find.text('Ver arena'));
      expect(page.opened.map((uri) => uri.path), [
        '/arena/clube-do-sol',
        '/arena/clube-do-sol',
      ]);
    });

    testWidgets('uma favorita só fica aberta, sem puxador', (tester) async {
      useFavoriteArenasScreen(tester);
      final page = FavoriteArenasHarness(tester);
      await page.open(arenas: [sixArenas.first]);
      expect(find.text('1 arena'), findsOneWidget);
      expect(find.text('Ver arena'), findsOneWidget);
      expect(page.handle, findsNothing);

      // Nem o fundo nem o arraste fecham.
      await tester.tapAt(const Offset(6, 300));
      await tester.dragFrom(const Offset(195, 300), const Offset(0, 200));
      await page.settle();
      expect(page.topOf('beira-lago'), closeTo(114, 0.5));
      expect(find.text('Ver arena'), findsOneWidget);

      await page.tap(find.byKey(const Key('favorite-arenas-search-slot')));
      expect(find.text('busca de arenas'), findsOneWidget);
    });

    testWidgets('reduzir movimento troca no mesmo quadro', (tester) async {
      useFavoriteArenasScreen(tester);
      final page = FavoriteArenasHarness(tester);
      await page.open(reduceMotion: true);
      await tester.tapAt(
        tester.getTopLeft(page.card('clube-do-sol')) + const Offset(120, 34),
      );
      await tester.pump();
      expect(page.topOf('clube-do-sol'), closeTo(114, 0.5));
    });
  });

  group('doze favoritas', () {
    double scrollOffset(WidgetTester tester) => tester
        .widget<SingleChildScrollView>(
          find.byKey(const Key('favorite-arenas-scroll')),
        )
        .controller!
        .offset;

    testWidgets('rola até a última e abre só no toque', (tester) async {
      useFavoriteArenasScreen(tester);
      final page = FavoriteArenasHarness(tester);
      await page.open(arenas: twelveArenas);

      await tester.dragFrom(const Offset(195, 700), const Offset(0, -1500));
      await page.settle();
      expect(page.pile.openId, isNull);
      expect(scrollOffset(tester), greaterThan(500));
      final last = twelveArenas.last.id;
      expect(tester.getBottomLeft(page.card(last)).dy, closeTo(810, 1));

      // Abrir rolado: na tela o cartão sobe de onde estava, sem pulo.
      final before = page.topOf(last);
      await tester.tapAt(
        tester.getTopLeft(page.card(last)) + const Offset(120, 34),
      );
      await tester.pump();
      expect(scrollOffset(tester), 0);
      expect(page.topOf(last), closeTo(before, 12));
      await page.settle();
      expect(page.topOf(last), closeTo(114, 0.5));

      // E fechar devolve a faixa à vista.
      await page.tap(page.handle);
      expect(page.pile.openId, isNull);
      expect(tester.getBottomLeft(page.card(last)).dy, closeTo(810, 1));
    });

    testWidgets('aberta, puxar além do topo recolhe', (tester) async {
      useFavoriteArenasScreen(tester);
      final page = FavoriteArenasHarness(tester);
      await page.open(arenas: twelveArenas);
      await page.tapStrip('areia-norte');
      await tester.dragFrom(const Offset(195, 300), const Offset(0, 260));
      await page.settle();
      expect(page.pile.openId, isNull);
    });
  });

  group('vinda da busca', () {
    testWidgets('abre a primeira arena com vaga', (tester) async {
      useFavoriteArenasScreen(tester);
      final page = FavoriteArenasHarness(tester);
      await page.open(
        filters: tonightAt19(),
        results: () async => [
          testResult(sixArenas[0], null),
          testResult(sixArenas[1], '20:00'),
          testResult(sixArenas[2], '19:00'),
        ],
      );
      expect(page.pile.openId, 'areia-norte');
      expect(find.text('Hoje, 19h'), findsOneWidget);
      expect(find.text('próximo\nhorário'), findsOneWidget);

      await page.tap(page.reserve('areia-norte'));
      expect(page.opened.single.path, '/arena/areia-norte/horarios');
    });

    testWidgets('horário que chega depois não troca a escolha do atleta', (
      tester,
    ) async {
      useFavoriteArenasScreen(tester);
      final results = Completer<List<ArenaSearchResult>>();
      final page = FavoriteArenasHarness(tester);
      await page.open(filters: tonightAt19(), results: () => results.future);
      expect(page.pile.openId, isNull);
      expect(find.text('Sem vaga'), findsNothing);

      await page.tapStrip('praia-61');
      results.complete(sceneResults());
      await page.settle();
      expect(page.pile.openId, 'praia-61');
      expect(find.text('Sem vaga nesse dia'), findsOneWidget);
    });

    testWidgets('horário que chega depois abre se ninguém mexeu', (
      tester,
    ) async {
      useFavoriteArenasScreen(tester);
      final results = Completer<List<ArenaSearchResult>>();
      final page = FavoriteArenasHarness(tester);
      await page.open(filters: tonightAt19(), results: () => results.future);
      results.complete(sceneResults());
      await page.settle();
      expect(page.pile.openId, 'beira-lago');
    });

    testWidgets('sem vaga não oferece reservar', (tester) async {
      useFavoriteArenasScreen(tester);
      final page = FavoriteArenasHarness(tester);
      await page.open(filters: tonightAt19());
      await page.tapStrip('praia-61');
      expect(find.text('Sem vaga nesse dia'), findsOneWidget);
      expect(find.text('Ver arena'), findsOneWidget);
      expect(find.text('Reservar'), findsNothing);
    });
  });

  group('remover', () {
    testWidgets('tira o cartão, avisa e desfaz', (tester) async {
      useFavoriteArenasScreen(tester);
      final page = FavoriteArenasHarness(tester);
      await page.open();
      await page.tapStrip('clube-do-sol');
      await page.tap(page.heart('clube-do-sol'));

      expect(page.service.calls, [
        (arenaId: 'clube-do-sol', isFavorite: true),
      ]);
      expect(page.card('clube-do-sol'), findsNothing);
      expect(page.pile.openId, isNull);
      expect(find.text('5 arenas'), findsOneWidget);
      expect(find.text('Removida das favoritas'), findsOneWidget);
      // A pilha sobe para o aviso não cobrir o último cartão.
      expect(
        tester.getBottomLeft(page.card(greenTintArenaId)).dy,
        lessThanOrEqualTo(
          tester.getTopLeft(find.text('Removida das favoritas')).dy,
        ),
      );

      await page.tap(find.text('Desfazer'));
      expect(page.service.calls.last, (
        arenaId: 'clube-do-sol',
        isFavorite: false,
      ));
      expect(find.text('6 arenas'), findsOneWidget);
      expect(page.pile.openId, 'clube-do-sol');
      expect(page.topOf('clube-do-sol'), closeTo(114, 0.5));
      expect(find.text('Removida das favoritas'), findsNothing);
    });

    testWidgets('o aviso dura cinco segundos e a pilha volta a descer', (
      tester,
    ) async {
      useFavoriteArenasScreen(tester);
      final page = FavoriteArenasHarness(tester);
      await page.open();
      await page.tapStrip('clube-do-sol');
      await page.tap(page.heart('clube-do-sol'));
      await page.settle(3000);
      expect(find.text('Removida das favoritas'), findsOneWidget);
      await page.settle(3000);
      expect(find.text('Removida das favoritas'), findsNothing);
      expect(
        tester.getBottomLeft(page.card(greenTintArenaId)).dy,
        closeTo(810, 4),
      );
    });

    testWidgets('falha na gravação devolve o cartão', (tester) async {
      useFavoriteArenasScreen(tester);
      final page = FavoriteArenasHarness(tester);
      await page.open();
      page.service.fails = true;
      await page.tapStrip('clube-do-sol');
      await page.tap(page.heart('clube-do-sol'));
      expect(page.card('clube-do-sol'), findsOneWidget);
      expect(find.text('6 arenas'), findsOneWidget);
      expect(
        find.text('Não foi possível atualizar favoritos agora.'),
        findsOneWidget,
      );
      expect(find.text('Desfazer'), findsNothing);
    });

    testWidgets('desfazer funciona depois de voltar', (tester) async {
      useFavoriteArenasScreen(tester);
      final page = FavoriteArenasHarness(tester);
      await page.open();
      await page.tapStrip('clube-do-sol');
      await page.tap(page.heart('clube-do-sol'));
      await page.tap(find.byKey(const Key('favorite-arenas-back')));
      expect(find.text('busca de arenas'), findsOneWidget);
      await page.tap(find.text('Desfazer'));
      expect(page.service.calls.last.isFavorite, isFalse);
    });

    testWidgets('remover a única leva ao vazio', (tester) async {
      useFavoriteArenasScreen(tester);
      final page = FavoriteArenasHarness(tester);
      await page.open(arenas: [sixArenas.first]);
      await page.tap(page.heart('beira-lago'));
      expect(find.text('Nenhuma arena favorita'), findsOneWidget);
    });

    testWidgets('sem login não chama o serviço', (tester) async {
      useFavoriteArenasScreen(tester);
      final page = FavoriteArenasHarness(tester);
      await page.open(signedIn: false);
      await page.tapStrip('clube-do-sol');
      await page.tap(page.heart('clube-do-sol'));
      expect(page.service.calls, isEmpty);
      expect(page.card('clube-do-sol'), findsOneWidget);
      expect(find.text('Faça login para favoritar arenas.'), findsOneWidget);
    });
  });

  testWidgets('vazio leva para a busca', (tester) async {
    useFavoriteArenasScreen(tester);
    final page = FavoriteArenasHarness(tester);
    await page.open(arenas: const []);
    expect(find.text('Nenhuma arena favorita'), findsOneWidget);
    expect(
      find.text('Toque no coração de uma arena e o cartão dela vem para cá'),
      findsOneWidget,
    );
    await page.tap(find.text('Buscar arenas'));
    expect(find.text('busca de arenas'), findsOneWidget);
  });

  testWidgets('carregando e erro mantêm cabeçalho e avisos do app', (
    tester,
  ) async {
    useFavoriteArenasScreen(tester);
    await FavoriteArenasHarness(tester).open(state: const AsyncValue.loading());
    expect(find.byType(AppLoadingView), findsOneWidget);
    expect(find.text('Arenas favoritas'), findsOneWidget);
  });

  testWidgets('erro mostra a mensagem', (tester) async {
    useFavoriteArenasScreen(tester);
    await FavoriteArenasHarness(tester).open(
      state: AsyncValue.error(Exception('sem rede'), StackTrace.empty),
    );
    expect(find.byType(AppErrorView), findsOneWidget);
    expect(find.text('sem rede'), findsOneWidget);
    expect(find.text('Arenas favoritas'), findsOneWidget);
  });

  testWidgets('leitor de tela: ações, estados e alvos', (tester) async {
    useFavoriteArenasScreen(tester);
    final handle = tester.ensureSemantics();
    final page = FavoriteArenasHarness(tester);
    await page.open(filters: tonightAt19());

    expect(find.bySemanticsLabel('Voltar'), findsOneWidget);
    expect(find.bySemanticsLabel('Recolher'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Remover Arena Beira Lago das favoritas'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Reservar Arena Beira Lago às 19:00'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp('^Abrir cartão de Praia 61, sem vaga')),
      findsOneWidget,
    );
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });

  // Estouro vira erro de teste sozinho; aqui basta passar pelos estados.
  for (final (name, size, scale) in [
    ('tela de 320 com fonte normal', const Size(320, 568), 1.0),
    ('fonte do sistema a 200%', const Size(390, 844), 2.0),
    ('tela de 320 com fonte a 200%', const Size(320, 568), 2.0),
    ('deitado', const Size(844, 390), 1.0),
    ('tablet', const Size(1024, 1366), 1.0),
  ]) {
    testWidgets('sem estouro: $name', (tester) async {
      useFavoriteArenasScreen(tester, size: size, textScale: scale);
      final long = testArena(
        'longa',
        'Centro Esportivo Areia Dourada Águas Claras',
        place: 'Aparecida de Goiânia, GO',
        sports: ['Beach tennis', 'Vôlei de praia', 'Futevôlei', 'Padel'],
        rating: 4.8,
        reviews: 1320,
        price: 1250,
      );
      for (final arenas in [
        [long, ...twelveArenas],
        [long],
        <Never>[],
      ]) {
        for (final filters in [null, tonightAt19()]) {
          final page = FavoriteArenasHarness(tester);
          await page.open(
            arenas: arenas,
            filters: filters,
            results: () async => [
              testResult(long, '19:00'),
              ...sceneResults(),
            ],
          );
          if (arenas.length > 1 && filters == null) {
            await page.tapStrip('longa');
          }
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        }
      }
    });
  }
}
