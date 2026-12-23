import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_podium/podium_top_bar.dart';

import 'podium_panel_test_support.dart';

void main() {
  setUpAll(loadPodiumFonts);

  Widget topBar({
    String category = 'Feminino Iniciante',
    String tournament = 'Open de Verão Areia Viva',
    VoidCallback? onBack,
    Brightness brightness = Brightness.dark,
  }) => podiumApp(
    Align(
      alignment: Alignment.topCenter,
      child: PodiumTopBar(
        categoryName: category,
        tournamentName: tournament,
        onBack: onBack ?? () {},
      ),
    ),
    brightness: brightness,
  );

  testWidgets('mostra a categoria e o torneio, e volta', (tester) async {
    useScreen(tester);
    var backs = 0;
    await tester.pumpWidget(topBar(onBack: () => backs++));

    expect(find.text('Feminino Iniciante'), findsOneWidget);
    expect(find.text('Pódio do Open de Verão Areia Viva'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Voltar'));
    expect(backs, 1);
  });

  testWidgets('fica abaixo da área segura', (tester) async {
    useScreen(tester);
    tester.view.viewPadding = const FakeViewPadding(top: 59);
    await tester.pumpWidget(topBar());

    final back = tester.getRect(find.bySemanticsLabel('Voltar'));
    expect(back.top, greaterThanOrEqualTo(59));
    expect(back.size, const Size(44, 44));
    final context = tester.element(find.byType(PodiumTopBar));
    expect(
      tester.getSize(find.byType(PodiumTopBar)).height,
      PodiumTopBar.heightOf(context),
    );
  });

  testWidgets('trocar de categoria troca o nome', (tester) async {
    useScreen(tester);
    await tester.pumpWidget(topBar());
    await tester.pumpWidget(topBar(category: 'Misto Livre'));
    await tester.pumpAndSettle();

    expect(find.text('Misto Livre'), findsOneWidget);
    expect(find.text('Feminino Iniciante'), findsNothing);
  });

  for (final width in [360.0, 430.0]) {
    for (final brightness in Brightness.values) {
      testWidgets(
        'nomes longos cabem em ${width.toInt()}, ${brightness.name}',
        (tester) async {
          useScreen(tester, width: width);
          tester.platformDispatcher.textScaleFactorTestValue = 1.6;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          await tester.pumpWidget(
            topBar(
              category: longCategory().categoryName,
              tournament:
                  'Campeonato Interestadual de Vôlei de Praia do Cerrado',
              brightness: brightness,
            ),
          );

          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
