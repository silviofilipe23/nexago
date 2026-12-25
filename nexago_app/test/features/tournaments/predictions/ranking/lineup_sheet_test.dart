import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/ranking/prediction_ranking_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_lineup_sheet.dart';

import 'ranking_test_support.dart';
import 'ranking_view_fixtures.dart';

const _emptyLineup = PredictionLineup(
  headline: 'O pódio está vago',
  body: '',
  insideLabel: '',
  insideSemanticLabel: '',
  faces: [],
  extraFaces: 0,
  listTitle: '',
  listNote: '',
  people: [],
);

void main() {
  setUpAll(loadRankingFonts);

  final lineup = fixtureLineupView().lineup ?? _emptyLineup;

  Future<void> pumpLineup(
    WidgetTester tester, {
    PredictionLineup? data,
    ValueChanged<String>? onOpenPerson,
    Size size = kRankingPhone,
    double textScale = 1,
  }) => pumpRanking(
    tester,
    CustomScrollView(
      slivers: [
        const SliverToBoxAdapter(child: RankingLineupIntro()),
        RankingLineupListSliver(
          lineup: data ?? lineup,
          onOpenPerson: onOpenPerson ?? (_) {},
        ),
      ],
    ),
    size: size,
    textScale: textScale,
  );

  testWidgets('a introdução traz o título e as duas regras', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpLineup(tester);

    expect(find.text('Palpite quem vence cada jogo'), findsOneWidget);
    expect(find.text('ponto por vencedor certo'), findsOneWidget);
    expect(find.text('pontos no campeão'), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        '1 ponto por vencedor certo. O palpite trava quando a partida começa.',
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        '4 pontos no campeão. A grande final vale 1 do jogo mais 3 de bônus.',
      ),
      findsOneWidget,
    );
    expect(
      tester.getSemantics(find.text('Palpite quem vence cada jogo')),
      isSemantics(isHeader: true),
    );
    handle.dispose();
  });

  testWidgets('a lista traz título, nota e o toque na pessoa', (tester) async {
    final handle = tester.ensureSemantics();
    final opened = <String>[];
    await pumpLineup(tester, onOpenPerson: opened.add);

    expect(find.text(lineup.listNote), findsOneWidget);
    expect(
      tester.getSemantics(find.text(lineup.listTitle)),
      isSemantics(isHeader: true),
    );
    final first = lineup.people.first;
    expect(
      tester.getSemantics(find.bySemanticsLabel(first.semanticLabel)),
      isSemantics(isButton: true, hasTapAction: true),
    );

    await tester.tap(find.text(first.person.name));
    expect(opened, [first.person.userId]);
    handle.dispose();
  });

  testWidgets('sem ninguém dentro só fica a introdução', (tester) async {
    await pumpLineup(tester, data: _emptyLineup);

    expect(tester.takeException(), isNull);
    expect(find.byType(Text), findsNWidgets(7));
    expect(find.text('Palpite quem vence cada jogo'), findsOneWidget);
  });

  for (final width in [320.0, 390.0, 820.0]) {
    testWidgets('cabe em $width com escala 1.3', (tester) async {
      await pumpLineup(tester, size: Size(width, 844), textScale: 1.3);
      expect(tester.takeException(), isNull);

      await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
