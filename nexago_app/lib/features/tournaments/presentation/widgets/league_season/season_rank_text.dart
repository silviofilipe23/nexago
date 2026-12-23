import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';

/// Texto das folhas da liga: [lineHeight] em pixels e o espaço entre letras
/// sempre explícito, para não herdar o do tema (o corpo do Material abre
/// 0,25).
TextStyle seasonRankText(
  double size,
  double lineHeight,
  FontWeight weight,
  Color color, {
  double letterSpacing = 0,
}) => AppTypography.soraRegular(
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: lineHeight / size,
  letterSpacing: letterSpacing,
);
