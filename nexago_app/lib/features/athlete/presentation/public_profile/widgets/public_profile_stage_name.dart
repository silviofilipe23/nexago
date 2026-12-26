import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../../../core/theme/app_typography.dart';
import 'public_profile_palette.dart';

/// O nome do atleta sobre a capa: em quantas linhas ele cabe, quanto encolhe e
/// como vira o título de uma linha da barra.
///
/// O curso normal é a segunda linha deslizar para o lado da primeira. Nome que
/// não cabe na barra num tamanho legível ([slidesToBar] falso) some, e entra no
/// lugar um título de uma linha com reticências.
@immutable
class PublicProfileStageName {
  const PublicProfileStageName._({
    required this.first,
    required this.second,
    required this.scale,
    required this.firstWidth,
    required this.barScale,
  });

  factory PublicProfileStageName.fit(
    String name, {
    required double width,
    required double barWidth,
    double maxScale = 1,
  }) {
    final (first, second) = _breakInTwo(name.trim());
    final firstWidth = stageTextWidth(first, style);
    final secondWidth = second == null ? 0.0 : stageTextWidth(second, style);
    final total =
        firstWidth + (second == null ? 0 : wordGap + secondWidth);
    return PublicProfileStageName._(
      first: first,
      second: second,
      firstWidth: firstWidth,
      scale: (width / math.max(firstWidth, secondWidth))
          .clamp(_minScale, maxScale)
          .toDouble(),
      barScale: math.min(_barFontSize, fontSize * barWidth / total) / fontSize,
    );
  }

  static const double fontSize = 48;
  static const double wordGap = 11;

  static const double _barFontSize = 15;
  static const double _minBarFontSize = 12;

  /// Abaixo disto a linha ganha reticências em vez de encolher mais.
  static const double _minScale = 0.4;

  static final TextStyle style = AppTypography.soraRegular(
    fontSize: fontSize,
    fontWeight: FontWeight.w800,
    letterSpacing: -2.4,
    height: 1,
    color: PublicProfileStageColors.ink,
  );

  static final TextStyle barStyle = AppTypography.soraRegular(
    fontSize: _barFontSize,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.6,
    height: 1,
    color: PublicProfileStageColors.ink,
  );

  final String first;
  final String? second;
  final double firstWidth;

  /// Escalas sobre [fontSize]: com a folha em repouso e na barra.
  final double scale;
  final double barScale;

  bool get slidesToBar => barScale * fontSize >= _minBarFontSize;

  double get height => fontSize * scale * (second == null ? 1 : 2);

  /// Quebra no espaço que deixa as duas linhas mais parelhas.
  static (String, String?) _breakInTwo(String name) {
    (String, String)? best;
    for (final space in RegExp(r'\s+').allMatches(name)) {
      final lines = (name.substring(0, space.start), name.substring(space.end));
      if (best == null || _longest(lines) < _longest(best)) best = lines;
    }
    return best ?? (name, null);
  }

  static int _longest((String, String) lines) =>
      math.max(lines.$1.length, lines.$2.length);
}

/// Largura de [text] numa linha, sem a escala de fonte do sistema: o que está
/// pintado na capa é arte e se mede pela tela.
double stageTextWidth(String text, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    maxLines: 1,
  )..layout();
  final width = math.max(painter.width, 1.0);
  painter.dispose();
  return width;
}
