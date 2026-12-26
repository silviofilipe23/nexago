import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// Medidas do perfil da equipe: onde a folha descansa, onde ela para no alto e
/// quanto a capa cresce. Só aritmética.
///
/// O desenho é de 390×844. A barra do topo e a folha têm tamanho fixo; o que
/// está pintado na capa cresce por [scale].
@immutable
class TeamProfileMetrics {
  const TeamProfileMetrics({
    required this.width,
    required this.height,
    required this.safeTop,
    required this.safeBottom,
  });

  static const double _designWidth = 390;

  /// Do alto da barra ao alto da folha em repouso, no desenho.
  static const double _designStage = 370;

  /// A folha em repouso fica com metade da tela, um pouco menos.
  static const double _restShare = 0.51;
  static const double _minScale = 0.55;
  static const double _maxScale = 1.6;
  static const double _minBottomInset = 16;

  static const double barHeight = 44;

  /// Da base da barra ao alto da folha expandida.
  static const double _barToSheet = 14;

  static const double sheetCorner = 28;

  /// Puxador e abas, presos no alto da folha.
  static const double headHeight = 76;

  static const double dockButton = 56;
  static const double _dockFade = 38;

  final double width;
  final double height;
  final double safeTop;
  final double safeBottom;

  /// Alto da barra: Voltar, título e ranking recolhido.
  double get barTop => safeTop + 4;

  double get scale => math
      .min(width / _designWidth, (height * _restShare - barTop) / _designStage)
      .clamp(_minScale, _maxScale);

  /// Alto da folha expandida e em repouso, a partir do alto da tela.
  double get expandedTop => barTop + barHeight + _barToSheet;
  double get restTop => barTop + _designStage * scale;

  /// Quanto a folha anda entre os dois detentes.
  double get range => restTop - expandedTop;

  double get dockInset => math.max(safeBottom, _minBottomInset);

  /// A doca com o esmaecido de cima: é a folga do fim do conteúdo.
  double get dockHeight => _dockFade + dockButton + dockInset;

  /// Área em que o conteúdo da folha rola, com ela expandida.
  double get contentHeight => height - expandedTop - headHeight;

  @override
  bool operator ==(Object other) =>
      other is TeamProfileMetrics &&
      other.width == width &&
      other.height == height &&
      other.safeTop == safeTop &&
      other.safeBottom == safeBottom;

  @override
  int get hashCode => Object.hash(width, height, safeTop, safeBottom);
}
