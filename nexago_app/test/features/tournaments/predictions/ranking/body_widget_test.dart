import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/layout/nexa_content_width.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/ranking/prediction_ranking_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_body.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_body_geometry.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_dock.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_lineup_sheet.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_rows.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_sheet_header.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_skeleton.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_stage.dart';

import 'ranking_test_support.dart';
import 'ranking_view_fixtures.dart';

const double _topInset = 59 + 12 + 44;

/// Palco em repouso no aparelho dos testes: o que sobra acima da cápsula
/// (658), tirando respiro, cabeçalho, a primeira linha com nota de empate (80)
/// e a barra do topo.
const double _stageBody = 658 - 12 - 72 - 80 - _topInset;

/// Rolagem que leva a folha do repouso à faixa.
const double _range = _stageBody - 72;

/// O mesmo sem linhas na lista: não há o que mostrar e o palco fica cheio.
const double _emptyRange = 412 - 72;

void main() {
  setUpAll(loadRankingFonts);

  final actions = <PredictionRankingActionKind>[];
  final opened = <String>[];
  setUp(() {
    actions.clear();
    opened.clear();
  });

  Widget body(PredictionRankingView view) => RankingBody(
    view: view,
    topInset: _topInset,
    bottomInset: 34,
    onAction: actions.add,
    onOpenPerson: opened.add,
    onOpenRules: () {},
  );

  Future<void> show(
    WidgetTester tester,
    PredictionRankingView view, {
    Size size = kRankingPhone,
    bool disableAnimations = false,
    double textScale = 1,
  }) async {
    await pumpRanking(
      tester,
      body(view),
      size: size,
      insets: kRankingPhoneInsets,
      disableAnimations: disableAnimations,
      textScale: textScale,
    );
    await tester.pumpAndSettle();
  }

  ScrollPosition position(WidgetTester tester) => tester
      .state<ScrollableState>(
        find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      )
      .position;
  RankingStage stage(WidgetTester tester) =>
      tester.widget(find.byType(RankingStage));
  RankingDock dock(WidgetTester tester) =>
      tester.widget(find.byType(RankingDock));
  RankingSheetHeader header(WidgetTester tester) =>
      tester.widget(find.byType(RankingSheetHeader));
  RankingRowsSliver rows(WidgetTester tester) =>
      tester.widget(find.byType(RankingRowsSliver));

  /// Arrasta devagar e solta parado: sem inércia.
  Future<void> dragAndRest(WidgetTester tester, Offset from, double dy) async {
    final gesture = await tester.startGesture(from);
    const steps = 20;
    for (var i = 0; i < steps; i++) {
      await gesture.moveBy(Offset(0, dy / steps));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump(const Duration(milliseconds: 200));
    await gesture.up();
    await tester.pumpAndSettle();
  }

  testWidgets('o palco encolhe com a rolagem, de 0 a 1', (tester) async {
    await show(tester, fixtureStandingsView());
    expect(stage(tester).collapse, 0);
    expect(header(tester).raised, isFalse);
    expect(
      tester.getTopLeft(find.byType(RankingSheetHeader)).dy,
      _topInset + _stageBody,
    );

    // Com o dedo na tela a folha para onde ele estiver.
    final gesture = await tester.startGesture(const Offset(195, 600));
    await gesture.moveBy(const Offset(0, -40));
    await gesture.moveBy(const Offset(0, -150));
    await tester.pump();
    expect(
      stage(tester).collapse,
      closeTo(position(tester).pixels / _range, 0.001),
    );
    expect(stage(tester).collapse, inExclusiveRange(0.3, 0.7));
    await gesture.up();
    await tester.pumpAndSettle();

    position(tester).jumpTo(900);
    await tester.pump();
    expect(stage(tester).collapse, 1);
    expect(header(tester).raised, isTrue);
    expect(
      tester.getTopLeft(find.byType(RankingSheetHeader)).dy,
      _topInset + 72,
    );
    expect(
      tester.getSize(find.byType(RankingStage)).height,
      _topInset + 72 + 24,
    );
  });

  testWidgets('com a folha presa, rolar a lista não refaz o palco', (
    tester,
  ) async {
    await show(tester, fixtureStandingsView());
    position(tester).jumpTo(_range + 50);
    await tester.pump();
    final pinned = stage(tester);

    for (final offset in [_range + 200, _range + 700, _range]) {
      position(tester).jumpTo(offset);
      await tester.pump();
      expect(stage(tester), same(pinned), reason: '$offset');
    }

    position(tester).jumpTo(_range - 10);
    await tester.pump();
    expect(stage(tester), isNot(same(pinned)));
  });

  testWidgets('do repouso à faixa e além do topo, o palco acompanha', (
    tester,
  ) async {
    await show(tester, fixtureStandingsView());
    final gesture = await tester.startGesture(const Offset(195, 600));
    await gesture.moveBy(const Offset(0, -40));
    var last = stage(tester);

    for (var i = 0; i < 4; i++) {
      await gesture.moveBy(const Offset(0, -40));
      await tester.pump();
      expect(stage(tester), isNot(same(last)));
      last = stage(tester);
    }
    await gesture.up();
    await tester.pumpAndSettle();

    position(tester).jumpTo(-30);
    // Antes de a mola devolver a folha ao repouso.
    await tester.pump();
    expect(
      tester.getSize(find.byType(RankingStage)).height,
      closeTo(_topInset + _stageBody + 30 + 24, 0.5),
    );
  });

  testWidgets('lista que encolhe com a folha presa atualiza a cápsula', (
    tester,
  ) async {
    final full = fixtureStandingsView();
    await show(tester, full);
    position(tester).jumpTo(1500);
    await tester.pump();
    expect(dock(tester).capsuleVisible, isTrue);

    await show(
      tester,
      PredictionRankingView(
        tournamentName: full.tournamentName,
        progressLine: full.progressLine,
        phase: full.phase,
        podium: full.podium,
        rows: full.rows.sublist(0, 5),
        viewer: full.viewer,
        action: full.action,
        totalPlayers: 8,
      ),
    );

    expect(position(tester).pixels, lessThan(1500));
    expect(dock(tester).capsuleVisible, isFalse);
  });

  testWidgets('soltar no meio assenta para o lado certo', (tester) async {
    await show(tester, fixtureStandingsView());

    // Pelo palco, que repassa o arrasto à folha.
    await dragAndRest(tester, const Offset(195, 400), -100);
    expect(position(tester).pixels, closeTo(0, 0.5));

    await dragAndRest(tester, const Offset(195, 400), -220);
    expect(position(tester).pixels, closeTo(_range, 0.5));

    // Pela lista.
    await dragAndRest(tester, const Offset(195, 500), 260);
    expect(position(tester).pixels, closeTo(0, 0.5));
  });

  testWidgets('com movimento reduzido assenta sem deslizar', (tester) async {
    await show(tester, fixtureStandingsView(), disableAnimations: true);

    position(tester).jumpTo(_range * 0.7);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));

    expect(position(tester).pixels, _range);
  });

  testWidgets('o título da folha sobe e desce', (tester) async {
    await show(tester, fixtureStandingsView());

    header(tester).onToggle();
    await tester.pumpAndSettle();
    expect(position(tester).pixels, _range);

    header(tester).onToggle();
    await tester.pumpAndSettle();
    expect(position(tester).pixels, 0);
  });

  testWidgets('a cápsula some enquanto a minha linha está à vista', (
    tester,
  ) async {
    await show(tester, fixtureStandingsView());
    expect(dock(tester).capsuleVisible, isTrue);

    header(tester).onToggle();
    await tester.pumpAndSettle();
    expect(dock(tester).capsuleVisible, isFalse);

    position(tester).jumpTo(1500);
    await tester.pump();
    expect(dock(tester).capsuleVisible, isTrue);
  });

  testWidgets('tocar na cápsula rola até a minha linha e a faz piscar', (
    tester,
  ) async {
    await show(tester, fixtureStandingsView());

    dock(tester).onCapsuleTap?.call();
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }

    expect(rows(tester).flashUserId, kFixtureViewerId);
    expect(dock(tester).capsuleVisible, isFalse);
    expect(position(tester).pixels, greaterThanOrEqualTo(_range));

    await tester.pump(const Duration(seconds: 2));
    expect(rows(tester).flashUserId, isNull);
    await tester.pumpAndSettle();
  });

  testWidgets('no pódio, a cápsula volta ao palco', (tester) async {
    await show(tester, fixtureStandingsView(viewerOnPodium: true));
    position(tester).jumpTo(1200);
    await tester.pump();

    dock(tester).onCapsuleTap?.call();
    await tester.pumpAndSettle();

    expect(position(tester).pixels, 0);
  });

  testWidgets('na largada mostra as regras e quem já entrou', (tester) async {
    await show(tester, fixtureLineupView());

    expect(find.byType(RankingSheetHeader), findsNothing);
    expect(find.byType(RankingLineupIntro), findsOneWidget);
    expect(find.byType(RankingLineupListSliver), findsOneWidget);
    // Quem ainda não palpitou não tem linha para onde ir.
    expect(dock(tester).onCapsuleTap, isNull);

    stage(tester).onShowLineup?.call();
    await tester.pumpAndSettle();
    expect(position(tester).pixels, greaterThan(300));
  });

  testWidgets('a introdução da largada cabe no espaço reservado a ela', (
    tester,
  ) async {
    await show(tester, fixtureLineupView());

    final intro = tester.getSize(find.byType(RankingLineupIntro)).height;

    expect(intro, lessThanOrEqualTo(RankingBodyGeometry.lineupIntro));
    expect(intro, closeTo(RankingBodyGeometry.lineupIntro, 4));
  });

  testWidgets('o esqueleto repousa onde a tela pronta repousa', (tester) async {
    await pumpRanking(
      tester,
      const RankingSkeleton(topInset: _topInset, bottomInset: 34),
      insets: kRankingPhoneInsets,
    );

    // A primeira linha comum tem 64, sem os 16 da nota de empate.
    expect(
      tester.getTopLeft(find.byType(NexaContentWidth)).dy,
      _topInset + _stageBody + 16,
    );
  });

  testWidgets('em disputa não há atalho para quem já entrou', (tester) async {
    await show(tester, fixtureStandingsView());
    expect(stage(tester).onShowLineup, isNull);
  });

  testWidgets('os toques chegam a quem montou', (tester) async {
    await show(tester, fixtureStandingsView());

    dock(tester).onAction();
    stage(tester).onOpenPerson('rafa');
    rows(tester).onOpenPerson('caio');

    expect(actions, [PredictionRankingActionKind.givePicks]);
    expect(opened, ['rafa', 'caio']);
  });

  testWidgets('dados novos não mexem na rolagem', (tester) async {
    await show(tester, fixtureStandingsView());
    position(tester).jumpTo(700);
    await tester.pump();

    await show(tester, fixtureStandingsView(viewerOnPodium: true));

    expect(position(tester).pixels, 700);
    expect(stage(tester).collapse, 1);
  });

  testWidgets('lista vazia ainda deixa a folha subir até a faixa', (
    tester,
  ) async {
    await show(tester, fixtureShortStandingsView());

    header(tester).onToggle();
    await tester.pumpAndSettle();

    expect(position(tester).pixels, closeTo(_emptyRange, 0.5));
  });

  for (final size in const [Size(320, 568), Size(390, 844), Size(820, 1180)]) {
    for (final (name, view) in [
      ('em disputa', fixtureStandingsView()),
      ('com dois', fixtureShortStandingsView()),
      ('na largada', fixtureLineupView()),
      ('vazio', fixtureLineupView(inside: 0)),
    ]) {
      testWidgets('$name não estoura em ${size.width}x${size.height}', (
        tester,
      ) async {
        await show(tester, view, size: size, textScale: 1.3);
        expect(tester.takeException(), isNull);

        position(tester).jumpTo(position(tester).maxScrollExtent);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('no tablet a lista fica centrada', (tester) async {
    await show(tester, fixtureStandingsView(), size: const Size(820, 1180));

    final rect = tester.getRect(find.byType(RankingSheetHeader));
    expect(rect.width, 560);
    expect(rect.center.dx, 410);
    expect(tester.getSize(find.byType(RankingStage)).width, 820);
  });
}
