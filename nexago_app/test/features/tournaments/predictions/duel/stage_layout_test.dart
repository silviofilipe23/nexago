import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/duel/prediction_duel_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_court.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_footer.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_segments.dart';

import '../ranking/ranking_test_support.dart';
import 'stage_fixtures.dart';

void main() {
  setUpAll(loadRankingFonts);

  Future<void> pumpStage(
    WidgetTester tester,
    PredictionDuelView view, {
    Size size = kRankingPhone,
    double top = kStageTop,
    double bottom = kStageBottom,
    double textScale = 1,
  }) async {
    await pumpRanking(
      tester,
      StageHost(view: view, topInset: top, bottomInset: bottom),
      size: size,
      textScale: textScale,
    );
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('no iPhone comum o pé termina antes da folha', (tester) async {
    await pumpStage(tester, stageView());

    final court = tester.getRect(find.byType(DuelCourt));
    final footer = tester.getRect(find.byType(DuelFooter));

    expect(court.width, 390);
    expect(court.height, closeTo(360, 1));
    expect(footer.top, greaterThan(court.bottom));
    expect(footer.bottom, lessThanOrEqualTo(844 - kStageBottom));
  });

  final views = {
    'dica': stageView(title: 'Faltam 12 palpites', scope: 'Ver os 12'),
    'desfazer': stageView(index: 1, footer: stageUndoFooter),
    'gravado': stageView(index: 2, footer: stageSavedFooter),
    'botão único': stageView(index: 1, footer: stageFinishFooter),
    'ao vivo': stageView(
      games: [stageLive, ...stageQueue],
      title: 'Agora é torcer',
      scope: 'Ver todos',
      footer: stageAheadFooter,
    ),
    'categoria': stageView(
      title: 'Categoria em dia',
      scope: 'Masculino Intermediário Avançado',
      segments: stageHourSegments(16),
    ),
    'vazio': stageView(
      games: const [],
      emptyStage: const PredictionDuelEmptyStage(
        title: 'Nenhum jogo aberto',
        body: 'Quando a próxima rodada for definida, ela aparece aqui.',
      ),
    ),
  };
  final screens = {
    '320 × 568': (kStageSmall, kStageSmallTop, kStageSmallBottom),
    '320 × 568 no Focus': (
      kStageSmall,
      kStageSmallTop,
      kStageSmallBottom + kStageFocusExtra,
    ),
    '360 × 640': (const Size(360, 640), 80.0, 140.0),
    '360 × 640 no Focus': (const Size(360, 640), 80.0, 228.0),
    '390 × 844': (kRankingPhone, kStageTop, kStageBottom),
    '390 × 844 no Focus': (
      kRankingPhone,
      kStageTop,
      kStageBottom + kStageFocusExtra,
    ),
    '430 × 932': (const Size(430, 932), kStageTop, kStageBottom),
    '820 × 1180': (const Size(820, 1180), 80.0, 160.0),
    '844 × 390 deitado': (const Size(844, 390), 56.0, 160.0),
  };
  for (final MapEntry(key: screen, value: (size, top, bottom))
      in screens.entries) {
    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets('nada estoura em $screen com fonte $scale', (tester) async {
        for (final MapEntry(key: name, value: view) in views.entries) {
          await pumpStage(
            tester,
            view,
            size: size,
            top: top,
            bottom: bottom,
            textScale: scale,
          );
          expect(tester.takeException(), isNull, reason: name);
          for (final court in find.byType(DuelCourt).evaluate()) {
            expect(
              court.size!.height,
              greaterThanOrEqualTo(DuelStageMetrics.courtFloor),
              reason: name,
            );
          }
          await tester.pumpWidget(const SizedBox());
        }
      });
    }
  }

  testWidgets('título longo encolhe e "Ver os 12" fica inteiro', (
    tester,
  ) async {
    await pumpStage(
      tester,
      stageView(title: 'Faltam 12 palpites', scope: 'Ver os 12'),
      size: kStageSmall,
      top: kStageSmallTop,
      bottom: kStageSmallBottom,
      textScale: 1.3,
    );

    final scope = tester.renderObject<RenderBox>(find.text('Ver os 12'));

    expect(
      scope.size.width,
      closeTo(scope.getMaxIntrinsicWidth(double.infinity), 1),
    );
    expect(
      tester.getRect(find.text('Faltam 12 palpites')).right,
      lessThan(tester.getRect(find.text('Ver os 12')).left),
    );
  });

  testWidgets('no menor aparelho em Focus o pé cabe sem rolar', (tester) async {
    const bottom = kStageSmallBottom + kStageFocusExtra;
    await pumpStage(
      tester,
      stageView(index: 1),
      size: kStageSmall,
      top: kStageSmallTop,
      bottom: bottom,
    );

    expect(find.text('Final, Misto Livre'), findsOneWidget);
    expect(find.text('Quadra Central, previsto 17:00'), findsNothing);
    expect(
      find.bySemanticsLabel(RegExp('previsto 17:00')),
      findsOneWidget,
      reason: 'o leitor de tela continua dizendo onde e quando',
    );
    expect(
      tester.getRect(find.byType(DuelFooter)).bottom,
      lessThanOrEqualTo(kStageSmall.height - bottom),
    );
    expect(
      tester
          .state<ScrollableState>(
            find.descendant(
              of: find.byType(StageHost),
              matching: find.byType(Scrollable),
            ),
          )
          .position
          .maxScrollExtent,
      0,
    );
  });

  testWidgets('com fonte ampliada no menor Focus o palco rola até o pé', (
    tester,
  ) async {
    const bottom = kStageSmallBottom + kStageFocusExtra;
    await pumpStage(
      tester,
      stageView(),
      size: kStageSmall,
      top: kStageSmallTop,
      bottom: bottom,
      textScale: 1.3,
    );

    await tester.dragFrom(const Offset(160, 150), const Offset(0, -200));
    await tester.pump(const Duration(seconds: 1));

    expect(
      tester.getRect(find.byType(DuelFooter)).bottom,
      lessThanOrEqualTo(kStageSmall.height - bottom),
    );
  });

  for (final (name, size, top, bottom) in [
    ('320 × 568', kStageSmall, kStageSmallTop, kStageSmallBottom),
    ('375 × 667', const Size(375, 667), 76.0, 140.0),
    ('390 × 844', kRankingPhone, kStageTop, kStageBottom),
  ]) {
    testWidgets('em $name o último segmento responde até a pílula e o "?"', (
      tester,
    ) async {
      await pumpStage(
        tester,
        stageView(),
        size: size,
        top: top,
        bottom: bottom,
      );
      final host = tester.state<StageHostState>(find.byType(StageHost));
      final segment = tester.getRect(find.bySemanticsLabel('Segmento men'));
      final help = tester.getRect(find.bySemanticsLabel('Como pontuar'));

      for (final y in [top + 1, help.top - 1]) {
        await tester.tapAt(Offset(segment.left + 4, y));
        await tester.tapAt(Offset(segment.right - 4, y));
      }
      await tester.pump(const Duration(seconds: 1));

      expect(host.calls, List.filled(4, 'goTo:men'));
      expect(help.top - top, greaterThanOrEqualTo(24));
      expect(help.size, const Size(44, 44));
    });
  }

  testWidgets('tablet: a quadra fica na coluna central', (tester) async {
    await pumpStage(
      tester,
      stageView(),
      size: const Size(820, 1180),
      top: 80,
      bottom: 160,
    );

    final court = tester.getRect(find.byType(DuelCourt));

    expect(court.width, 560);
    expect(court.center.dx, 410);
  });

  testWidgets('palco vazio troca segmentos, quadra e pé pelo recado', (
    tester,
  ) async {
    await pumpStage(tester, views['vazio']!);

    expect(find.text('Nenhum jogo aberto'), findsOneWidget);
    expect(find.byType(DuelSegments), findsNothing);
    expect(find.byType(DuelCourt), findsNothing);
    expect(find.byType(DuelFooter), findsNothing);
    expect(find.text('Ver os 4'), findsNothing);
    expect(find.bySemanticsLabel('Como pontuar'), findsOneWidget);
  });

  testWidgets('palco vazio por filtro mantém a saída pela lista', (
    tester,
  ) async {
    await pumpStage(
      tester,
      stageView(
        games: const [],
        scope: 'Misto Livre',
        emptyStage: const PredictionDuelEmptyStage(
          title: 'Nenhum jogo aberto',
          body: 'Nada nesta categoria.',
        ),
        groups: const [PredictionDuelQueueGroup(label: '15:40', games: [])],
      ),
    );

    await tester.tap(find.text('Misto Livre'));

    expect(tester.state<StageHostState>(find.byType(StageHost)).calls, [
      'queue',
    ]);
  });
}
