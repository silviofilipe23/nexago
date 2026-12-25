import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_sheet_header.dart';

import 'ranking_test_support.dart';

void main() {
  setUpAll(loadRankingFonts);

  Future<void> pumpHeader(
    WidgetTester tester, {
    bool raised = false,
    VoidCallback? onToggle,
    VoidCallback? onOpenRules,
    Size size = kRankingPhone,
    double textScale = 1,
  }) => pumpRanking(
    tester,
    Align(
      alignment: Alignment.topCenter,
      child: RankingSheetHeader(
        raised: raised,
        onToggle: onToggle ?? () {},
        onOpenRules: onOpenRules ?? () {},
      ),
    ),
    size: size,
    textScale: textScale,
  );

  testWidgets('título alterna a folha e a pílula abre as regras', (
    tester,
  ) async {
    var toggles = 0;
    var rules = 0;
    await pumpHeader(
      tester,
      onToggle: () => toggles++,
      onOpenRules: () => rules++,
    );

    await tester.tap(find.text('Classificação'));
    await tester.tap(find.text('Empate: mais palpites na frente'));
    await tester.tap(find.text('Como pontuar'));

    expect(toggles, 2);
    expect(rules, 1);
    expect(find.text('Empate: mais palpites na frente'), findsOneWidget);
  });

  testWidgets('a leitura de tela diz o que o toque faz em cada estado', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();

    await pumpHeader(tester);
    expect(
      tester.getSemantics(find.bySemanticsLabel(RegExp('^Classificação'))),
      isSemantics(
        label: 'Classificação. Subir a lista',
        isButton: true,
        isHeader: true,
        hasTapAction: true,
      ),
    );

    await pumpHeader(tester, raised: true);
    expect(
      find.bySemanticsLabel('Classificação. Mostrar o pódio'),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('o fio da base só aparece com a folha em cima', (tester) async {
    Finder hairline() => find.byWidgetPredicate(
      (widget) =>
          widget is ColoredBox && widget.color == RankingPalette.hairline,
    );

    await pumpHeader(tester);
    expect(hairline(), findsNothing);

    await pumpHeader(tester, raised: true);
    expect(hairline(), findsOneWidget);
  });

  Rect pillRect(WidgetTester tester) => tester.getRect(
    find.byWidgetPredicate((widget) {
      final decoration = widget is DecoratedBox ? widget.decoration : null;
      return decoration is ShapeDecoration &&
          decoration.color == RankingPalette.pill;
    }),
  );
  final rule = find.text('Empate: mais palpites na frente');

  testWidgets('com espaço, pílula de 36 centrada nas duas linhas', (
    tester,
  ) async {
    await pumpHeader(tester);

    final pill = pillRect(tester);
    final linesTop = tester.getRect(find.text('Classificação')).top;
    final ruleRect = tester.getRect(rule);
    expect(pill.height, 36);
    expect(pill.right, kRankingPhone.width - 20);
    expect(pill.center.dy, closeTo((linesTop + ruleRect.bottom) / 2, 0.5));
    expect(ruleRect.right, lessThan(pill.left));
  });

  for (final (width, scale) in [(320.0, 1.0), (390.0, 1.3), (320.0, 1.3)]) {
    testWidgets('sem espaço em $width a $scale, a pílula sobe para o título', (
      tester,
    ) async {
      await pumpHeader(tester, size: Size(width, 844), textScale: scale);

      final pill = pillRect(tester);
      expect(pill.height, 28);
      expect(pill.bottom, lessThanOrEqualTo(tester.getRect(rule).top));
      expect(tester.getSize(rule).width, width - 40);
    });
  }

  for (final width in [320.0, 390.0, 820.0]) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('72 px e alvos de 44 em $width com escala $scale', (
        tester,
      ) async {
        await pumpHeader(tester, size: Size(width, 844), textScale: scale);

        expect(tester.takeException(), isNull);
        expect(
          tester.getSize(find.byType(RankingSheetHeader)),
          Size(width, RankingSheetHeader.height),
        );
        expect(
          tester
              .renderObject<RenderParagraph>(
                find.descendant(of: rule, matching: find.byType(RichText)),
              )
              .didExceedMaxLines,
          isFalse,
        );
        expect(
          tester.getRect(rule).bottom,
          lessThan(RankingSheetHeader.height),
        );
        for (final label in ['Classificação', 'Como pontuar']) {
          final target = find
              .ancestor(
                of: find.text(label),
                matching: find.byType(GestureDetector),
              )
              .first;
          expect(tester.getSize(target).height, greaterThanOrEqualTo(44));
        }
      });
    }
  }
}
