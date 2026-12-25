import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_metrics.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_geometry.dart';

import 'stage_view_fixtures.dart';

ScoreboardStageGeometry _at(ScoreboardMetrics metrics, double offset) =>
    ScoreboardStageGeometry.resolve(
      metrics: metrics,
      offset: offset,
      width: metrics.size.width,
    );

void main() {
  test('no encaixe do meio os números ficam lado a lado, como no desenho', () {
    final metrics = metricsFor();

    final geometry = _at(metrics, metrics.midOffset);

    expect(geometry.sideA.scoreCenterX, 104);
    expect(geometry.sideB.scoreCenterX, 286);
    expect(geometry.sideA.scoreCenterY, 251);
    expect(geometry.sideB.scoreCenterY, 251);
    expect(geometry.scoreFontSize * geometry.scoreScale, closeTo(138, 0.01));
    expect(geometry.netTurns, 0.25);
    expect(geometry.netLength, 112);
    expect(geometry.footerTop, 390);
    expect(geometry.dotsTop, 443);
    expect(geometry.setsOpacity, 0);
    expect(geometry.isBig, isFalse);
  });

  test('no encaixe de baixo um número fica em cima do outro, no centro', () {
    final metrics = metricsFor();

    final geometry = _at(metrics, 0);

    expect(geometry.sideA.scoreCenterX, 195);
    expect(geometry.sideB.scoreCenterX, 195);
    // Folha em 574: rede em 163 + 350 / 2, maiúscula de 117.
    expect(geometry.netCenterY, 338);
    expect(geometry.sideA.scoreCenterY, 338 - 16 - 117 / 2);
    expect(geometry.sideB.scoreCenterY, 338 + 16 + 117 / 2);
    expect(geometry.scoreScale, 1);
    expect(geometry.netTurns, 0);
    expect(geometry.netLength, 350);
    expect(geometry.footerTop, 514);
    expect(geometry.setsOpacity, 1);
    expect(geometry.isBig, isTrue);
  });

  test('acima do meio nada se move: a folha cobre', () {
    final metrics = metricsFor();

    final mid = _at(metrics, metrics.midOffset);
    final high = _at(metrics, metrics.highOffset);

    expect(high.sideA.scoreCenterX, mid.sideA.scoreCenterX);
    expect(high.footerTop, mid.footerTop);
  });

  test('na metade do giro os textos somem', () {
    final metrics = metricsFor();

    expect(_at(metrics, metrics.midOffset / 2).textOpacity, 0);
  });

  test('sem placar grande vale sempre o desenho do meio', () {
    final metrics = metricsFor(size: const Size(375, 667));

    final geometry = _at(metrics, 0);

    expect(metrics.hasBigScore, isFalse);
    expect(geometry.progress, 1);
    expect(geometry.netTurns, 0.25);
    expect(geometry.isBig, isFalse);
    expect(geometry.sideA.scoreCenterY, geometry.sideB.scoreCenterY);
  });

  test('a área segura desloca todas as alturas', () {
    final metrics = ScoreboardMetrics.resolve(
      size: const Size(390, 844),
      padding: const EdgeInsets.only(top: 24),
      peek: ScoreboardPeek.results,
    );

    final geometry = _at(metrics, metrics.midOffset);

    expect(geometry.netCenterY, 251 - 59 + 24);
    expect(geometry.footerTop, 390 - 59 + 24);
  });

  for (final width in [320.0, 390.0, 430.0]) {
    group('largura $width', () {
      final metrics = metricsFor(size: Size(width, 932));

      test('no meio cada número cabe na sua metade', () {
        final geometry = _at(metrics, metrics.midOffset);
        final half = geometry.scoreFontSize * geometry.scoreScale * 0.565;

        expect(geometry.sideA.scoreCenterX - half, greaterThanOrEqualTo(0));
        expect(
          geometry.sideA.scoreCenterX + half,
          lessThan(geometry.netCenterX),
        );
        expect(
          geometry.sideB.scoreCenterX - half,
          greaterThan(geometry.netCenterX),
        );
        expect(geometry.sideB.scoreCenterX + half, lessThanOrEqualTo(width));
      });

      test('embaixo o número não encosta nas marcas de saque e de sets', () {
        final geometry = _at(metrics, 0);
        final half = geometry.scoreFontSize * 0.53;

        expect(metrics.hasBigScore, isTrue);
        expect(width / 2 - half, greaterThanOrEqualTo(84 - 0.01));
      });

      test('embaixo os nomes cabem entre o cabeçalho e os botões', () {
        final geometry = _at(metrics, 0);

        expect(geometry.sideA.nameTop, greaterThanOrEqualTo(59 + 105));
        expect(geometry.sideB.nameTop + 26, lessThan(geometry.footerTop));
      });
    });
  }
}
