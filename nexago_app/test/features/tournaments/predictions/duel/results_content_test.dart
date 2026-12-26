import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/duel/prediction_duel_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_results_peek.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_results_rows.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_results_sheet.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_results_trail.dart';

import '../ranking/ranking_test_support.dart';
import 'results_fixtures.dart';

/// Alta o bastante para a lista preguiçosa montar tudo.
const Size _tall = Size(390, 3000);

void main() {
  setUpAll(loadRankingFonts);

  Future<void> open(
    WidgetTester tester,
    PredictionDuelResults results, {
    Size size = _tall,
  }) async {
    await pumpRanking(
      tester,
      DuelResultsSheet(
        results: results,
        topInset: 68,
        bottomInset: 0,
        startExpanded: true,
        onOpenRanking: () {},
        onChangePick: (_) {},
      ),
      size: size,
    );
    await tester.pumpAndSettle();
  }

  Future<void> peek(
    WidgetTester tester,
    PredictionDuelResults results, {
    Size size = kRankingPhone,
  }) => pumpRanking(
    tester,
    Align(
      alignment: Alignment.topCenter,
      child: DuelResultsPeek(results: results, onOpen: () {}),
    ),
    size: size,
  );

  group('resumo fechado', () {
    testWidgets('mostra dois jogos ao vivo lado a lado', (tester) async {
      await peek(tester, duelResults());
      final a = tester.getTopLeft(find.text('Hugo e Alê'));
      final b = tester.getTopLeft(find.text('Pedro e Samuca'));
      expect(a.dy, b.dy);
      expect(b.dx, greaterThan(a.dx + 100));
      expect(find.text('na frente'), findsOneWidget);
      expect(find.text('atrás'), findsOneWidget);
    });

    testWidgets('com três, mostra dois e conta o resto', (tester) async {
      await peek(
        tester,
        duelResults(live: const [kLiveAhead, kLiveBehind, kLiveLevel]),
      );
      expect(find.text('Pedro e Samuca'), findsOneWidget);
      expect(find.text('Maximiliano e Wellington'), findsNothing);
      expect(find.text('mais 1'), findsOneWidget);
    });

    testWidgets('em 320 com três, mostra um e conta dois', (tester) async {
      await peek(
        tester,
        duelResults(live: const [kLiveAhead, kLiveBehind, kLiveLevel]),
        size: const Size(320, 568),
      );
      expect(find.text('Pedro e Samuca'), findsNothing);
      expect(find.text('mais 2'), findsOneWidget);
    });

    testWidgets('o recado toma o lugar do ao vivo', (tester) async {
      await peek(tester, cheeringResults());
      expect(find.text('Até 9 pontos ainda em jogo para você'), findsOneWidget);
      expect(find.text('Hugo e Alê'), findsNothing);
    });

    testWidgets('sem ao vivo nem recado, mostra o traço dos acertos', (
      tester,
    ) async {
      await peek(tester, duelResults(live: const []));
      expect(find.byType(DuelResultsTrail), findsOneWidget);
    });

    testWidgets('só com palpites dados, diz quantos', (tester) async {
      await peek(tester, duelResults(live: const [], trail: const []));
      expect(find.text('2 palpites dados'), findsOneWidget);
    });
  });

  group('folha aberta', () {
    testWidgets('traz as três seções na ordem', (tester) async {
      await open(tester, duelResults());
      final tops = [
        for (final title in ['Ao vivo', 'Vão começar', 'Conferidos'])
          tester.getTopLeft(find.text(title)).dy,
      ];
      expect(tops, orderedEquals([...tops]..sort()));
      expect(find.byType(DuelResultsCheckedRow), findsNWidgets(14));
      expect(find.text('+1'), findsNWidgets(9));
      expect(find.text('0'), findsWidgets);
    });

    testWidgets('sem torcida, o placar fica e a contagem some', (tester) async {
      await open(tester, duelResults(live: const [kLiveLevel]));
      expect(find.text('Tudo igual'), findsOneWidget);
      expect(find.text('Quartas, Misto Livre'), findsOneWidget);
      expect(
        find.textContaining('foram com você').evaluate().length,
        13,
        reason: 'só os conferidos com palpite',
      );
    });

    testWidgets('filtrar deixa só a categoria escolhida', (tester) async {
      await open(tester, duelResults());
      await tester.tap(find.text('Feminino Iniciante'));
      await tester.pumpAndSettle();
      final rows = tester.widgetList<DuelResultsCheckedRow>(
        find.byType(DuelResultsCheckedRow),
      );
      expect(rows, hasLength(5));
      expect(rows.map((row) => row.game.categoryId).toSet(), {kFeminino});
    });

    testWidgets('categoria filtrada que some volta para "Todas"', (
      tester,
    ) async {
      await open(tester, duelResults());
      await tester.tap(find.text('Feminino Iniciante'));
      await tester.pumpAndSettle();
      await open(tester, duelResults(categories: kCategories.skip(1).toList()));
      expect(find.byType(DuelResultsCheckedRow), findsNWidgets(14));
    });

    testWidgets('com uma categoria só não há filtro', (tester) async {
      await open(tester, duelResults(categories: [kCategories.first]));
      expect(find.text('Todas'), findsNothing);
    });

    testWidgets('vazia, explica e não mostra seção nenhuma', (tester) async {
      await open(tester, emptyResults());
      expect(
        find.text('Aqui você vai acompanhar seus palpites'),
        findsOneWidget,
      );
      for (final title in ['Ao vivo', 'Vão começar', 'Conferidos']) {
        expect(find.text(title), findsNothing);
      }
    });

    testWidgets('"Como pontuar" sobe as regras', (tester) async {
      await open(tester, emptyResults(), size: kRankingPhone);
      await tester.tap(find.text('Como pontuar'));
      await tester.pumpAndSettle();
      expect(find.textContaining('por vencedor certo'), findsOneWidget);
    });

    testWidgets('pontuação comprida em 320 quebra em duas linhas', (
      tester,
    ) async {
      await open(tester, crowdedResults(), size: const Size(320, 568));
      expect(find.text('125 pontos\n107º de 1.038'), findsOneWidget);
    });
  });
}
