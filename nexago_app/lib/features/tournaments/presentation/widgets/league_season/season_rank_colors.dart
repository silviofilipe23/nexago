import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';

/// Superfícies do ranking que não têm token próprio: a tinta do tema somada à
/// folha, sempre opacas (a linha de quem olha passa por cima das outras).

const double _selectedInk = 0.145;
const double _openInk = 0.05;

/// Linha de quem olha e lado marcado do seletor.
Color seasonRankSelectedFill(AppThemeColors colors) => Color.alphaBlend(
  colors.onSurface.withValues(alpha: _selectedInk),
  colors.surfaceSheet,
);

/// Linha aberta de outra dupla.
Color seasonRankOpenFill(AppThemeColors colors) => Color.alphaBlend(
  colors.onSurface.withValues(alpha: _openInk),
  colors.surfaceSheet,
);
