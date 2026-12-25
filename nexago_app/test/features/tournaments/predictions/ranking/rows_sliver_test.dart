import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/ranking/prediction_ranking_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_rows.dart';

import 'ranking_test_support.dart';
import 'ranking_view_fixtures.dart';

void main() {
  setUpAll(loadRankingFonts);

  final rows = fixtureStandingsView().rows;

  Future<void> pumpRows(
    WidgetTester tester, {
    List<PredictionRankingRow>? data,
    ValueChanged<String>? onOpenPerson,
    String? flashUserId,
    Size size = kRankingPhone,
    double textScale = 1,
    bool disableAnimations = false,
  }) => pumpRanking(
    tester,
    CustomScrollView(
      slivers: [
        RankingRowsSliver(
          rows: data ?? rows,
          onOpenPerson: onOpenPerson ?? (_) {},
          flashUserId: flashUserId,
        ),
      ],
    ),
    size: size,
    textScale: textScale,
    disableAnimations: disableAnimations,
  );

  Finder rowOf(PredictionRankingRow row) =>
      find.byKey(ValueKey(row.person.userId));

  Color? backgroundOf(WidgetTester tester, PredictionRankingRow row) {
    final box = tester.widget<DecoratedBox>(
      find
          .descendant(of: rowOf(row), matching: find.byType(DecoratedBox))
          .first,
    );
    return (box.decoration as BoxDecoration).color;
  }

  for (final scale in [1.0, 1.3]) {
    testWidgets('extentOf e offsetOf batem com o desenho na escala $scale', (
      tester,
    ) async {
      await pumpRows(tester, textScale: scale);

      expect(rows.first.tieNote, isNotNull);
      expect(
        RankingRowsSliver.extentOf(rows.first),
        greaterThan(RankingRowsSliver.extentOf(rows[1])),
      );
      for (var i = 0; i < 6; i++) {
        expect(
          tester.getTopLeft(rowOf(rows[i])).dy,
          RankingRowsSliver.offsetOf(rows, i),
        );
        expect(
          tester.getSize(rowOf(rows[i])).height,
          RankingRowsSliver.extentOf(rows[i]),
        );
      }
    });
  }

  testWidgets('fundo e toque ocupam a linha toda, menos a margem lateral', (
    tester,
  ) async {
    await pumpRows(tester);

    for (final row in rows.take(4)) {
      final target = find.descendant(
        of: rowOf(row),
        matching: find.byType(GestureDetector),
      );
      final size = tester.getSize(target);
      expect(size.height, RankingRowsSliver.extentOf(row));
      expect(size.width, kRankingPhone.width - 16);
      expect(
        tester.getSize(
          find
              .descendant(of: target, matching: find.byType(DecoratedBox))
              .first,
        ),
        size,
      );
    }
  });

  test('linha comum tem 64 e a do empate 80, coladas', () {
    expect(RankingRowsSliver.extentOf(rows[1]), 64);
    expect(RankingRowsSliver.extentOf(rows.first), 80);
    expect(RankingRowsSliver.offsetOf(rows, 3), 80 + 64 + 64);
  });

  testWidgets('a nota de empate aparece inteira em 390 a 1.3', (tester) async {
    await pumpRows(tester, textScale: 1.3);

    final note = tester.renderObject<RenderParagraph>(
      find.descendant(
        of: find.text('Empate com o 2º e o 3º'),
        matching: find.byType(RichText),
      ),
    );
    expect(note.didExceedMaxLines, isFalse);
  });

  testWidgets('a rolagem termina na soma das linhas', (tester) async {
    await pumpRows(tester);

    final position = tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position;

    expect(
      position.maxScrollExtent + kRankingPhone.height,
      closeTo(RankingRowsSliver.offsetOf(rows, rows.length), 0.01),
    );
  });

  testWidgets('o toque abre a pessoa da linha', (tester) async {
    final opened = <String>[];
    await pumpRows(tester, onOpenPerson: opened.add);

    await tester.tap(find.text('Pietro Nogueira'));

    expect(opened, [rows[2].person.userId]);
  });

  testWidgets('só a linha de quem olha tem a etiqueta e o fundo', (
    tester,
  ) async {
    await pumpRows(tester);

    expect(find.text('você'), findsOneWidget);
    expect(
      find.descendant(of: rowOf(rows[3]), matching: find.text('você')),
      findsOneWidget,
    );
    expect(backgroundOf(tester, rows[3]), RankingPalette.viewerRow);
    expect(backgroundOf(tester, rows[1])?.a, 0);
  });

  testWidgets('a seta segue o sinal da variação e some sem movimento', (
    tester,
  ) async {
    final data = [
      fixtureRow(4, 'Ana Reis', 5, delta: 2),
      fixtureRow(5, 'Bruno Dias', 5, delta: -3),
      fixtureRow(6, 'Cida Melo', 5),
      fixtureRow(7, 'Dante Luz', 5, delta: null),
    ];
    await pumpRows(tester, data: data);

    Icon arrowOf(int index) => tester.widget<Icon>(
      find.descendant(of: rowOf(data[index]), matching: find.byType(Icon)),
    );
    expect(arrowOf(0).icon, Icons.arrow_upward_rounded);
    expect(arrowOf(0).color, RankingPalette.up);
    expect(arrowOf(1).icon, Icons.arrow_downward_rounded);
    expect(arrowOf(1).color, RankingPalette.down);
    expect(
      find.descendant(of: rowOf(data[1]), matching: find.text('3')),
      findsOneWidget,
    );
    expect(find.byType(Icon), findsNWidgets(2));
  });

  for (final width in [320.0, 390.0, 820.0]) {
    testWidgets('nome longo e posição de três dígitos cabem em $width a 1.3', (
      tester,
    ) async {
      await pumpRows(
        tester,
        data: [
          fixtureRow(
            4,
            'Duda Maranhão Albuquerque',
            110,
            tieNote: 'Empate com o 1º, o 2º e o 3º',
          ),
          fixtureRow(128, 'Heitor Vasconcelos', 10, delta: -112),
          fixtureRow(129, 'Bia Monteiro', 9, isViewer: true),
        ],
        size: Size(width, 844),
        textScale: 1.3,
      );

      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.text('Heitor Vasconcelos')).height,
        lessThan(32),
      );
      expect(find.text('você'), findsOneWidget);
    });
  }

  testWidgets('cada linha é um botão só, com o rótulo do contrato', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpRows(tester);

    expect(
      tester.getSemantics(find.bySemanticsLabel(rows[3].semanticLabel)),
      isSemantics(
        label: rows[3].semanticLabel,
        isButton: true,
        hasTapAction: true,
      ),
    );
    expect(find.semantics.byLabel(rows[3].supportLine), findsNothing);
    handle.dispose();
  });

  testWidgets('o clarão acende quando o id muda e volta ao fundo', (
    tester,
  ) async {
    await pumpRows(tester);
    await pumpRows(tester, flashUserId: kFixtureViewerId);
    await tester.pump(const Duration(milliseconds: 200));

    expect(backgroundOf(tester, rows[3]), RankingPalette.flash);
    expect(backgroundOf(tester, rows[1])?.a, 0);

    await tester.pump(const Duration(milliseconds: 800));
    expect(backgroundOf(tester, rows[3]), RankingPalette.viewerRow);

    // O mesmo id, sem troca, não pisca de novo.
    await pumpRows(tester, flashUserId: kFixtureViewerId);
    await tester.pump(const Duration(milliseconds: 100));
    expect(backgroundOf(tester, rows[3]), RankingPalette.viewerRow);
  });

  testWidgets('a linha que só entra na tela depois do pedido também pisca', (
    tester,
  ) async {
    final far = rows.last;
    await pumpRows(tester);
    await pumpRows(tester, flashUserId: far.person.userId);
    ScrollPosition position() =>
        tester.state<ScrollableState>(find.byType(Scrollable)).position;

    position().jumpTo(position().maxScrollExtent);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(backgroundOf(tester, far), RankingPalette.flash);

    // Sair e voltar não repete o clarão.
    await tester.pumpAndSettle();
    position().jumpTo(0);
    await tester.pump();
    position().jumpTo(position().maxScrollExtent);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(backgroundOf(tester, far)?.a, 0);
  });

  testWidgets('sem clarão com movimento reduzido', (tester) async {
    await pumpRows(tester, disableAnimations: true);
    await pumpRows(
      tester,
      flashUserId: kFixtureViewerId,
      disableAnimations: true,
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(backgroundOf(tester, rows[3]), RankingPalette.viewerRow);
  });
}
