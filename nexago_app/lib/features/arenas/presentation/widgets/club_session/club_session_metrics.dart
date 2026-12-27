import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Medidas da sessão do clubinho, no desenho de 390×844.
@immutable
class ClubSessionMetrics {
  const ClubSessionMetrics({
    required this.safeTop,
    required this.safeBottom,
    required this.inset,
  });

  factory ClubSessionMetrics.of(BuildContext context, {required double inset}) {
    final padding = MediaQuery.paddingOf(context);
    return ClubSessionMetrics(
      safeTop: math.max(padding.top, _minSafeTop),
      safeBottom: padding.bottom,
      inset: inset,
    );
  }

  static const double _minSafeTop = 12;
  static const double _minDockGap = 12;

  static const double backSize = 44;
  static const double barHeight = 52;
  static const double sheetCorner = 36;

  /// Quanto a capa passa por baixo dos cantos da folha.
  static const double coverUnderSheet = 70;

  static const double dockHeight = 72;
  static const double dockMaxWidth = 520;
  static const double _dockClearance = 24;

  /// Rolagem em que o título termina de condensar na barra.
  static const double condenseRange = 49;

  final double safeTop;
  final double safeBottom;

  /// Folga lateral que centraliza o conteúdo na largura de leitura (tablet).
  final double inset;

  /// Pílula que recebe o título condensado, com o Voltar dentro.
  double get barTop => safeTop - 1;
  double get backTop => barTop + (barHeight - backSize) / 2;
  double get barBottom => barTop + barHeight;

  double get eyebrowTop => safeTop + 55;
  double get titleTop => safeTop + 69;
  double get factsTop => safeTop + 108;

  double get dockBottom => math.max(safeBottom - 8, _minDockGap);

  /// Folga do fim do conteúdo, para ele nunca parar atrás da cápsula.
  double get contentFoot => dockBottom + dockHeight + _dockClearance;

  @override
  bool operator ==(Object other) =>
      other is ClubSessionMetrics &&
      other.safeTop == safeTop &&
      other.safeBottom == safeBottom &&
      other.inset == inset;

  @override
  int get hashCode => Object.hash(safeTop, safeBottom, inset);
}
