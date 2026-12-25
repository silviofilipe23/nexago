import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_results_header.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_results_sheet.dart';

import '../ranking/ranking_test_support.dart';
import 'results_fixtures.dart';

const double _topInset = 115;

/// O voltar do sistema nas três casas da folha: a rota própria, a página que a
/// guarda fora da vista enquanto mostra o Ranking e a aba do Modo Focus.
void main() {
  setUpAll(loadRankingFonts);

  late ValueNotifier<int> tab;
  setUp(() => tab = ValueNotifier(0));
  tearDown(() => tab.dispose());

  Widget sheet({bool startExpanded = false}) => DuelResultsSheet(
    results: duelResults(),
    topInset: _topInset,
    bottomInset: 34,
    startExpanded: startExpanded,
    onOpenRanking: () {},
    onChangePick: (_) {},
  );

  /// Como a página guarda "Meus palpites" enquanto mostra o Ranking.
  Widget page(Widget sheet) => ValueListenableBuilder(
    valueListenable: tab,
    builder: (_, index, _) => Stack(
      fit: StackFit.expand,
      children: [
        Visibility(visible: index == 0, maintainState: true, child: sheet),
        if (index == 1) const Center(child: Text('Ranking')),
      ],
    ),
  );

  /// Como a casca do Focus guarda as abas.
  Widget focusShell(Widget sheet) => ValueListenableBuilder(
    valueListenable: tab,
    builder: (_, index, _) => IndexedStack(
      index: index,
      sizing: StackFit.expand,
      children: [
        sheet,
        const Center(child: Text('Agora')),
      ],
    ),
  );

  Future<void> push(WidgetTester tester, Widget screen) async {
    await pumpRanking(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => Material(child: screen)),
          ),
          child: const Text('torneio'),
        ),
      ),
    );
    await tester.tap(find.text('torneio'));
    await tester.pumpAndSettle();
  }

  Future<void> raise(WidgetTester tester) async {
    await tester.tap(find.text('Resultados'));
    await tester.pumpAndSettle();
  }

  Future<void> goBack(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  final header = find.byType(DuelResultsHeader, skipOffstage: false);
  double top(WidgetTester tester) => tester.getTopLeft(header).dy;

  for (final (name, home) in [('na página', page), ('no Focus', focusShell)]) {
    testWidgets('$name, o primeiro voltar fecha a folha e o segundo sai', (
      tester,
    ) async {
      await push(tester, home(sheet()));
      await raise(tester);
      expect(top(tester), _topInset);

      await goBack(tester);
      expect(top(tester), greaterThan(_topInset));

      await goBack(tester);
      expect(header, findsNothing);
      expect(find.text('torneio'), findsOneWidget);
    });

    testWidgets('$name, com a folha fechada o voltar sai direto', (
      tester,
    ) async {
      await push(tester, home(sheet()));
      await goBack(tester);
      expect(header, findsNothing);
    });

    testWidgets('$name, com startExpanded o voltar sai direto', (tester) async {
      await push(tester, home(sheet(startExpanded: true)));
      expect(top(tester), _topInset);
      await goBack(tester);
      expect(header, findsNothing);
    });

    testWidgets('$name, aberta fora da vista não segura o voltar', (
      tester,
    ) async {
      await push(tester, home(sheet()));
      await raise(tester);
      tab.value = 1;
      await tester.pumpAndSettle();
      expect(header, findsOneWidget, reason: 'continua montada');

      await goBack(tester);
      expect(header, findsNothing);
      expect(find.text('torneio'), findsOneWidget);
    });

    testWidgets('$name, aberta fora da vista solta a leitura de tela', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await push(tester, home(sheet()));
      await raise(tester);
      expect(find.semantics.byLabel(RegExp('^Resultados')), findsOne);

      tab.value = 1;
      await tester.pumpAndSettle();
      expect(find.semantics.byLabel(RegExp('^Resultados')), findsNothing);
      expect(find.semantics.byLabel(RegExp('Ranking|Agora')), findsOne);

      tab.value = 0;
      await tester.pumpAndSettle();
      expect(top(tester), _topInset, reason: 'volta como estava');
      await goBack(tester);
      expect(top(tester), greaterThan(_topInset));
      semantics.dispose();
    });
  }
}
