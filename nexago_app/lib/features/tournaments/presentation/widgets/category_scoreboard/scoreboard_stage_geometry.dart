import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';

import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_metrics.dart';

/// Onde fica cada peça de um lado do placar.
@immutable
class ScoreboardSideGeometry {
  const ScoreboardSideGeometry({
    required this.scoreCenterX,
    required this.scoreCenterY,
    required this.nameCenterX,
    required this.nameTop,
    required this.serveLeft,
    required this.setsRight,
    required this.tagTop,
  });

  final double scoreCenterX;
  final double scoreCenterY;
  final double nameCenterX;
  final double nameTop;

  /// Marca de saque, a partir da esquerda.
  final double serveLeft;

  /// "1 set", a partir da direita.
  final double setsRight;
  final double tagTop;
}

/// Posições do palco para uma rolagem.
///
/// Entre o encaixe de baixo e o do meio a rede gira: um número em cima do
/// outro vira lado a lado. Subindo, os números primeiro se afastam para os
/// lados e só depois se alinham na altura, para não passarem um sobre o
/// outro. Acima do meio nada se move: a folha cobre.
@immutable
class ScoreboardStageGeometry {
  const ScoreboardStageGeometry._({
    required this.progress,
    required this.scoreFontSize,
    required this.scoreScale,
    required this.netCenterX,
    required this.netCenterY,
    required this.netLength,
    required this.netTurns,
    required this.sideA,
    required this.sideB,
    required this.nameWidth,
    required this.nameFontSize,
    required this.textOpacity,
    required this.setsOpacity,
    required this.infoTop,
    required this.footerTop,
    required this.dotsTop,
    required this.clockCaptionTop,
    required this.clockTop,
    required this.clockFontSize,
    required this.clockNamesTop,
    required this.chanceTop,
  });

  factory ScoreboardStageGeometry.resolve({
    required ScoreboardMetrics metrics,
    required double offset,
    required double width,
  }) {
    final p = metrics.bigToMid(offset);
    final verticalP = ((p - _verticalStart) / (1 - _verticalStart)).clamp(
      0.0,
      1.0,
    );
    final horizontalP = (p / _horizontalEnd).clamp(0.0, 1.0);
    final top = metrics.topInset;
    final low = metrics.low;
    final x = width / designWidth;
    final shrink = math.min(1.0, x);
    final room = low - top - _bigReserved;
    final bigNetY = top + _bigTop + room / 2;
    final midNetY = top + _midNetTop;

    // O número grande cabe na altura que sobra e não encosta nas marcas de
    // saque e de sets, uma de cada lado.
    final byHeight = room / 2 - _bigNameReserve;
    final byWidth = (width / 2 - _bigTagReserve) / _halfPairAdvance * capHeight;
    final cap = math.max(
      _minBigCap,
      math.min(_maxBigCap, math.min(byHeight, byWidth)),
    );
    final font = cap / capHeight;

    double mix(double big, double mid) => lerpDouble(big, mid, p)!;

    ScoreboardSideGeometry side({required bool isA}) {
      final direction = isA ? -1 : 1;
      final bigCenterY = bigNetY + direction * (_netGap + cap / 2);
      final centerY = lerpDouble(bigCenterY, midNetY, verticalP)!;
      final midCenterX = (isA ? _midCenterA : _midCenterB) * x;
      return ScoreboardSideGeometry(
        scoreCenterX: lerpDouble(width / 2, midCenterX, horizontalP)!,
        scoreCenterY: centerY,
        nameCenterX: mix(width / 2, midCenterX),
        nameTop: mix(
          isA
              ? bigNetY - _netGap - cap - _bigNameAbove
              : bigNetY + _netGap + cap + _bigNameBelow,
          top + _midNameTop,
        ),
        serveLeft: isA ? sideMargin : mix(sideMargin, width / 2 + _netTagGap),
        setsRight: isA ? mix(sideMargin, width / 2 + _netTagGap) : sideMargin,
        tagTop: mix(centerY - _tagHalfHeight, top + _midTagTop),
      );
    }

    return ScoreboardStageGeometry._(
      progress: p,
      scoreFontSize: font,
      scoreScale: mix(1, _midScoreFont * shrink / font),
      netCenterX: width / 2,
      netCenterY: mix(bigNetY, midNetY),
      netLength: mix(width - 2 * sideMargin, _midNetLength * shrink),
      netTurns: p / 4,
      sideA: side(isA: true),
      sideB: side(isA: false),
      nameWidth: p < _layoutSwitch ? width - 2 * sideMargin : _midNameWidth * x,
      nameFontSize: mix(bigNameFont, midNameFont),
      textOpacity: ((2 * p - 1).abs() * 1.8 - 0.8).clamp(0.0, 1.0),
      setsOpacity: (1 - p * 2.5).clamp(0.0, 1.0),
      infoTop: mix(bigNetY - _infoHalfHeight, top + _midInfoTop),
      footerTop: mix(low - _bigFooterLift, top + _midFooterTop),
      dotsTop: mix(low - _bigDotsLift, top + _midDotsTop),
      clockCaptionTop: mix(
        top + _clockTopBase + room * 0.08,
        top + _midCaptionTop,
      ),
      clockTop: mix(top + _clockTopBase + room * 0.16, top + _midClockTop),
      clockFontSize: _clockFont * shrink,
      clockNamesTop: mix(
        top + _clockTopBase + room * 0.58,
        top + _midClockNamesTop,
      ),
      chanceTop: mix(top + _clockTopBase + room * 0.85, top + _midChanceTop),
    );
  }

