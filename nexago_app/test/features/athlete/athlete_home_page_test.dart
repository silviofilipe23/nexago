import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/ui/nexa_skeleton.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/home_pile/home_pile_skeleton.dart';

import 'home_pile/athlete_home_page_test_support.dart';
import 'home_pile/home_pile_shelf_test_support.dart';

void main() {
  setUpAll(setUpShelfTests);

  testWidgets('skeleton da home não estoura em viewport baixo (landscape)', (
    tester,
  ) async {
    // O corpo do shell em landscape: mal cabe a pilha.
    tester.view.physicalSize = const Size(694, 393);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await pumpHomePage(tester, sources: homeLoading(), inShell: false);

    expect(find.byType(HomePileSkeleton), findsOneWidget);
    expect(find.byType(NexaSkeleton), findsWidgets);

    final overflows = <Object>[];
    for (;;) {
      final exception = tester.takeException();
      if (exception == null) break;
      overflows.add(exception);
    }
    expect(
      overflows,
      isEmpty,
      reason: 'o skeleton da home precisa caber (ou rolar) em altura curta',
    );
  });
}
