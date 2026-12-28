import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/home_pile/home_pile_upcoming.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_all_clear.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_error.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_skeleton.dart';

import 'home_pile_stack_test_support.dart';
import 'home_pile_test_support.dart';

/// Tudo em dia, esqueleto e erro: o que ocupa o lugar da pilha.
void main() {
  setUpAll(setUpHomePileStackTests);

  late List<HomePileUpcomingRow> rows;
  setUp(() {
    rows = buildHomePileUpcoming([pileBookingCard(), pileTrainingCard()]);
  });

  testWidgets('tudo em dia mostra o próximo e abre a linha tocada', (
    tester,
  ) async {
    setHomePileSurface(tester);
    final tapped = <String>[];
    await pumpPileArea(
      tester,
      HomePileAllClear(
        headline: homePileUpcomingHeadline(rows),
        rows: rows,
        onRowTap: (row) => tapped.add(row.id),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tudo em dia'), findsOneWidget);
    expect(find.text('Próximo: hoje, 19:00'), findsOneWidget);
    await tester.tap(find.text('Arena Pé na Areia'));
    expect(tapped, ['booking:b1']);
    await tester.pumpAndSettle();
  });

  testWidgets('com reduzir movimento, tudo em dia já nasce pronto', (
    tester,
  ) async {
    setHomePileSurface(tester);
    await pumpPileArea(
      tester,
      HomePileAllClear(headline: 'x', rows: rows, onRowTap: (_) {}),
      still: true,
    );
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('erro mostra a mensagem e tenta de novo', (tester) async {
    setHomePileSurface(tester);
    var retries = 0;
    await pumpPileArea(
      tester,
      HomePileError(message: 'Sem conexão.', onRetry: () => retries++),
    );
    expect(find.text('Sem conexão.'), findsOneWidget);
    await tester.tap(find.text('Tentar de novo'));
    expect(retries, 1);
    await tester.pumpAndSettle();
  });

  for (final brightness in Brightness.values) {
    testWidgets('320×568 com letra 1,3× não estoura (${brightness.name})', (
      tester,
    ) async {
      setHomePileSurface(tester, size: const Size(320, 568), textScale: 1.3);
      for (final child in [
        HomePileAllClear(
          headline: homePileUpcomingHeadline(rows),
          rows: rows,
          onRowTap: (_) {},
        ),
        const HomePileSkeleton(),
        HomePileError(
          message: 'Sem conexão. Confira a internet e tente de novo.',
          onRetry: () {},
        ),
      ]) {
        await pumpPileArea(tester, child, brightness: brightness);
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
      }
    });
  }
}
