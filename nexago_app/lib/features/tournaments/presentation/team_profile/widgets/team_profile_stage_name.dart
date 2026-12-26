import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../../../core/theme/app_typography.dart';
import 'team_profile_palette.dart';

/// O nome da equipe no palco: quanto ele cresce para encher a largura e, se
/// for comprido demais para uma linha, onde quebra.
///
/// Nome de até uns 20 caracteres fica numa linha só, do tamanho que couber;
/// passando disso, vai para duas ("Ana Beatriz/" + "Maria Eduarda").
@immutable
class TeamProfileStageName {
  const TeamProfileStageName._({required this.text, required this.scale});

  factory TeamProfileStageName.fit(
    String name, {
    required double width,
    required double stageScale,
  }) {
    final oneLine = _widthOf(name);
    final single = math.min(_maxScale * stageScale, width / oneLine);
    if (single >= _minOneLine * stageScale) {
      return TeamProfileStageName._(text: name, scale: single);
    }
    final lines = _breakInTwo(name);
    if (lines == null) return TeamProfileStageName._(text: name, scale: single);
    final widest = lines.map(_widthOf).reduce(math.max);
    return TeamProfileStageName._(
      text: lines.join('\n'),
      scale: math.min(_maxTwoLines * stageScale, width / widest),
    );
  }

  static const double fontSize = 64;

  /// Tamanho do nome na barra, com a folha expandida.
  static const double barFontSize = 17;

  static const double _maxScale = 1.08;

  /// Menor que isto numa linha só, quebra em duas.
  static const double _minOneLine = 0.56;
  static const double _maxTwoLines = 0.6;

  static final TextStyle style = AppTypography.soraRegular(
    fontSize: fontSize,
    fontWeight: FontWeight.w800,
    letterSpacing: -2.8,
    height: 1,
    color: TeamProfileStageColors.ink,
  );

  static final TextStyle barStyle = AppTypography.soraRegular(
    fontSize: barFontSize,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.7,
    height: 1.2,
    color: TeamProfileStageColors.ink,
  );

  final String text;

  /// Escala sobre [fontSize] com a folha em repouso.
  final double scale;

  /// Em duas linhas o nome não vira o título da barra encolhendo: ele some e o
  /// título, de uma linha, entra no lugar.
  bool get isTwoLines => text.contains('\n');

  int get lines => isTwoLines ? 2 : 1;

  /// A dupla quebra na barra; os outros, no espaço que deixa as duas linhas
  /// mais parelhas. Nulo quando não há onde quebrar.
  static List<String>? _breakInTwo(String name) {
    final slash = name.indexOf('/');
    if (slash > 0 && slash < name.length - 1) {
      return [
        name.substring(0, slash + 1).trimRight(),
        name.substring(slash + 1).trimLeft(),
      ];
    }
    List<String>? best;
    for (final space in RegExp(r'\s+').allMatches(name)) {
      final lines = [name.substring(0, space.start), name.substring(space.end)];
      if (lines.any((line) => line.isEmpty)) continue;
      if (best == null || _longest(lines) < _longest(best)) best = lines;
    }
    return best;
  }

  static int _longest(List<String> lines) =>
      lines.map((line) => line.length).reduce(math.max);

  static double _widthOf(String text) => stageTextWidth(text, style);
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
