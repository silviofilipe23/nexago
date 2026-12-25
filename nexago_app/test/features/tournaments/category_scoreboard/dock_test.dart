import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_dock.dart';

import 'sheet_test_support.dart';
import 'sheet_view_fixtures.dart';

void main() {
  setUpAll(loadScoreboardFonts);

  late List<String> calls;
  setUp(() => calls = []);

  Widget dock({
    List<String> labels = const ['Partidas', 'Grupos', 'Chave'],
    String? filterLabel = 'Filtrar',
    String selected = ScoreboardFilterIds.all,
    Brightness brightness = Brightness.dark,
  }) => scoreboardApp(
    Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: ScoreboardDock(
          tabs: [
            for (final (index, label) in labels.indexed)
              ScoreboardDockTab(
                label: label,
                isSelected: index == 0,
                onTap: () => calls.add('visão $label'),
              ),
          ],
          filterLabel: filterLabel,
          isFiltered: selected != ScoreboardFilterIds.all,
          filters: filterChips(selected),
          onSelectFilter: (id) => calls.add('filtro $id'),
        ),
      ),
    ),
    brightness: brightness,
    reduceMotion: true,
  );

  testWidgets('tocar numa visão chama a dela', (tester) async {
    useScreen(tester);
    await tester.pumpWidget(dock());

    await tester.tap(find.text('Grupos'));

    expect(calls, ['visão Grupos']);
  });

  testWidgets('o filtro troca a doca pelas opções e o X desfaz', (
    tester,
  ) async {
    useScreen(tester);
    await tester.pumpWidget(dock());

    await tester.tap(find.text('Filtrar'));
    await tester.pumpAndSettle();

    expect(find.text('Partidas'), findsNothing);
    expect(find.text('Meus jogos'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Fechar o filtro'));
    await tester.pumpAndSettle();

    expect(find.text('Partidas'), findsOneWidget);
    expect(find.text('Meus jogos'), findsNothing);
    expect(calls, isEmpty);
  });

  testWidgets('escolher uma opção avisa o id e fecha', (tester) async {
    useScreen(tester);
    await tester.pumpWidget(dock());
    await tester.tap(find.text('Filtrar'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Meus jogos'));
    await tester.pumpAndSettle();

    expect(calls, ['filtro ${ScoreboardFilterIds.mine}']);
    expect(find.text('Partidas'), findsOneWidget);
  });

  testWidgets('ao abrir, a opção ativa lá do fim já aparece', (tester) async {
    useScreen(tester);
    await tester.pumpWidget(
      dock(filterLabel: 'Final', selected: 'phase:Final'),
    );

    await tester.tap(find.text('Final'));
    await tester.pumpAndSettle();

    final close = tester.getRect(find.bySemanticsLabel('Fechar o filtro'));
    final option = tester.getRect(find.text('Final'));
    expect(option.left, greaterThan(12));
    expect(option.right, lessThan(close.left));
  });

  testWidgets('não desfoca o fundo, que é sempre liso', (tester) async {
    useScreen(tester);
    await tester.pumpWidget(dock());

    expect(find.byType(BackdropFilter), findsNothing);
  });

  testWidgets('sem rótulo de filtro não há botão de filtro', (tester) async {
    useScreen(tester);
    await tester.pumpWidget(dock(filterLabel: null));

    expect(find.text('Filtrar'), findsNothing);
    expect(tester.getSize(find.byType(ScoreboardDockGlass)).width, 366);
  });

  testWidgets('os alvos de toque têm ao menos 44 de lado', (tester) async {
    useScreen(tester, width: 320);
    await tester.pumpWidget(dock());
    final handle = tester.ensureSemantics();

    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await tester.tap(find.text('Filtrar'));
    await tester.pumpAndSettle();
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    handle.dispose();
  });

  for (final labels in const [
    ['Partidas'],
    ['Tabela', 'Partidas'],
    ['Partidas', 'Fases', 'Chave'],
  ]) {
    for (final width in [320.0, 390.0, 720.0]) {
      testWidgets('cabe com $labels em $width, letra grande e filtro longo', (
        tester,
      ) async {
        useScreen(tester, width: width, textScale: 2);
        await tester.pumpWidget(
          dock(
            labels: labels,
            filterLabel: 'Quartas de final',
            selected: ScoreboardFilterIds.mine,
            brightness: Brightness.light,
          ),
        );

        expect(tester.takeException(), isNull);
        expect(tester.getSize(find.byType(ScoreboardDock)).height, 56);
        for (final label in labels) {
          expect(find.text(label), findsOneWidget);
        }
      });
    }
  }
}
