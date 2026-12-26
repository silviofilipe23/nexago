import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Quanto o palco aperta tudo o que não é quadra. A quadra é a última a
/// perder altura além do que o aparelho impõe.
enum DuelStageDensity {
  /// As medidas do protótipo.
  regular(
    segmentsCenter: 22,
    titleTop: 39,
    legendTop: 80,
    legendGap: 8,
    footerGap: 8,
    bottomGap: 9,
    footerHeight: 52,
    phase: DuelLegendLine(size: 15, line: 20),
    where: DuelLegendLine(size: 13, line: 18),
  ),

  /// Telas médias (iPhone SE novo): some a folga entre as faixas.
  snug(
    segmentsCenter: 14,
    titleTop: 26,
    legendTop: 66,
    legendGap: 4,
    footerGap: 6,
    bottomGap: 6,
    footerHeight: 48,
    phase: DuelLegendLine(size: 15, line: 20),
    where: DuelLegendLine(size: 13, line: 18),
  ),

  /// Telas baixas e Modo Focus: a legenda também diminui.
  compact(
    segmentsCenter: 12,
    titleTop: 24,
    legendTop: 62,
    legendGap: 4,
    footerGap: 4,
    bottomGap: 4,
    footerHeight: 48,
    phase: DuelLegendLine(size: 13, line: 16),
    where: DuelLegendLine(size: 12, line: 15),
  ),

  /// O último aperto antes de rolar: sai a linha de quadra e horário, que
  /// continua na lista de jogos.
  minimal(
    segmentsCenter: 12,
    titleTop: 24,
    legendTop: 62,
    legendGap: 4,
    footerGap: 4,
    bottomGap: 4,
    footerHeight: 48,
    phase: DuelLegendLine(size: 13, line: 16),
    where: null,
  );

  const DuelStageDensity({
    required this.segmentsCenter,
    required this.titleTop,
    required this.legendTop,
    required this.legendGap,
    required this.footerGap,
    required this.bottomGap,
    required this.footerHeight,
    required this.phase,
    required this.where,
  });

  /// Do alto do palco ao meio da barra de segmentos.
  final double segmentsCenter;

  /// Topo do que se vê no título e nos botões. O alvo dos segmentos acaba
  /// aqui: para cima quem ocupa é a barra do topo.
  final double titleTop;
  final double legendTop;

  /// Entre a legenda e a quadra.
  final double legendGap;
  final double footerGap;
  final double bottomGap;

  /// Altura mínima do pé: com a fonte ampliada ele cresce.
  final double footerHeight;
  final DuelLegendLine phase;

  /// Nula quando não há altura para a segunda linha.
  final DuelLegendLine? where;
}

/// Corpo e altura de linha de uma linha de texto, em pontos.
@immutable
class DuelLegendLine {
  const DuelLegendLine({required this.size, required this.line});

  final double size;
  final double line;

  double heightWith(TextScaler scaler) => scaler.scale(size) * line / size;
}

/// Onde cada faixa do palco começa e quanto a quadra ganha, para um espaço e
/// uma escala de texto.
@immutable
class DuelStageMetrics {
  const DuelStageMetrics._({
    required this.density,
    required this.legendHeight,
    required this.courtHeight,
    required this.footerHeight,
    required this.contentHeight,
    required this.slack,
  });

  /// Escolhe a densidade mais folgada em que a quadra ainda fica confortável.
  factory DuelStageMetrics.resolve({
    required double availableHeight,
    required double contentWidth,
    required TextScaler textScaler,
  }) {
    DuelStageMetrics at(DuelStageDensity density) => DuelStageMetrics._at(
      density,
      availableHeight: availableHeight,
      contentWidth: contentWidth,
      textScaler: textScaler,
    );
    final regular = at(DuelStageDensity.regular);
    if (regular.courtHeight >= _comfortableCourt) return regular;
    final snug = at(DuelStageDensity.snug);
    if (snug.courtHeight >= _tightCourt) return snug;
    final compact = at(DuelStageDensity.compact);
    if (compact.courtHeight >= _smallCourt) return compact;
    return at(DuelStageDensity.minimal);
  }

  factory DuelStageMetrics._at(
    DuelStageDensity density, {
    required double availableHeight,
    required double contentWidth,
    required TextScaler textScaler,
  }) {
    final legend =
        density.phase.heightWith(textScaler) +
        (density.where?.heightWith(textScaler) ?? 0);
    final footer = math.max(
      density.footerHeight,
      _footerTitle.heightWith(textScaler) +
          _footerSubtitle.heightWith(textScaler) +
          _footerPadding,
    );
    final fixed =
        density.legendTop +
        legend +
        density.legendGap +
        density.footerGap +
        footer +
        density.bottomGap;
    final ceiling = math.max(courtFloor, contentWidth * _courtAspect);
    final court = (availableHeight - fixed).clamp(courtFloor, ceiling);
    final natural = fixed + court;
    return DuelStageMetrics._(
      density: density,
      legendHeight: legend,
      courtHeight: court,
      footerHeight: footer,
      contentHeight: math.max(natural, availableHeight),
      slack: math.max(0, availableHeight - natural),
    );
  }

  /// Abaixo disto os dois lados deixam de ser bons alvos de toque: em vez de
  /// encolher mais, o palco rola.
  static const double courtFloor = 126;
  static const double _comfortableCourt = 280;
  static const double _tightCourt = 200;
  static const double _smallCourt = 160;

  /// Altura por largura no protótipo (440 de quadra e 12 de espessura em 390).
  static const double _courtAspect = 452 / 390;

  static const double gutter = 20;
  static const double tapTarget = 44;

  /// O que se vê da linha do título; o alvo dos botões sobra para baixo, por
  /// cima da legenda, que não recebe toque.
  static const double headerRow = 36;

  /// A tela é um desenho de altura fixa: acima disto a quadra some.
  static const double maxTextScale = 1.3;

  /// Respiro da pílula "Você foi de…" em volta das duas linhas.
  static const double _footerPadding = 8;
  static const DuelLegendLine _footerTitle = DuelLegendLine(size: 15, line: 20);
  static const DuelLegendLine _footerSubtitle = DuelLegendLine(
    size: 13,
    line: 18,
  );

  final DuelStageDensity density;
  final double legendHeight;
  final double courtHeight;
  final double footerHeight;

  /// Maior que o espaço recebido só quando a quadra chegou ao piso.
  final double contentHeight;

  /// O que sobra em tela muito alta, com a quadra no teto.
  final double slack;

  double get pagerTop => density.legendTop + slack / 2;
  double get pagerHeight => legendHeight + density.legendGap + courtHeight;
  double get footerTop => pagerTop + pagerHeight + density.footerGap;
}
