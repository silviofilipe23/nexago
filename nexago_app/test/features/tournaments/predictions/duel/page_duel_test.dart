import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/duel/prediction_duel_view.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/tournament_prediction_entry.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_results_header.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_section.dart';

import '../ranking/ranking_test_support.dart';
import 'duel_domain_fixtures.dart';
import 'section_support.dart';

/// A costura entre "Meus palpites" e o Ranking, com o quadro de verdade.
void main() {
  setUpAll(loadRankingFonts);

  const share = 'Compartilhar o ranking';

  Future<void> openSection(DuelPage page, String label) async {
    await page.tester.tap(find.bySemanticsLabel(label));
    await page.rest();
  }

  bool canShare(WidgetTester tester) => tester
      .getSemantics(find.bySemanticsLabel(share))
      .getSemanticsData()
      .hasAction(SemanticsAction.tap);

  testWidgets('a pílula de pontos abre o Ranking', (tester) async {
    final page = await pumpDuelPage(tester);

    await page.tapText('9 pontos, 7º de 38');
    await page.rest();

    expect(find.byType(RankingSection), findsOneWidget);
  });

  testWidgets('compartilhar vale em Meus palpites quando há ranking', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpDuelPage(tester);
    expect(canShare(tester), isTrue);
    handle.dispose();
  });

  testWidgets('sem ranking, compartilhar fica apagado', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpDuelPage(
      tester,
      repository: FakeDuelRepository(saved: biaPicks)..entries = null,
    );
    expect(canShare(tester), isFalse);
    handle.dispose();
  });

  testWidgets('ir ao Ranking e voltar guarda o jogo e o palpite', (
    tester,
  ) async {
    final page = await pumpDuelPage(tester);
    await page.tap(PredictionDuelSide.a);
    await page.rest();
    expect(page.current, 'j20');

    await openSection(page, 'Ranking');
    await openSection(page, 'Meus palpites');

    expect(page.current, 'j20');
    expect(page.pickOn('j18'), PredictionDuelSide.a);
  });

  testWidgets('voltar no Ranking não é tomado pela folha que ficou aberta', (
    tester,
  ) async {
    final page = await pumpDuelPage(tester);
    await page.tapText('Resultados');
    await page.rest();
    await openSection(page, 'Ranking');

    final route = ModalRoute.of(tester.element(find.byType(RankingSection)))!;
    expect(route.popDisposition, isNot(RoutePopDisposition.doNotPop));

    await openSection(page, 'Meus palpites');
    final header = tester.widget<DuelResultsHeader>(
      find.byType(DuelResultsHeader),
    );
    expect(header.raised, isFalse);
  });

  testWidgets(
    'noutra aba do Focus, o palco não anda nem a folha toma o voltar',
    (tester) async {
      final tab = ValueNotifier(0);
      addTearDown(tab.dispose);
      final page = await pumpDuelPage(
        tester,
        embedded: true,
        bottomPadding: 88,
        shell: (page) => Scaffold(
          body: ValueListenableBuilder(
            valueListenable: tab,
            builder: (_, index, _) =>
                IndexedStack(index: index, children: [page, const SizedBox()]),
          ),
        ),
      );
      await page.tap(PredictionDuelSide.a);
      await page.tapText('Resultados');
      final route = ModalRoute.of(tester.element(find.byType(IndexedStack)))!;
      await tester.pump(const Duration(milliseconds: 400));
      expect(route.popDisposition, RoutePopDisposition.doNotPop);

      tab.value = 1;
      await page.rest();
      expect(route.popDisposition, isNot(RoutePopDisposition.doNotPop));

      tab.value = 0;
      await page.rest();
      expect(page.current, 'j18');
    },
  );

  group('releitura do ranking', () {
    testWidgets('quem já está nele só relê ao abrir a seção', (tester) async {
      final page = await pumpDuelPage(tester);
      expect(page.repository.leaderboardReads, 1);

      await page.tap(PredictionDuelSide.a);
      await page.rest();
      await page.tap(PredictionDuelSide.b);
      await page.rest();
      expect(page.repository.submissions, hasLength(2));
      expect(page.repository.leaderboardReads, 1);

      await openSection(page, 'Ranking');
      expect(page.repository.leaderboardReads, 2);
    });

    testWidgets('o primeiro palpite já põe o atleta na conta', (tester) async {
      final others = duelEntries().skip(1).toList();
      final repository = FakeDuelRepository(entries: others);
      final page = await pumpDuelPage(tester, repository: repository);

      repository.entries = [
        ...others,
        const TournamentPredictionEntry(
          userId: kDuelViewer,
          picks: {'j17': 'j17-A'},
        ),
      ];
      await page.tap(PredictionDuelSide.a);
      await page.rest();

      expect(repository.leaderboardReads, 2);
      expect(page.view.results.rankLabel, contains('de 38'));
    });
  });

  for (final (name, size, insets, scale) in [
    ('320 × 568', const Size(320, 568), EdgeInsets.zero, 1.0),
    ('320 × 568, fonte 1,3', const Size(320, 568), EdgeInsets.zero, 1.3),
    ('390 × 844, fonte 1,3', kRankingPhone, kRankingPhoneInsets, 1.3),
    ('430 × 932', const Size(430, 932), kRankingPhoneInsets, 1.0),
    ('tablet', const Size(834, 1194), EdgeInsets.zero, 1.0),
  ]) {
    testWidgets('cabe em $name, na rota e no Focus', (tester) async {
      await pumpDuelPage(tester, size: size, insets: insets, textScale: scale);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await pumpDuelPage(
        tester,
        embedded: true,
        bottomPadding: 88,
        size: size,
        insets: insets,
        textScale: scale,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
