import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/duel/prediction_duel_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_results_header.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_results_sheet.dart';

import '../ranking/ranking_test_support.dart';
import 'results_fixtures.dart';

const double _topInset = 115;

/// A rolagem difere: o iOS quica nas pontas, o Android para.
final _phones = TargetPlatformVariant(const {
  TargetPlatform.android,
  TargetPlatform.iOS,
});

void main() {
  setUpAll(loadRankingFonts);

  late int stageTaps;
  late int rankingTaps;
  late List<String> changed;
  setUp(() {
    stageTaps = 0;
    rankingTaps = 0;
    changed = [];
  });

  Future<void> show(
    WidgetTester tester,
    PredictionDuelResults results, {
    Size size = kRankingPhone,
    double bottomInset = 34,
    double textScale = 1,
    bool startExpanded = false,
    bool disableAnimations = false,
  }) async {
    await pumpRanking(
      tester,
      Stack(
        fit: StackFit.expand,
        children: [
          Semantics(
            label: 'palco',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => stageTaps++,
            ),
          ),
          DuelResultsSheet(
            results: results,
            topInset: _topInset,
            bottomInset: bottomInset,
            startExpanded: startExpanded,
            onOpenRanking: () => rankingTaps++,
            onChangePick: changed.add,
          ),
        ],
      ),
      size: size,
      textScale: textScale,
      disableAnimations: disableAnimations,
    );
    await tester.pumpAndSettle();
  }

  final header = find.byType(DuelResultsHeader);
  double top(WidgetTester tester) => tester.getTopLeft(header).dy;
  double restTop(WidgetTester tester, {double bottomInset = 34}) {
    final context = tester.element(find.byType(DuelResultsSheet));
    return MediaQuery.sizeOf(context).height -
        DuelResultsSheet.peekHeight(context) -
        bottomInset;
  }

  ScrollPosition position(WidgetTester tester) =>
      tester.state<ScrollableState>(find.byType(Scrollable).first).position;

  /// Arrasta devagar e solta parado: sem inércia.
  Future<void> dragAndRest(WidgetTester tester, Offset from, double dy) async {
    final gesture = await tester.startGesture(from);
    const steps = 20;
    for (var i = 0; i < steps; i++) {
      await gesture.moveBy(Offset(0, dy / steps));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump(const Duration(milliseconds: 200));
    await gesture.up();
    await tester.pumpAndSettle();
  }

  Future<void> scrollToEnd(WidgetTester tester) async {
    // A lista é preguiçosa: o fim só se conhece chegando perto dele.
    for (var i = 0; i < 6; i++) {
      position(tester).jumpTo(position(tester).maxScrollExtent);
      await tester.pumpAndSettle();
    }
  }

  testWidgets('fechada fica no pé e deixa o toque chegar ao palco', (
    tester,
  ) async {
    await show(tester, duelResults());
    expect(top(tester), restTop(tester));

    await tester.tapAt(const Offset(195, 200));
    await tester.tapAt(Offset(195, restTop(tester) - 4));
    expect(stageTaps, 2);
    expect(top(tester), restTop(tester));
  }, variant: _phones);

  testWidgets('tocar no cabeçalho abre até o limite e fecha de novo', (
    tester,
  ) async {
    await show(tester, duelResults());
    await tester.tap(find.text('Resultados'));
    await tester.pumpAndSettle();
    expect(top(tester), _topInset);

    await tester.tap(find.text('Resultados'));
    await tester.pumpAndSettle();
    expect(top(tester), restTop(tester));
    expect(stageTaps, 0);
  }, variant: _phones);

  testWidgets('tocar no resumo do ao vivo abre', (tester) async {
    await show(tester, duelResults());
    await tester.tapAt(Offset(80, restTop(tester) + 95));
    await tester.pumpAndSettle();
    expect(top(tester), _topInset);
  }, variant: _phones);

  testWidgets('arrastar um pouco já abre, e um pouco já fecha', (tester) async {
    await show(tester, duelResults());
    await dragAndRest(tester, Offset(80, restTop(tester) + 95), -120);
    expect(top(tester), _topInset);

    await dragAndRest(tester, const Offset(80, _topInset + 30), 150);
    expect(top(tester), restTop(tester));
  }, variant: _phones);

  testWidgets('arrasto tímido volta para onde estava', (tester) async {
    await show(tester, duelResults());
    await dragAndRest(tester, Offset(80, restTop(tester) + 95), -50);
    expect(top(tester), restTop(tester));
  }, variant: _phones);

  testWidgets('com o dedo na tela a folha acompanha o dedo', (tester) async {
    await show(tester, duelResults());
    final gesture = await tester.startGesture(Offset(80, restTop(tester) + 30));
    await gesture.moveBy(const Offset(0, -30));
    await gesture.moveBy(const Offset(0, -200));
    await tester.pump();
    expect(top(tester), inExclusiveRange(_topInset, restTop(tester) - 150));
    await gesture.up();
    await tester.pumpAndSettle();
  }, variant: _phones);

  testWidgets('puxar para baixo com a folha fechada não abre fresta', (
    tester,
  ) async {
    await show(tester, duelResults());
    final gesture = await tester.startGesture(Offset(80, restTop(tester) + 30));
    await gesture.moveBy(const Offset(0, 30));
    await gesture.moveBy(const Offset(0, 60));
    await tester.pump();
    expect(top(tester), restTop(tester));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(top(tester), restTop(tester));
  }, variant: _phones);

  testWidgets('a inércia da lista para com a folha aberta', (tester) async {
    await show(tester, crowdedResults(), startExpanded: true);
    final range = position(tester).pixels;
    position(tester).jumpTo(range + 400);
    await tester.pump();
    await tester.flingFrom(const Offset(195, 400), const Offset(0, 200), 4000);
    await tester.pumpAndSettle();
    expect(position(tester).pixels, range);
    expect(top(tester), _topInset);
  }, variant: _phones);

  testWidgets('o voltar do sistema fecha a folha e não sai da tela', (
    tester,
  ) async {
    await show(tester, duelResults());
    await tester.tap(find.text('Resultados'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(header, findsOneWidget);
    expect(top(tester), restTop(tester));
  }, variant: _phones);

  testWidgets('a pílula leva ao ranking sem mexer na folha', (tester) async {
    await show(tester, duelResults());
    await tester.tap(find.text('9 pontos, 7º de 38'));
    await tester.pumpAndSettle();
    expect(rankingTaps, 1);
    expect(top(tester), restTop(tester));
  }, variant: _phones);

  testWidgets('"Trocar" pede o jogo e fecha a folha', (tester) async {
    await show(tester, duelResults(live: const []), startExpanded: true);
    await tester.tap(find.text('Trocar').first);
    await tester.pumpAndSettle();
    expect(changed, ['wait-1']);
    expect(top(tester), restTop(tester));
  }, variant: _phones);

  testWidgets('fechada, o conteúdo escondido não recebe toque', (tester) async {
    await show(tester, duelResults(live: const []));
    await tester.tapAt(Offset(195, restTop(tester) + 125));
    await tester.pumpAndSettle();
    expect(changed, isEmpty);
    expect(top(tester), _topInset);
  }, variant: _phones);

  testWidgets('startExpanded já nasce aberta', (tester) async {
    await show(tester, duelResults(), startExpanded: true);
    expect(top(tester), _topInset);
  }, variant: _phones);

  testWidgets('sem animação a folha chega direto', (tester) async {
    await show(tester, duelResults(), disableAnimations: true);
    await tester.tap(find.text('Resultados'));
    await tester.pump();
    await tester.pump();
    expect(top(tester), _topInset);
  }, variant: _phones);

  testWidgets('aberta continua aberta quando a tela muda de altura', (
    tester,
  ) async {
    await show(tester, duelResults(), startExpanded: true);
    await show(tester, duelResults(), size: const Size(390, 700));
    expect(top(tester), _topInset);
  }, variant: _phones);

  for (final inset in [34.0, 88.0]) {
    testWidgets('rola até o fim com a folga de $inset livre', (tester) async {
      await show(
        tester,
        crowdedResults(),
        startExpanded: true,
        bottomInset: inset,
      );
      await scrollToEnd(tester);
      final button = tester.getRect(find.text('Como pontuar'));
      expect(button.bottom, lessThan(844 - inset));
      expect(button.top, greaterThan(844 - inset - 80));
      expect(top(tester), _topInset);
    }, variant: _phones);
  }

  testWidgets('aberta, o palco sai da leitura de tela', (tester) async {
    final semantics = tester.ensureSemantics();
    await show(tester, duelResults());
    expect(find.semantics.byLabel('palco'), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        'Ao vivo. Hugo e Alê, na frente. Pedro e Samuca, atrás',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Resultados'));
    await tester.pumpAndSettle();
    expect(find.semantics.byLabel('palco'), findsNothing);
    semantics.dispose();
  }, variant: _phones);

  final scenes = {
    'comum': duelResults(),
    'cheia': crowdedResults(),
    'vazia': emptyResults(),
    'recado': cheeringResults(),
  };
  for (final MapEntry(key: name, value: results) in scenes.entries) {
    for (final size in const [
      Size(320, 568),
      Size(390, 844),
      Size(430, 932),
      Size(820, 1180),
    ]) {
      for (final scale in [1.0, 1.3, 2.0]) {
        testWidgets('$name cabe em $size com fonte $scale', (tester) async {
          await show(tester, results, size: size, textScale: scale);
          expect(tester.takeException(), isNull);
          await tester.tap(find.text('Resultados'));
          await tester.pumpAndSettle();
          await scrollToEnd(tester);
          expect(tester.takeException(), isNull);
          expect(top(tester), _topInset);
        });
      }
    }
  }
}
