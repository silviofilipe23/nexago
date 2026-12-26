import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_top_bar.dart';

import 'ranking_test_support.dart';

void main() {
  setUpAll(loadRankingFonts);

  Widget bar({
    PredictionsSection section = PredictionsSection.ranking,
    ValueChanged<PredictionsSection>? onSection,
    VoidCallback? onBack,
    VoidCallback? onShare,
    bool sharing = false,
  }) => Align(
    alignment: Alignment.topCenter,
    child: RankingTopBar(
      section: section,
      onSection: onSection ?? (_) {},
      onBack: onBack,
      onShare: onShare ?? () {},
      sharing: sharing,
    ),
  );

  testWidgets('tocar no rótulo avisa a seção escolhida', (tester) async {
    final chosen = <PredictionsSection>[];
    await pumpRanking(tester, bar(onSection: chosen.add, onBack: () {}));

    await tester.tap(find.text('Meus palpites'));
    await tester.tap(find.text('Ranking'));

    expect(chosen, [PredictionsSection.picks, PredictionsSection.ranking]);
  });

  testWidgets('compartilhar vale nas duas seções e o seletor não se mexe', (
    tester,
  ) async {
    var shares = 0;
    await pumpRanking(tester, bar(onBack: () {}, onShare: () => shares++));
    final inRanking = tester.getRect(find.text('Meus palpites'));
    await tester.tap(find.bySemanticsLabel('Compartilhar o ranking'));

    await pumpRanking(
      tester,
      bar(
        section: PredictionsSection.picks,
        onBack: () {},
        onShare: () => shares++,
      ),
    );
    await tester.tap(find.bySemanticsLabel('Compartilhar o ranking'));

    expect(shares, 2);
    final inPicks = tester.getRect(find.text('Meus palpites'));
    expect(
      inPicks.center.dx,
      moreOrLessEquals(inRanking.center.dx, epsilon: 1),
    );
  });

  testWidgets('gerando a imagem, o botão vira andamento', (tester) async {
    await pumpRanking(tester, bar(sharing: true));

    expect(find.bySemanticsLabel('Compartilhar o ranking'), findsNothing);
    expect(find.bySemanticsLabel('Gerando a imagem'), findsOneWidget);
  });

  testWidgets('sem voltar o seletor começa na margem', (tester) async {
    await pumpRanking(tester, bar());

    expect(find.bySemanticsLabel('Voltar'), findsNothing);
    expect(
      tester.getTopLeft(find.bySemanticsLabel('Meus palpites')).dx,
      lessThan(30),
    );
  });

  testWidgets('diz qual seção está selecionada', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpRanking(tester, bar());

    SemanticsNode node(String label) =>
        tester.getSemantics(find.bySemanticsLabel(label));
    expect(
      node('Ranking'),
      isSemantics(isButton: true, isSelected: true, hasTapAction: true),
    );
    expect(node('Meus palpites'), isSemantics(isSelected: false));
    handle.dispose();
  });

  for (final width in [320.0, 390.0]) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('os rótulos cabem em ${width.toInt()} com escala $scale', (
        tester,
      ) async {
        await pumpRanking(
          tester,
          bar(onBack: () {}),
          size: Size(width, 700),
          textScale: scale,
        );

        for (final label in ['Meus palpites', 'Ranking']) {
          final item = tester.getRect(find.bySemanticsLabel(label));
          final text = tester.getRect(find.text(label));
          expect(item.height, greaterThanOrEqualTo(44));
          expect(text.left, greaterThanOrEqualTo(item.left));
          expect(text.right, lessThanOrEqualTo(item.right));
          // Encolhido, o rótulo ainda tem corpo de leitura.
          expect(text.height, greaterThanOrEqualTo(20 * 13 / 14));
        }
        expect(tester.takeException(), isNull);
      });
    }
  }
}
