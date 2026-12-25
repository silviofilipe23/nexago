import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';

/// Medidas da tela Placar: onde a folha encaixa e quanto o palco tem.
///
/// A folha tem três encaixes, medidos pelo topo dela a partir do alto da
/// tela: [low] (o placar ocupa a tela), [mid] (como a tela abre) e [high] (a
/// lista ocupa a tela e o palco vira faixa). A rolagem é uma só: `0` é o
/// encaixe de baixo, [midOffset] o do meio, [highOffset] o do alto, e dali
/// em diante a lista rola por baixo da cabeça da folha.
@immutable
class ScoreboardMetrics {
  const ScoreboardMetrics._({
    required this.size,
    required this.topInset,
    required this.dockBottom,
    required this.low,
    required this.mid,
  });

  factory ScoreboardMetrics.resolve({
    required Size size,
    required EdgeInsets padding,
    required ScoreboardPeek peek,
  }) {
    final dockBottom = math.max(padding.bottom, minDockBottom);
    final dockTop = size.height - dockBottom - dockHeight - dockFade;
    final high = padding.top + highBelowInset;
    final wantedMid = padding.top + midBelowInset;
    // Celular deitado: no encaixe do meio a cabeça da folha cairia atrás da
    // doca. A folha fica só no alto e o palco vira a faixa.
    final mid = wantedMid + headHeight > dockTop ? high : wantedMid;
    final wantedLow = dockTop - headHeight - _peekOf(peek);
    // Tela baixa demais para o placar grande: a folha só tem meio e alto.
    final low = wantedLow - mid >= minBigScoreTravel ? wantedLow : mid;
    return ScoreboardMetrics._(
      size: size,
      topInset: padding.top,
      dockBottom: dockBottom,
      low: low,
      mid: mid,
    );
  }

  /// Barra do topo (voltar, categoria): do fim da área segura para baixo.
  static const topBarHeight = 44.0;

  /// Topo da folha no encaixe alto, abaixo da área segura: a barra do topo e
  /// a faixa de cartões cabem acima dela.
  static const highBelowInset = 125.0;

  /// Topo da folha no encaixe do meio, abaixo da área segura.
  static const midBelowInset = 401.0;

  /// A cabeça da folha (alça, título, régua).
  static const headHeight = 60.0;

  /// Título de cada grupo da lista, que gruda sob a cabeça.
  static const sectionHeaderHeight = 36.0;

  /// A folha arredonda por cima do palco: o palco continua pintado por baixo
  /// dos cantos.
  static const sheetCorner = 24.0;

  static const dockHeight = 56.0;
  static const dockSideMargin = 12.0;
  static const minDockBottom = 12.0;

  /// Faixa em que a lista some antes de chegar à doca.
  static const dockFade = 20.0;

  /// Menos que isto entre o meio e o baixo não vale um encaixe.
  static const minBigScoreTravel = 64.0;

  static double _peekOf(ScoreboardPeek peek) => switch (peek) {
    ScoreboardPeek.myNext => 120,
    ScoreboardPeek.myDay => 112,
    ScoreboardPeek.results => 100,
  };

  final Size size;
  final double topInset;

  /// Distância da doca ao fundo da tela.
  final double dockBottom;

  /// Topo da folha no encaixe de baixo. Igual a [mid] em tela baixa.
  final double low;

  /// Topo da folha no encaixe do meio. Igual a [high] com o celular deitado.
  final double mid;

  double get high => topInset + highBelowInset;

  /// Topo da doca.
  double get dockTop => size.height - dockBottom - dockHeight;

  /// Do fundo da tela até onde a lista já tem de ter sumido.
  double get bottomCover => dockBottom + dockHeight + dockFade;

  /// Rolagem do encaixe do meio. Zero quando não há placar grande.
  double get midOffset => low - mid;

  /// Rolagem do encaixe alto: a partir dela a cabeça da folha fica presa.
  double get highOffset => low - high;

  bool get hasBigScore => midOffset > 0;

  /// Onde a tela abre.
  double get initialOffset => midOffset;

  /// Os encaixes, do mais baixo ao mais alto, sem repetir.
  List<double> get snapOffsets => [
    if (hasBigScore) 0.0,
    if (hasStage) midOffset,
    highOffset,
  ];

  /// Falso com o celular deitado: não cabe palco, só a faixa e a lista.
  bool get hasStage => highOffset > midOffset;

  /// Topo da folha para uma rolagem.
  double sheetTop(double offset) => math.max(high, low - offset);

  /// Altura do palco para uma rolagem: vai até por baixo dos cantos da folha.
  /// Presa no alto, só a barra do topo e a faixa.
  double stageHeight(double offset) =>
      offset >= highOffset ? high : sheetTop(offset) + sheetCorner;

  /// 0 no encaixe de baixo, 1 no do meio. Sempre 1 sem placar grande.
  double bigToMid(double offset) =>
      hasBigScore ? (offset / midOffset).clamp(0.0, 1.0) : 1.0;

  /// 0 no encaixe do meio, 1 no alto.
  double midToHigh(double offset) => hasStage
      ? ((offset - midOffset) / (highOffset - midOffset)).clamp(0.0, 1.0)
      : 1.0;

  /// Para onde a folha assenta quando é solta em [offset], tendo saído de
  /// [restOffset] (o último encaixe em que parou). Passou de
  /// [snapThreshold] no sentido do gesto, vai ao encaixe seguinte; senão
  /// volta ao mais próximo. Acima do encaixe alto a lista rola livre e o
  /// retorno é nulo.
  double? settleTarget({required double offset, required double restOffset}) {
    if (offset >= highOffset) return null;
    final snaps = snapOffsets;
    final delta = offset - restOffset;
    if (delta > snapThreshold) {
      return snaps.firstWhere((s) => s >= offset, orElse: () => snaps.last);
    }
    if (delta < -snapThreshold) {
      return snaps.lastWhere((s) => s <= offset, orElse: () => snaps.first);
    }
    return snaps.reduce(
      (a, b) => (a - offset).abs() <= (b - offset).abs() ? a : b,
    );
  }

  static const snapThreshold = 36.0;

  @override
  bool operator ==(Object other) =>
      other is ScoreboardMetrics &&
      other.size == size &&
      other.topInset == topInset &&
      other.dockBottom == dockBottom &&
      other.low == low;

  @override
  int get hashCode => Object.hash(size, topInset, dockBottom, low);
}
