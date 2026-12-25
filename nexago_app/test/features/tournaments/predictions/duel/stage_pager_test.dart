import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/duel/prediction_duel_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_court.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_stage_page.dart';

import '../ranking/ranking_test_support.dart';
import 'stage_fixtures.dart';

/// Um ponto da legenda: fora da quadra, dentro do pager.
const Offset _onLegend = Offset(195, kStageTop + 95);

Finder _page(String matchId) => find.byWidgetPredicate(
  (widget) => widget is DuelStagePage && widget.game.matchId == matchId,
);

StageHostState _host(WidgetTester tester) =>
    tester.state(find.byType(StageHost));

/// Os jogos à vista, da esquerda para a direita, e onde cada um está.
Map<String, double> _visible(WidgetTester tester) => {
  for (final element in find.byType(DuelStagePage).evaluate())
    (element.widget as DuelStagePage).game.matchId: tester
        .getTopLeft(find.byWidget(element.widget))
        .dx,
};

void main() {
  setUpAll(loadRankingFonts);

  Future<StageHostState> pumpStage(
    WidgetTester tester, {
    PredictionDuelView? view,
    bool obeys = true,
    bool still = false,
  }) async {
    await pumpRanking(
      tester,
      StageHost(view: view ?? stageView(), obeys: obeys),
      disableAnimations: still,
    );
    await tester.pump(const Duration(seconds: 1));
    return _host(tester);
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('arrastar para a esquerda pede o jogo seguinte, uma vez só', (
    tester,
  ) async {
    final host = await pumpStage(tester);

    await tester.timedDragFrom(
      _onLegend,
      const Offset(-150, 0),
      const Duration(milliseconds: 600),
    );
    await settle(tester);

    expect(host.calls, ['goTo:final']);
    expect(_visible(tester), {'final': 0});
  });

  testWidgets('deslizar curto e rápido também troca de jogo', (tester) async {
    final host = await pumpStage(tester, view: stageView(index: 1));

    await tester.timedDragFrom(
      _onLegend,
      const Offset(45, 0),
      const Duration(milliseconds: 60),
      frequency: 120,
    );
    await settle(tester);

    expect(host.calls, ['goTo:semi']);
  });

  testWidgets('arrasto curto e lento volta para o mesmo jogo', (tester) async {
    final host = await pumpStage(tester);

    await tester.timedDragFrom(
      _onLegend,
      const Offset(-45, 0),
      const Duration(milliseconds: 600),
    );
    await settle(tester);

    expect(host.calls, isEmpty);
    expect(_visible(tester), {'semi': 0});
  });

  testWidgets('nas pontas a quadra resiste e não pede jogo', (tester) async {
    final host = await pumpStage(tester);

    final gesture = await tester.startGesture(_onLegend);
    await gesture.moveBy(const Offset(20, 0));
    await gesture.moveBy(const Offset(200, 0));
    await tester.pump();
    final pulled = _visible(tester)['semi']!;
    await gesture.up();
    await settle(tester);

    expect(pulled, inInclusiveRange(1, 80));
    expect(host.calls, isEmpty);
    expect(_visible(tester), {'semi': 0});
  });

  testWidgets('avanço automático anima até o jogo sem chamar onGoTo', (
    tester,
  ) async {
    final host = await pumpStage(tester);

    host.showIndex(1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    final midway = _visible(tester);
    await settle(tester);

    expect(midway.keys, containsAll(['semi', 'final']));
    expect(_visible(tester), {'final': 0});
    expect(host.calls, isEmpty);
  });

  testWidgets('salto longo mostra só o jogo de saída e o de chegada', (
    tester,
  ) async {
    final host = await pumpStage(tester);

    host.showIndex(3);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));

    expect(_visible(tester).keys, unorderedEquals(['semi', 'men']));
    await settle(tester);
    expect(_visible(tester), {'men': 0});
    expect(host.calls, isEmpty);
  });

  testWidgets('mudar de destino no meio da virada termina no último pedido', (
    tester,
  ) async {
    final host = await pumpStage(tester);

    host.showIndex(1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    host.showIndex(3);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    host.showIndex(0);
    await settle(tester);

    expect(_visible(tester), {'semi': 0});
    expect(host.calls, isEmpty);
  });

  testWidgets('sem animações a troca é direta', (tester) async {
    final host = await pumpStage(tester, still: true);

    host.showIndex(2);
    await tester.pump();

    expect(_visible(tester), {'picked': 0});
    expect(host.calls, isEmpty);
  });

  for (final still in [false, true]) {
    testWidgets(
      'pedido que a seção recusa volta ao jogo em cena (sem animação: $still)',
      (tester) async {
        final host = await pumpStage(tester, obeys: false, still: still);

        await tester.timedDragFrom(
          _onLegend,
          const Offset(-150, 0),
          const Duration(milliseconds: 600),
        );
        await settle(tester);
        await settle(tester);

        expect(host.calls, ['goTo:final']);
        expect(_visible(tester), {'semi': 0});
      },
    );
  }

  testWidgets('jogo que sai da fila antes do atual não move a quadra', (
    tester,
  ) async {
    final host = await pumpStage(tester, view: stageView(index: 2));

    host.show(stageView(games: stageQueue.sublist(1), index: 1));
    await tester.pump();

    expect(_visible(tester), {'picked': 0});
    await settle(tester);
    expect(_visible(tester), {'picked': 0});
    expect(host.calls, isEmpty);
  });

  testWidgets('jogo em cena que some dá lugar ao novo, no lugar', (
    tester,
  ) async {
    final host = await pumpStage(tester);

    host.show(stageView(games: [stageLive, stageLive2]));
    await settle(tester);

    expect(_visible(tester), {'live': 0});
  });

  testWidgets('fila que esvazia e volta não quebra o palco', (tester) async {
    final host = await pumpStage(tester, view: stageView(index: 3));

    host.show(
      stageView(
        games: const [],
        emptyStage: const PredictionDuelEmptyStage(
          title: 'Nenhum jogo aberto',
          body: 'Volte mais tarde.',
        ),
      ),
    );
    await settle(tester);
    expect(find.text('Nenhum jogo aberto'), findsOneWidget);
    host.show(stageView(index: 1));
    await settle(tester);

    expect(_visible(tester), {'final': 0});
  });

  testWidgets('a quadra entrega o palpite com o jogo dela', (tester) async {
    final host = await pumpStage(tester);

    final court = tester.widget<DuelCourt>(
      find.descendant(of: _page('semi'), matching: find.byType(DuelCourt)),
    );
    court.onPick!(PredictionDuelSide.b);

    expect(host.calls, ['pick:semi:b']);
  });

  testWidgets('arrastar de lado sobre a quadra troca de jogo sem palpitar', (
    tester,
  ) async {
    final host = await pumpStage(tester);
    final court = tester.getRect(find.byType(DuelCourt).first);

    await tester.timedDragFrom(
      court.topLeft + const Offset(300, 70),
      const Offset(-150, 0),
      const Duration(milliseconds: 600),
    );
    await settle(tester);

    expect(host.calls, ['goTo:final']);
  });

  testWidgets('puxar a bola palpita e não troca de jogo', (tester) async {
    final host = await pumpStage(tester);
    final court = tester.getRect(find.byType(DuelCourt).first);
    // A bola fica sobre a rede, um pouco acima do meio.
    final ball = Offset(court.center.dx, court.top + court.height * 0.43);

    await tester.timedDragFrom(
      ball,
      const Offset(70, 90),
      const Duration(milliseconds: 600),
    );
    await settle(tester);

    expect(host.calls, ['pick:semi:b']);
    expect(_visible(tester), {'semi': 0});
  });

  testWidgets('a dica só chega à quadra em cena', (tester) async {
    await pumpStage(tester, view: stageView(index: 1, showHint: true));

    final hints = {
      for (final court in tester.widgetList<DuelCourt>(
        find.byType(DuelCourt, skipOffstage: false),
      ))
        court.game.matchId: court.showHint,
    };

    expect(hints, {'semi': false, 'final': true, 'picked': false});
  });

  testWidgets('palpitar vibra uma vez só', (tester) async {
    final haptics = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') haptics.add(call);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final host = await pumpStage(tester);
    final court = tester.getRect(find.byType(DuelCourt).first);

    await tester.tapAt(court.topCenter + const Offset(0, 40));
    await settle(tester);

    expect(host.calls, ['pick:semi:a']);
    expect(haptics, hasLength(1));
  });

  testWidgets('jogo ao vivo não aceita palpite', (tester) async {
    await pumpStage(
      tester,
      view: stageView(games: [stageLive], footer: stageAheadFooter),
    );

    final court = tester.widget<DuelCourt>(find.byType(DuelCourt));

    expect(court.onPick, isNull);
    expect(court.onLockedTap, isNotNull);
  });

  testWidgets('toque durante a virada não palpita no jogo que entra', (
    tester,
  ) async {
    final host = await pumpStage(tester);

    host.showIndex(1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    await tester.tapAt(const Offset(195, 300));
    await settle(tester);

    expect(host.calls, isEmpty);
  });
}
