import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_metrics.dart';

DuelStageMetrics _resolve(
  double height, {
  double width = 390,
  double scale = 1,
}) => DuelStageMetrics.resolve(
  availableHeight: height,
  contentWidth: width,
  textScaler: TextScaler.linear(scale),
);

void main() {
  test('no espaço do protótipo a quadra tem a altura do protótipo', () {
    final metrics = _resolve(647);

    expect(metrics.density, DuelStageDensity.regular);
    expect(metrics.courtHeight, 452);
    expect(metrics.slack, 0);
  });

  test('tela mais baixa aperta as folgas antes de sacrificar a quadra', () {
    expect(_resolve(555).density, DuelStageDensity.regular);
    expect(_resolve(451).density, DuelStageDensity.snug);
    expect(_resolve(352).density, DuelStageDensity.compact);
    expect(
      _resolve(451).courtHeight,
      greaterThan(451 - 195),
      reason: 'a folga retirada vai para a quadra',
    );
  });

  test('o conteúdo ocupa exatamente o espaço enquanto a quadra pode ceder', () {
    for (var height = 275.0; height <= 1200; height += 25) {
      final metrics = _resolve(height, width: 560);
      final bottom =
          metrics.footerTop +
          metrics.footerHeight +
          metrics.density.bottomGap +
          metrics.slack / 2;

      expect(bottom, closeTo(height, 0.01), reason: 'altura $height');
      expect(metrics.contentHeight, closeTo(height, 0.01));
    }
  });

  test('a segunda linha da legenda só sai quando a quadra ficaria pequena', () {
    expect(_resolve(320).density, DuelStageDensity.compact);
    expect(_resolve(300).density, DuelStageDensity.minimal);
    expect(
      _resolve(300).courtHeight,
      closeTo(300 - 138, 0.01),
      reason: 'a linha retirada vai para a quadra',
    );
  });

  test('no piso a quadra para de encolher e o conteúdo passa do espaço', () {
    final metrics = _resolve(240);

    expect(metrics.courtHeight, DuelStageMetrics.courtFloor);
    expect(metrics.contentHeight, greaterThan(240));
  });

  test('em tela muito alta a quadra para no teto e a sobra vira folga', () {
    final metrics = _resolve(1130, width: 560);

    expect(metrics.courtHeight, closeTo(560 * 452 / 390, 0.01));
    expect(metrics.slack, greaterThan(0));
  });

  test('fonte ampliada aumenta a legenda e o pé', () {
    final normal = _resolve(555);
    final large = _resolve(555, scale: 1.3);

    expect(large.legendHeight, closeTo(normal.legendHeight * 1.3, 0.01));
    expect(large.footerHeight, greaterThanOrEqualTo(38 * 1.3));
  });
}
