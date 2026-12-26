import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../../../core/layout/nexa_content_width.dart';

/// Medidas do perfil público: onde a folha descansa, onde ela para no alto e
/// onde cada peça da identidade pousa sobre a capa. Só aritmética.
///
/// O desenho é de 390×844. A identidade é ancorada no alto da folha em repouso
/// e só encolhe quando a tela é baixa demais para ela.
@immutable
class PublicProfileMetrics {
  const PublicProfileMetrics({
    required this.width,
    required this.height,
    required this.safeTop,
    required this.safeBottom,
    this.textScale = 1,
  });

  /// Alto da folha em repouso, na proporção do desenho (604 de 844).
  static const double _restShare = 604 / 844;
  static const double _minRange = 80;
  static const double _minBottomInset = 16;
  static const double _barToSheet = 10;

  static const double barHeight = 44;
  static const double sheetCorner = 28;

  /// Alça e abas, presas no alto da folha.
  static const double headHeight = 78;

  static const double dockHeight = 62;
  static const double _dockClearance = 32;

  /// A capa passa por baixo dos cantos da folha.
  static const double _coverUnderSheet = 96;

  /// Do pé da folha para cima: fita social e linha do nome completo.
  static const double captionFoot = 17;
  static const double captionGap = 14;
  static const double _captionText = 62;

  /// Do pé do nome ao alto do avatar, com o nome em duas linhas.
  static const double _identityHeight = 175;
  static const double nameToCaption = 7;

  final double width;
  final double height;
  final double safeTop;
  final double safeBottom;

  /// Escala de fonte do sistema, já limitada pela tela.
  final double textScale;

  /// Alto da barra: Voltar, Compartilhar e a identidade recolhida.
  double get barTop => safeTop + 4;

  double get expandedTop => barTop + barHeight + _barToSheet;

  /// Em tela baixa a folha descansa mais alta, para as abas ficarem livres da
  /// doca.
  double get restTop => math.max(
        math.min(
          height * _restShare,
          height - dockInset - dockHeight - headHeight,
        ),
        expandedTop + _minRange,
      );

  /// Quanto a folha anda entre os dois detentes.
  double get range => restTop - expandedTop;

  double get coverHeight => restTop + _coverUnderSheet;

  /// Folga lateral que centraliza o conteúdo na largura de leitura (tablet).
  double get inset => NexaContentWidth.insetFor(width);

  double get dockInset => math.max(safeBottom, _minBottomInset);

  /// Folga do fim do conteúdo, para ele nunca parar atrás da doca.
  double get contentFoot => dockInset + dockHeight + _dockClearance;

  /// Área em que o conteúdo da folha rola, com ela expandida.
  double get contentHeight => height - expandedTop - headHeight;

  /// Alto do bloco nome completo + fita social, que cresce com a fonte do sistema.
  double get captionTop =>
      restTop - captionFoot - captionGap - _captionText * textScale;

  double get nameBottom => captionTop - nameToCaption;

  /// Quanto a identidade encolhe em tela baixa.
  double get identityScale =>
      ((nameBottom - barTop - barHeight - 4) / _identityHeight)
          .clamp(0.4, 1.0)
          .toDouble();

  @override
  bool operator ==(Object other) =>
      other is PublicProfileMetrics &&
      other.width == width &&
      other.height == height &&
      other.safeTop == safeTop &&
      other.safeBottom == safeBottom &&
      other.textScale == textScale;

  @override
  int get hashCode =>
      Object.hash(width, height, safeTop, safeBottom, textScale);
}
