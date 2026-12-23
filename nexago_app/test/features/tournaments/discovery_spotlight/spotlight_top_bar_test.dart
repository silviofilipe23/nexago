import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/domain/discovery_spotlight_models.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/discovery_spotlight/spotlight_top_bar.dart';

void main() {
  // Com a fonte de teste todo glifo é quadrado e os rótulos nunca cabem.
  setUpAll(() async {
    final sora = FontLoader('Sora')
      ..addFont(rootBundle.load('assets/fonts/Sora/Sora-Variable.ttf'));
    await sora.load();
  });

  late TextEditingController controller;
  late FocusNode focus;
  late List<String> calls;

  setUp(() {
    controller = TextEditingController();
    focus = FocusNode();
    calls = [];
  });

  tearDown(() {
    controller.dispose();
    focus.dispose();
  });

  Future<void> pumpBar(
    WidgetTester tester, {
    bool searching = false,
    int activeFilterCount = 0,
    bool filtersEnabled = true,
    bool solid = false,
    bool onPhoto = true,
    ThemeData? theme,
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme ?? AppTheme.dark,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: Align(
            alignment: Alignment.topCenter,
            child: SpotlightTopBar(
              segment: DiscoveryListSegment.all,
              onSegmentChanged: (s) => calls.add('segment:${s.name}'),
              onBack: () => calls.add('back'),
              searching: searching,
              searchController: controller,
              searchFocus: focus,
              onOpenSearch: () => calls.add('search'),
              onCloseSearch: () => calls.add('cancel'),
              onOpenFilters: filtersEnabled ? () => calls.add('filters') : null,
              suggestions: const ['Vôlei de praia', 'Arena Jardim'],
              onSuggestionTap: (s) => calls.add('suggestion:$s'),
              activeFilterCount: activeFilterCount,
              solid: solid,
              onPhoto: onPhoto,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('cada controle chama o seu callback', (tester) async {
    await pumpBar(tester);

    await tester.tap(find.bySemanticsLabel('Voltar'));
    await tester.tap(find.text('Torneios'));
    await tester.tap(find.text('Ligas'));
    await tester.tap(find.bySemanticsLabel('Buscar'));
    await tester.tap(find.bySemanticsLabel('Filtros'));

    expect(calls, [
      'back',
      'segment:tournaments',
      'segment:leagues',
      'search',
      'filters',
    ]);
  });

  for (final width in [360.0, 375.0, 390.0]) {
    testWidgets('em ${width.toInt()} os três recortes aparecem inteiros', (
      tester,
    ) async {
      // 11/12: o que o AppTextScaler faz com o rótulo de 12.
      await pumpBar(tester, size: Size(width, 800), textScale: 11 / 12);

      final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
      expect(scroll.position.maxScrollExtent, 0);
    });
  }

  testWidgets('selo mostra e anuncia quantos filtros estão ativos', (
    tester,
  ) async {
    await pumpBar(tester, activeFilterCount: 2);

    expect(find.text('2'), findsOneWidget);
    expect(find.bySemanticsLabel('Filtros, 2 ativos'), findsOneWidget);
  });

  testWidgets('filtros não respondem enquanto não há dados', (tester) async {
    await pumpBar(tester, filtersEnabled: false);

    await tester.tap(find.bySemanticsLabel('Filtros'));

    expect(calls, isEmpty);
  });

  testWidgets('leitor de tela aciona voltar, buscar e filtros', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpBar(tester);

    for (final label in ['Voltar', 'Buscar', 'Filtros']) {
      tester.semantics.tap(find.semantics.byLabel(label));
      await tester.pump();
    }

    expect(calls, ['back', 'search', 'filters']);
    semantics.dispose();
  });

  testWidgets('segmento selecionado é anunciado', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpBar(tester);

    expect(
      tester.getSemantics(find.bySemanticsLabel('Tudo')),
      isSemantics(isButton: true, isSelected: true, hasTapAction: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Ligas')),
      isSemantics(isButton: true, isSelected: false),
    );
    semantics.dispose();
  });

  testWidgets('busca: campo, sugestões, limpar e cancelar', (tester) async {
    await pumpBar(tester, searching: true);

    expect(find.text('Torneios'), findsNothing);
    expect(find.byTooltip('Limpar texto'), findsNothing);

    await tester.enterText(find.byType(TextField), 'jardim');
    await tester.pump();
    await tester.tap(find.byTooltip('Limpar texto'));
    await tester.pump();
    expect(controller.text, isEmpty);

    await tester.tap(find.text('Arena Jardim'));
    await tester.tap(find.text('Cancelar'));
    expect(calls, ['suggestion:Arena Jardim', 'cancel']);
  });

  testWidgets('a altura real bate com a que a página reserva', (tester) async {
    double barHeight() => tester.getSize(find.byType(SpotlightTopBar)).height;

    await pumpBar(tester);
    expect(barHeight(), closeTo(SpotlightTopBar.contentHeight, 1));

    await pumpBar(tester, searching: true);
    expect(
      barHeight(),
      closeTo(
        SpotlightTopBar.contentHeight + SpotlightTopBar.suggestionsHeight,
        1,
      ),
    );
  });

  for (final searching in [false, true]) {
    for (final light in [false, true]) {
      testWidgets(
        'cabe em 320 com texto 1,3x (busca $searching, claro $light)',
        (tester) async {
          await pumpBar(
            tester,
            searching: searching,
            theme: light ? AppTheme.light : AppTheme.dark,
            onPhoto: !light,
            solid: light,
            activeFilterCount: 3,
            size: const Size(320, 568),
            textScale: 1.3,
          );

          expect(tester.takeException(), isNull);
          if (searching) return;
          // Os botões ficam inteiros na tela; quem cede é o segmentado.
          final filters = tester.getRect(find.byIcon(Icons.tune_rounded));
          expect(filters.right, lessThanOrEqualTo(320));
          await tester.ensureVisible(find.text('Ligas'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Ligas'));
          expect(calls, ['segment:leagues']);
        },
      );
    }
  }
}
