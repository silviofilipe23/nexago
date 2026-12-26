import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/duel/prediction_duel_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_palette.dart';

import '../ranking/ranking_test_support.dart';
import 'stage_fixtures.dart';

void main() {
  setUpAll(loadRankingFonts);

  Future<StageHostState> pumpStage(
    WidgetTester tester,
    PredictionDuelView view, {
    double width = 390,
  }) async {
    await pumpRanking(
      tester,
      StageHost(view: view, obeys: false),
      size: Size(width, 844),
    );
    await tester.pump(const Duration(seconds: 1));
    return tester.state(find.byType(StageHost));
  }

  Color? colorOf(WidgetTester tester, String text) =>
      tester.widget<Text>(find.text(text)).style?.color;

  group('pé', () {
    testWidgets('com a dica, "Pular" passa e voltar fica desligado', (
      tester,
    ) async {
      final host = await pumpStage(tester, stageView());

      await tester.tap(find.bySemanticsLabel('Jogo anterior'));
      await tester.tap(find.text('Pular'));

      expect(find.text('Toque em quem vence'), findsOneWidget);
      expect(find.text('Trava quando o jogo começar'), findsOneWidget);
      expect(host.calls, ['next']);
    });

    testWidgets('com palpite, só a seta segue', (tester) async {
      final host = await pumpStage(
        tester,
        stageView(index: 2, footer: stageSavedFooter),
      );

      expect(find.text('Pular'), findsNothing);
      await tester.tap(find.bySemanticsLabel('Próximo jogo'));
      await tester.tap(find.bySemanticsLabel('Jogo anterior'));

      expect(host.calls, ['next', 'back']);
    });

    testWidgets('"Você foi de…" leva ao jogo palpitado', (tester) async {
      final host = await pumpStage(
        tester,
        stageView(index: 1, footer: stageUndoFooter),
      );

      expect(find.text('Quem leva o título?'), findsNothing);
      await tester.tap(find.text('Você foi de Lu e Pri'));

      expect(host.calls, ['goTo:semi']);
    });

    testWidgets('com tudo palpitado há um botão só', (tester) async {
      final host = await pumpStage(
        tester,
        stageView(index: 1, footer: stageFinishFooter),
      );

      expect(find.bySemanticsLabel('Jogo anterior'), findsNothing);
      expect(find.bySemanticsLabel('Próximo jogo'), findsNothing);
      await tester.tap(find.text('Torcer nos 2 ao vivo'));

      expect(host.calls, ['finish']);
    });

    testWidgets('ao vivo, na frente é verde com a seta para cima', (
      tester,
    ) async {
      await pumpStage(
        tester,
        stageView(games: [stageLive], footer: stageAheadFooter),
      );

      expect(colorOf(tester, 'Você está na frente'), RankingPalette.up);
      expect(find.byIcon(Icons.arrow_upward_rounded), findsOneWidget);
    });

    testWidgets('ao vivo, atrás é apoio com a seta para baixo', (tester) async {
      await pumpStage(
        tester,
        stageView(games: [stageLive2], footer: stageBehindFooter),
      );

      expect(colorOf(tester, 'Você está atrás'), RankingPalette.softInk);
      expect(find.byIcon(Icons.arrow_downward_rounded), findsOneWidget);
    });

    testWidgets('em 320 "Pular" vira seta e mantém o rótulo falado', (
      tester,
    ) async {
      final host = await pumpStage(tester, stageView(), width: 320);

      expect(find.text('Pular'), findsNothing);
      await tester.tap(find.bySemanticsLabel('Pular este jogo sem palpitar'));

      expect(host.calls, ['next']);
    });
  });

  testWidgets('fila de um jogo só não tem voltar nem avançar', (tester) async {
    await pumpStage(tester, stageView(games: [stageSemi]));

    expect(find.text('Toque em quem vence'), findsOneWidget);
    expect(tester.getCenter(find.text('Toque em quem vence')).dx, 195);
    expect(find.bySemanticsLabel('Jogo anterior'), findsNothing);
    expect(find.text('Pular'), findsNothing);
    expect(find.bySemanticsLabel('Pular este jogo sem palpitar'), findsNothing);
  });

  group('título', () {
    testWidgets('"Ver os 4" abre a lista e "?" abre as regras', (tester) async {
      final host = await pumpStage(tester, stageView());

      await tester.tap(find.text('Ver os 4'));
      await tester.tap(find.bySemanticsLabel('Como pontuar'));

      expect(host.calls, ['queue', 'rules']);
    });
  });

  group('segmentos', () {
    testWidgets('têm 44 de alvo e levam ao jogo', (tester) async {
      final host = await pumpStage(tester, stageView());
      final segment = find.bySemanticsLabel('Segmento picked');
      final area = tester.getRect(segment);

      await tester.tapAt(area.topCenter + const Offset(0, 1));
      await tester.tapAt(Offset(60, area.bottom - 1));

      expect(area.height, 44);
      expect(host.calls, ['goTo:picked', 'goTo:semi']);
    });

    testWidgets('o jogo em cena é mais largo e se diz selecionado', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpStage(tester, stageView());

      final current = find.bySemanticsLabel('Segmento semi');
      final other = find.bySemanticsLabel('Segmento men');

      expect(
        tester.getSize(current).width,
        closeTo(tester.getSize(other).width * 2.2, 0.1),
      );
      expect(
        tester.getSemantics(current),
        isSemantics(isSelected: true, isButton: true, hasTapAction: true),
      );
      handle.dispose();
    });

    testWidgets('jogo ao vivo é vermelho e a final palpitada, dourada', (
      tester,
    ) async {
      await pumpStage(
        tester,
        stageView(
          games: [
            stageLive,
            stageGame('gold', isFinal: true, pick: PredictionDuelSide.a),
          ],
          footer: stageAheadFooter,
        ),
      );

      Finder fill(String id, Color color) => find.descendant(
        of: find.bySemanticsLabel('Segmento $id'),
        matching: find.byWidgetPredicate(
          (widget) => widget is ColoredBox && widget.color == color,
        ),
      );

      expect(fill('live', DuelPalette.live), findsOneWidget);
      expect(fill('gold', DuelPalette.finalInk), findsOneWidget);
    });

    testWidgets('fila longa agrupada por horário cabe na largura', (
      tester,
    ) async {
      final host = await pumpStage(
        tester,
        stageView(segments: stageHourSegments(14)),
        width: 320,
      );

      final last = find.bySemanticsLabel('Jogos do horário 13');
      await tester.tap(last);

      expect(tester.getRect(last).right, closeTo(302, 0.1));
      expect(host.calls, ['goTo:hour13']);
    });
  });
}