  /// Largura em que o desenho foi feito: as medidas horizontais escalam.
  static const designWidth = 390.0;
  static const sideMargin = 20.0;

  /// Altura da maiúscula na JetBrains Mono, em em.
  static const capHeight = 0.73;

  /// Aperto entre os algarismos do placar, em em.
  static const scoreTracking = -0.07;

  // Toda altura abaixo conta a partir do fim da área segura.
  static const _bigReserved = 165.0;
  static const _bigTop = 104.0;
  static const _bigNameReserve = 58.0;
  static const _bigTagReserve = 84.0;
  static const _halfPairAdvance = 0.53;
  static const _maxBigCap = 150.0;
  static const _minBigCap = 48.0;
  static const _bigNameAbove = 34.0;
  static const _bigNameBelow = 8.0;
  static const bigNameFont = 20.0;
  static const _bigFooterLift = 60.0;
  static const _bigDotsLift = 11.0;
  static const _netGap = 16.0;
  static const _tagHalfHeight = 9.0;
  static const _infoHalfHeight = 11.0;

  static const _midScoreFont = 138.0;
  static const _midNetTop = 192.0;
  static const _midNetLength = 112.0;
  static const _midCenterA = 104.0;
  static const _midCenterB = 286.0;
  static const _midNameTop = 253.0;
  static const _midNameWidth = 170.0;
  static const midNameFont = 17.0;
  static const _midTagTop = 111.0;
  static const _midInfoTop = 300.0;
  static const _midFooterTop = 331.0;
  static const _midDotsTop = 384.0;

  /// Distância entre a rede e a marca do lado, no encaixe do meio.
  static const _netTagGap = 6.0;

  static const _clockFont = 118.0;
  static const _clockTopBase = 105.0;
  static const _midCaptionTop = 109.0;
  static const _midClockTop = 121.0;
  static const _midClockNamesTop = 233.0;
  static const _midChanceTop = 289.0;

  static const _verticalStart = 0.45;
  static const _horizontalEnd = 0.55;

  /// Nomes trocam de uma para duas linhas aqui, onde estão invisíveis.
  static const _layoutSwitch = 0.5;

  /// 0 no encaixe de baixo, 1 no do meio.
  final double progress;

  /// Corpo do número no encaixe de baixo; [scoreScale] o reduz no caminho.
  final double scoreFontSize;
  final double scoreScale;

  final double netCenterX;
  final double netCenterY;
  final double netLength;

  /// Em voltas: 0 deitada, 0,25 em pé.
  final double netTurns;

  final ScoreboardSideGeometry sideA;
  final ScoreboardSideGeometry sideB;

  /// Largura do encaixe mais próximo: não varia no caminho, para o nome não
  /// quebrar de outro jeito a cada quadro.
  final double nameWidth;
  final double nameFontSize;

  /// Nomes, rede e linha de informação somem no meio do giro.
  final double textOpacity;
  final double setsOpacity;

  final double infoTop;
  final double footerTop;
  final double dotsTop;

  final double clockCaptionTop;
  final double clockTop;
  final double clockFontSize;
  final double clockNamesTop;
  final double chanceTop;

  /// Placar grande: nomes em uma linha.
  bool get isBig => progress < _layoutSwitch;
}
