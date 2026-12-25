import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_ranking/ranking_stage_layout.dart';

const double _inset = 56;

/// O palco como a página o monta: a altura encolhe junto com o avanço.
RankingStageLayout _layout({
  double width = 390,
  double body = RankingMetrics.stageBody,
  double t = 0,
}) {
  final now = body + (RankingMetrics.stageStrip - body) * t;
  return RankingStageLayout(
    size: Size(width, _inset + now + RankingMetrics.sheetCorner),
    topInset: _inset,
    collapse: t,
  );
}

void main() {
  test('em repouso reproduz as posições do protótipo', () {
    final layout = _layout();

    final first = layout.spot(place: 1, tier: 0);
    final second = layout.spot(place: 2, tier: 1);

    expect(first.left, 124);
    expect(first.width, 142);
    expect(first.discSize, 80);
    // FULL 468 - TOP_STEP 216 - DISC 80 + SINK 8.
    expect(first.discTop, closeTo(180, 0.01));
    expect(first.blockTop, closeTo(252, 0.01));
    expect(second.left, 0);
    expect(second.discTop, closeTo(242, 0.01));
  });

  test('cada queda de pontos desce o degrau; empate fica na mesma altura', () {
    final layout = _layout();

    expect(layout.stepHeight(0), 216);
    expect(layout.stepHeight(1), 172);
    expect(layout.stepHeight(2), 144);
    expect(
      layout.spot(place: 2, tier: 1).blockTop,
      layout.spot(place: 3, tier: 1).blockTop,
    );
  });

  test('palco baixo encolhe os degraus na proporção', () {
    final layout = _layout(body: RankingMetrics.minStageBody);
    const scale = RankingMetrics.minStageBody / RankingMetrics.stageBody;

    expect(layout.stepHeight(0), closeTo(216 * scale, 0.01));
    expect(layout.stepHeight(2), closeTo(144 * scale, 0.01));
  });

  test('larguras seguem o aparelho e param no máximo do tablet', () {
    for (final width in [320.0, 390.0]) {
      final layout = _layout(width: width);
      final third = layout.spot(place: 3, tier: 2);
      expect(layout.spot(place: 2, tier: 1).left, 0);
      expect(third.left + third.width, closeTo(width, 0.01));
    }

    final tablet = _layout(width: 1024);
    final second = tablet.spot(place: 2, tier: 1);
    final third = tablet.spot(place: 3, tier: 2);
    expect(second.left, (1024 - RankingMetrics.maxContentWidth) / 2);
    expect(
      third.left + third.width - second.left,
      closeTo(RankingMetrics.maxContentWidth, 0.01),
    );
  });

  test('a altura de repouso não muda enquanto o palco encolhe', () {
    for (final body in [RankingMetrics.minStageBody, 320.0, 412.0]) {
      for (final t in [0.0, 0.1, 0.37, 0.8]) {
        expect(
          _layout(body: body, t: t).restBody,
          body,
          reason: '$body $t',
        );
      }
    }
  });

  test('encolhido, os três rostos assentam na faixa', () {
    for (final body in [RankingMetrics.minStageBody, 320.0, 412.0]) {
      final layout = _layout(body: body, t: 1);
      for (final (place, tier) in [(1, 0), (2, 1), (3, 2)]) {
        final spot = layout.spot(place: place, tier: tier);
        expect(spot.discSize, 36);
        expect(spot.discTop, _inset + 20);
        expect(spot.discLeft, 0);
      }
    }
  });

  test('as curvas do protótipo: palavras saem antes de a faixa entrar', () {
    final rest = _layout();
    final middle = _layout(t: 0.5);
    final strip = _layout(t: 1);

    expect((rest.words, rest.strip, rest.solid, rest.closing), (1, 0, 1, 0));
    expect((middle.words, middle.strip), (0, 0));
    expect(
      (strip.words, strip.strip, strip.solid, strip.beam, strip.closing),
      (0, 1, 0, 0, 1),
    );
  });
}
