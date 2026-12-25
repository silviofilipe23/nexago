import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

import 'ranking_metrics.dart';

/// Onde fica um lugar do pódio num dado instante do colapso. Posições
/// verticais a partir do alto do palco; [discLeft] é dentro da coluna.
@immutable
class RankingStepSpot {
  const RankingStepSpot({
    required this.left,
    required this.width,
    required this.restWidth,
    required this.discTop,
    required this.discLeft,
    required this.discSize,
    required this.blockTop,
    required this.hitTop,
  });

  final double left;
  final double width;

  /// Largura em repouso: os textos são quebrados nela, e não na do momento,
  /// para não mudarem de linha enquanto somem.
  final double restWidth;
  final double discTop;
  final double discLeft;
  final double discSize;
  final double blockTop;

  /// Alto da área de toque, com o nome dentro.
  final double hitTop;
}

/// Geometria do palco, sem widget: tudo sai do tamanho recebido e do avanço
/// do colapso (0 = repouso, 1 = faixa).
@immutable
class RankingStageLayout {
  factory RankingStageLayout({
    required Size size,
    required double topInset,
    required double collapse,
    bool lineup = false,
  }) {
    final t = collapse.clamp(0.0, 1.0);
    final reference = lineup
        ? RankingMetrics.lineupStageBody
        : RankingMetrics.stageBody;
    final strip = RankingMetrics.stageStripFor(lineup: lineup);
    final body = math.max(
      0.0,
      size.height - topInset - RankingMetrics.sheetCorner,
    );
    // A altura chega já encolhida: desfaz a mistura para achar a de repouso.
    final double rest = t == 1
        ? reference
        : ((body - strip * t) / (1 - t)).clamp(0.0, math.max(reference, body));
    return RankingStageLayout._(
      size: size,
      topInset: topInset,
      t: t,
      rest: rest,
      scale: math.min(1, rest.roundToDouble() / reference),
    );
  }

  const RankingStageLayout._({
    required this.size,
    required this.topInset,
    required this.t,
    required double rest,
    required this.scale,
  }) : _rest = rest;

  /// Largura do protótipo, de onde vêm as posições horizontais.
  static const double _designWidth = 390;
  static const double _topStep = 216;
  static const List<double> _drops = [0, 44, 28];

  /// Por lugar: 1º no centro, 2º à esquerda, 3º à direita.
  static const List<double> _boxLeft = [124, 0, 266];
  static const List<double> _boxWidth = [142, 124, 124];
  static const List<double> _discs = [80, 62, 62];
  static const List<int> _stripSlot = [1, 0, 2];

  static const double stripDisc = 36;
  static const double _stripDiscTop = 20;
  static const double _narrowGutter = 12;

  /// Quanto o disco afunda no tampo.
  static const double sink = 8;
  static const double _nameReach = 60;
  static const double _stripReach = 4;

  final Size size;
  final double topInset;
  final double t;
  final double _rest;

  /// Proporção do palco em repouso para o do protótipo (1 no iPhone comum).
  final double scale;

  /// Altura útil em repouso, arredondada: não treme com a rolagem, então os
  /// textos medidos por ela não são refeitos a cada quadro.
  double get restBody => _rest.roundToDouble();

  double get contentWidth =>
      math.min(size.width, RankingMetrics.maxContentWidth);
  double get contentLeft => (size.width - contentWidth) / 2;
  double get _widthScale => contentWidth / _designWidth;

  // Curvas do protótipo: as palavras saem cedo, a faixa entra no fim.
  double get words => _unit(1 - t * 2.6);
  double get strip => _unit((t - 0.72) / 0.28);
  double get solid => _unit((0.92 - t) / 0.3);
  double get beam => _unit(1 - t * 1.6);
  double get closing => _unit(t * 1.15);
  double get lineupFade => _unit(1 - t * 1.3);

  /// Altura do degrau em repouso; [tier] 0 é o mais alto.
  double stepHeight(int tier) {
    final drop = _drops.take(tier + 1).fold(0.0, (sum, value) => sum + value);
    return (_topStep - drop) * scale;
  }

  /// Alto do disco em repouso, a partir da base da barra.
  double restDiscTop({required int place, required int tier}) =>
      _rest - stepHeight(tier) - _discs[place - 1] * scale + sink;

  /// Coluna de [place] em repouso: início e largura.
  (double, double) column(int place) => (
    contentLeft + _boxLeft[place - 1] * _widthScale,
    _boxWidth[place - 1] * _widthScale,
  );

  double get _stripGutter => contentWidth < _designWidth
      ? _narrowGutter
      : RankingMetrics.gutter * _widthScale;

  double get stripSlotWidth => (contentWidth - _stripGutter * 2) / 3;

  RankingStepSpot spot({required int place, required int tier}) {
    final index = place - 1;
    final (restLeft, restWidth) = column(place);
    final restDisc = _discs[index] * scale;
    final slotLeft =
        contentLeft + _stripGutter + _stripSlot[index] * stripSlotWidth;
    final disc = _mix(restDisc, stripDisc);
    final discTop =
        topInset + _mix(restDiscTop(place: place, tier: tier), _stripDiscTop);
    return RankingStepSpot(
      left: _mix(restLeft, slotLeft),
      width: _mix(restWidth, stripSlotWidth),
      restWidth: restWidth,
      discTop: discTop,
      discLeft: _mix((restWidth - restDisc) / 2, 0),
      discSize: disc,
      blockTop: discTop + disc - sink,
      hitTop: discTop - _mix(_nameReach, _stripReach),
    );
  }

  double _mix(double rest, double strip) => rest + (strip - rest) * t;

  static double _unit(double value) => value.clamp(0.0, 1.0);
}
