import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../domain/predictions/duel/prediction_duel_view.dart';

/// As medidas de uma quadra no espaço recebido. O desenho de referência tem
/// 390 de largura; a perspectiva acompanha a largura e o conteúdo (discos,
/// rede, bola) encolhe junto quando falta altura.
@immutable
class DuelCourtGeometry {
  DuelCourtGeometry({
    required this.size,
    required this.isFinal,
    required double contentHeight,
    this.shift = 0,
    this.isCompact = false,
  }) : widthScale = size.width / designWidth,
       faceHeight = _faceHeight(size, isFinal: isFinal),
       scale = _contentScale(
         size,
         isFinal: isFinal,
         isCompact: isCompact,
         content: contentHeight,
       );

  static const double designWidth = 390;
  static const double designHeight = 452;

  /// Abaixo desta altura toda quadra é compacta, para jogos vizinhos não
  /// alternarem de modo.
  static const double alwaysCompactBelow = 220;
  static const double _topInset = 44;
  static const double _bottomInset = 6;
  static const double _face = 12;
  static const double _finalFace = 60;
  static const double _minFinalFace = 40;
  static const double _shortFinalFace = 24;
  static const double _leastFinalFace = 20;
  static const double _shortFaceShare = 0.15;

  /// Quadra mais baixa que isto leva o rodapé da final em uma linha.
  static const double _shortFooterBelow = 300;
  static const double _net = 30;
  static const double _compactNet = 24;
  static const double _lineMargin = 9;
  static const double _compactLineMargin = 5;
  static const double _netBase = 0.485;
  static const double _netGive = 0.075;
  static const double _centerDrop = 2;

  /// O que sobra para a linha e o respiro no lado mais apertado, em cima e
  /// embaixo dos atletas.
  static const double _breathing = 20;
  static const double _compactBreathing = 14;
  static const double _maxScale = 1.25;

  final Size size;
  final bool isFinal;

  /// Quanto a rede cedeu: 1 abre o lado A, -1 abre o lado B.
  final double shift;
  final double widthScale;

  /// Falta altura para nome sob o disco: cada lado vira uma linha.
  final bool isCompact;

  /// Escala dos discos, textos, rede e bola.
  final double scale;

  /// Espessura da quadra embaixo; na final, o rodapé dourado.
  final double faceHeight;

  bool get hasShortFooter => size.height < _shortFooterBelow;

  /// A altura, e não a largura, está encolhendo o conteúdo.
  bool get isSquashed => scale < widthScale;

  double get courtHeight => size.height - faceHeight;
  double get netHeight => (isCompact ? _compactNet : _net) * scale;

  /// Escala do desenho da rede.
  double get netScale => netHeight / _net;

  /// Da borda da quadra à linha branca.
  double get lineMargin =>
      (isCompact ? _compactLineMargin : _lineMargin) * widthScale;

  /// Altura livre entre a linha de fundo e a rede no lado mais apertado.
  double get tightestRoom =>
      courtHeight * (_netBase - _netGive) - netHeight - lineMargin;

  /// Onde a rede toca a areia: a divisa entre os dois lados.
  double get netY => courtHeight * (_netBase + _netGive * shift);
  double get netCenterY => netY - netHeight / 2;

  /// Quanto da etiqueta "Ao vivo" fica acima da rede: 0,5 é o meio. No
  /// compacto ela é mais alta que a rede e pende para o lado que abriu, para
  /// não cobrir o nome do lado apertado.
  double get liveTagLean => isCompact ? (1 + shift) / 2 : 0.5;

  /// Recuo lateral da quadra na altura [y].
  double edgeAt(double y) =>
      widthScale * (_topInset + (_bottomInset - _topInset) * y / courtHeight);

  double centerOf(PredictionDuelSide side) => switch (side) {
    PredictionDuelSide.a => (netY - netHeight) / 2 + _centerDrop * scale,
    PredictionDuelSide.b =>
      netY + (courtHeight - netY) / 2 + _centerDrop * scale,
  };

  /// Largura da quadra na altura do centro de [side].
  double widthAt(PredictionDuelSide side) =>
      size.width - 2 * edgeAt(centerOf(side));

  /// Converte um posto (fração da largura, pontos do desenho) em posição.
  Offset place(PredictionDuelSide side, Offset spot) => Offset(
    size.width / 2 + widthAt(side) * spot.dx,
    centerOf(side) + spot.dy * scale,
  );

  /// O lado em que [y] cai, ou nulo a menos de [tolerance] pontos do desenho
  /// do meio da rede.
  PredictionDuelSide? sideUnder(double y, {required double tolerance}) {
    final fromNet = y - netCenterY;
    if (fromNet.abs() < tolerance * scale) return null;
    return fromNet < 0 ? PredictionDuelSide.a : PredictionDuelSide.b;
  }

  static double _faceHeight(Size size, {required bool isFinal}) {
    final fit = math.min(size.width / designWidth, size.height / designHeight);
    if (!isFinal) return _face * fit;
    if (size.height < _shortFooterBelow) {
      return (size.height * _shortFaceShare).clamp(
        _leastFinalFace,
        _shortFinalFace,
      );
    }
    return math.max(_minFinalFace, _finalFace * fit);
  }

  /// O lado mais apertado é o do fundo quando a rede cede para a frente. A
  /// escala sai dele, para os discos não mudarem de tamanho ao palpitar.
  static double _contentScale(
    Size size, {
    required bool isFinal,
    required bool isCompact,
    required double content,
  }) {
    final court = size.height - _faceHeight(size, isFinal: isFinal);
    final breathing = isCompact ? _compactBreathing : _breathing;
    final net = isCompact ? _compactNet : _net;
    final tightest = court * (_netBase - _netGive);
    final byHeight =
        (tightest - breathing * size.width / designWidth) / (content + net);
    return math.max(
      0,
      math.min(_maxScale, math.min(size.width / designWidth, byHeight)),
    );
  }

  DuelCourtGeometry withShift(double shift) =>
      DuelCourtGeometry._(this, shift: shift);

  DuelCourtGeometry._(DuelCourtGeometry other, {required this.shift})
    : size = other.size,
      isFinal = other.isFinal,
      isCompact = other.isCompact,
      widthScale = other.widthScale,
      faceHeight = other.faceHeight,
      scale = other.scale;

  @override
  bool operator ==(Object other) =>
      other is DuelCourtGeometry &&
      other.size == size &&
      other.isFinal == isFinal &&
      other.isCompact == isCompact &&
      other.shift == shift &&
      other.scale == scale;

  @override
  int get hashCode => Object.hash(size, isFinal, isCompact, shift, scale);
}
