import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ranking_test_support.dart';

/// Monta um botão e abre a folha por ele.
///
/// A folha vive no Navigator da raiz, acima do `MediaQuery` de [pumpRanking]:
/// área segura, escala de texto e movimento reduzido vão pela própria view.
Future<void> openRankingSheet(
  WidgetTester tester,
  void Function(BuildContext context) open, {
  Size size = kRankingPhone,
  double textScale = 1,
  bool disableAnimations = false,
}) async {
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      FakeAccessibilityFeatures(disableAnimations: disableAnimations);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  await pumpRanking(
    tester,
    Builder(
      builder: (context) => Center(
        child: TextButton(
          onPressed: () => open(context),
          child: const Text('abrir'),
        ),
      ),
    ),
    size: size,
    disableAnimations: disableAnimations,
  );
  await tester.tap(find.text('abrir'));
}
