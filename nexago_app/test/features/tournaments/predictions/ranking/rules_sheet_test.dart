import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/ranking/prediction_scoring.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_rules_sheet.dart';

import 'person_sheet_test_support.dart';
import 'ranking_test_support.dart';

void main() {
  setUpAll(loadRankingFonts);

  Future<void> open(
    WidgetTester tester, {
    Size size = kRankingPhone,
    double textScale = 1,
  }) async {
    await openRankingSheet(
      tester,
      showPredictionRulesSheet,
      size: size,
      textScale: textScale,
    );
    await tester.pumpAndSettle();
  }

  testWidgets('mostra as quatro regras com os pontos do servidor', (
    tester,
  ) async {
    await open(tester);

    expect(find.text('Como pontuar'), findsOneWidget);
    expect(find.text('$kPredictionMatchPickPoints'), findsOneWidget);
    expect(find.text('ponto por vencedor certo'), findsOneWidget);
    expect(find.text('Vale para cada partida do torneio.'), findsOneWidget);
    expect(find.text('$kPredictionChampionTotalPoints'), findsOneWidget);
    expect(find.text('pontos no campeão'), findsOneWidget);
    expect(
      find.text(
        'Acertar a grande final vale $kPredictionMatchPickPoints do jogo '
        'mais $kPredictionChampionBonusPoints de bônus.',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Empate em pontos. Fica na frente quem enviou mais palpites.'),
      findsOneWidget,
    );
    expect(
      find.text(
        'Até quando palpitar. O palpite trava quando a partida começa.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('"Fechar" fecha a folha', (tester) async {
    await open(tester);

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Como pontuar'), findsNothing);
  });

  testWidgets('leitura de tela: título é cabeçalho e cada regra é um nó', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await open(tester);

    expect(
      tester.getSemantics(find.bySemanticsLabel('Como pontuar')),
      isSemantics(isHeader: true),
    );
    expect(
      find.bySemanticsLabel(
        '1 ponto por vencedor certo. Vale para cada partida do torneio.',
      ),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('não estoura em aparelho estreito com texto grande', (
    tester,
  ) async {
    await open(tester, size: const Size(320, 480), textScale: 1.3);

    expect(tester.takeException(), isNull);
  });
}
