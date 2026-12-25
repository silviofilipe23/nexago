import 'dart:io';

import 'package:flutter/material.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:flutter_test/flutter_test.dart';

import 'stage_view_fixtures.dart';

/// Só gera imagem, para comparar com o desenho aprovado:
/// `STAGE_SHOTS=<pasta> flutter test <este arquivo>`.
void main() {
  final folder = Platform.environment['STAGE_SHOTS'];

  setUpAll(loadStageFonts);

  for (final brightness in Brightness.values) {
    final theme = brightness == Brightness.dark ? 'escuro' : 'claro';

    testWidgets('capturas do palco no tema $theme', (tester) async {
      Future<void> shoot(String name) =>
          saveStageShot(tester, '$folder/palco-$name-$theme.png');

      await pumpStage(
        tester,
        pages: [livePage, liveBestOfThreePage],
        brightness: brightness,
      );
      await shoot('meio');

      await tester.drag(find.byType(PageView), const Offset(-300, 0));
      await tester.pumpAndSettle();
      await shoot('nome-longo');
      await tester.pumpWidget(const SizedBox.shrink());

      await pumpStage(
        tester,
        pages: [liveBestOfThreePage, livePage],
        at: (_) => 0,
        brightness: brightness,
      );
      await shoot('baixo');

      await pumpStage(
        tester,
        pages: [livePage, liveBestOfThreePage],
        strip: [stripCard(9), stripCard(10)],
        at: (m) => m.highOffset,
        brightness: brightness,
      );
      await shoot('alto');

      await pumpStage(
        tester,
        pages: [goldPage],
        at: (_) => 0,
        brightness: brightness,
      );
      await shoot('ouro');
      await pumpStage(tester, pages: [goldPage], brightness: brightness);
      await shoot('ouro-meio');

      await pumpStage(
        tester,
        pages: [clockPage, clockWithoutChancePage],
        brightness: brightness,
      );
      await shoot('relogio');
      await pumpStage(
        tester,
        pages: [clockPage, clockWithoutChancePage],
        at: (_) => 0,
        brightness: brightness,
      );
      await shoot('relogio-baixo');
      await pumpStage(
        tester,
        pages: [donePage, pendingPinnedPage],
        brightness: brightness,
      );
      await shoot('encerrado');
      await pumpStage(
        tester,
        pages: [liveBestOfThreePage, livePage],
        metrics: metricsFor(size: const Size(320, 844)),
        at: (_) => 0,
        brightness: brightness,
      );
      await shoot('baixo-320');
      await pumpStage(
        tester,
        pages: [livePage, liveBestOfThreePage],
        strip: [
          stripCard(9),
          stripCard(10, tone: ScoreboardStripTone.gold, isWide: true),
          stripCard(11, tone: ScoreboardStripTone.mine),
        ],
        metrics: metricsFor(size: const Size(430, 932)),
        at: (m) => m.highOffset,
        brightness: brightness,
      );
      await shoot('alto-tres');
    }, skip: folder == null);
  }
}
