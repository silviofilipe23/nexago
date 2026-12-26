import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/duel/prediction_duel_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_queue_frame.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_queue_sheet.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_palette.dart';

import '../ranking/ranking_test_support.dart';
import 'queue_fixtures.dart';

void main() {
  setUpAll(loadRankingFonts);

  late ValueNotifier<PredictionDuelQueueList> list;
  late List<String> games;
  late List<String> categories;

  final sheet = find.byType(DuelQueueFrame);

  /// Se a folha ainda era a rota da frente quando o jogo foi pedido.
  late bool sheetWasInFront;

  Future<void> open(
    WidgetTester tester,
    PredictionDuelQueueList value, {
    Size size = kRankingPhone,
    double textScale = 1,
  }) async {
    list = ValueNotifier(value);
    addTearDown(list.dispose);
    games = [];
    categories = [];
    await pumpRanking(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showDuelQueueSheet(
            context,
            list: list,
            onCategory: categories.add,
            onGame: (id) {
              games.add(id);
              sheetWasInFront = !(ModalRoute.of(context)!.isCurrent);
            },
          ),
          child: const Text('abrir'),
        ),
      ),
      size: size,
    );
    // A folha sobe no Navigator: a escala precisa vir da janela.
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pump();
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
  }

  Color? buttonColor(WidgetTester tester, String label) =>
      (tester
                  .widget<Container>(
                    find
                        .ancestor(
                          of: find.text(label),
                          matching: find.byType(Container),
                        )
                        .first,
                  )
                  .decoration!
              as BoxDecoration)
          .color;

  testWidgets('mostra título, horários e etiquetas', (tester) async {
    await open(tester, missingQueue());
    expect(find.text('Faltam 2 de 4'), findsOneWidget);
    for (final time in ['15:40', '16:20', '17:00']) {
      expect(
        find.text('Previsto $time', findRichText: true),
        findsOneWidget,
        reason: time,
      );
    }
    expect(find.text('Palpitado'), findsNWidgets(2));
    expect(find.text('Falta'), findsOneWidget);
    expect(find.text('Falta, vale 4'), findsOneWidget);
  });

  testWidgets('o lado do palpite pesa mais que o outro', (tester) async {
    await open(tester, missingQueue());
    FontWeight? weight(String name) =>
        tester.widget<Text>(find.text(name)).style?.fontWeight;
    expect(weight('Tati e Mel'), FontWeight.w700);
    expect(weight('Sol e Vivi'), FontWeight.w500);
    expect(weight('Lu e Pri'), weight('Nina e Carol'));
  });

  testWidgets('tocar num jogo fecha a folha e só depois vai a ele', (
    tester,
  ) async {
    await open(tester, missingQueue());
    await tester.tap(find.text('Caio e Juca'));
    await tester.pumpAndSettle();
    expect(games, ['g3']);
    expect(sheetWasInFront, isFalse);
    expect(sheet, findsNothing);
  });

  testWidgets('dois toques seguidos pedem o jogo uma vez só', (tester) async {
    await open(tester, missingQueue());
    await tester.tap(find.text('Caio e Juca'));
    await tester.tap(find.text('Lu e Pri'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(games, ['g3']);
    expect(find.text('abrir'), findsOneWidget);
  });

  testWidgets('a ação laranja leva ao primeiro que falta', (tester) async {
    await open(tester, missingQueue());
    expect(buttonColor(tester, 'Dar os 2 que faltam'), RankingPalette.action);
    await tester.tap(find.text('Dar os 2 que faltam'));
    await tester.pumpAndSettle();
    expect(games, ['g2']);
    expect(sheet, findsNothing);
  });

  testWidgets('em dia, "Voltar ao palco" é claro e só fecha', (tester) async {
    await open(tester, doneQueue());
    expect(buttonColor(tester, 'Voltar ao palco'), RankingPalette.contrast);
    expect(find.text('Todas'), findsNothing);
    await tester.tap(find.text('Voltar ao palco'));
    await tester.pumpAndSettle();
    expect(games, isEmpty);
    expect(sheet, findsNothing);
  });

  testWidgets('filtrar avisa, redesenha e não tira o filtro do lugar', (
    tester,
  ) async {
    await open(tester, missingQueue());
    final before = tester.getTopLeft(find.text('Todas'));
    await tester.tap(find.text('Feminino Iniciante'));
    expect(categories, ['fem']);

    list.value = missingQueue(onlyFeminino: true);
    await tester.pumpAndSettle();
    expect(find.text('Falta 1 de 2'), findsOneWidget);
    expect(find.text('Caio e Juca'), findsNothing);
    expect(tester.getTopLeft(find.text('Todas')).dy, before.dy);
  });

  for (final size in const [Size(320, 568), Size(390, 844), Size(820, 1180)]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets('40 jogos cabem em $size com fonte $scale', (tester) async {
        await open(tester, crowdedQueue(), size: size, textScale: scale);
        expect(tester.takeException(), isNull);
        final list = find.descendant(
          of: sheet,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is SingleChildScrollView &&
                widget.scrollDirection == Axis.vertical,
          ),
        );
        await tester.drag(list, const Offset(0, -9000));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Dar os 20 que faltam'), findsOneWidget);
      });
    }
  }
}
