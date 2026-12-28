import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';

/// Superfície elevada da pílula "Precisa de você" e dos botões redondos: um
/// degrau acima do fundo, com um fio de borda.
abstract final class AgendaPassSurface {
  static Color fill(AppThemeColors colors) =>
      colors.isDark ? colors.surfaceSheet : colors.surfaceCard;

  static BorderSide border(AppThemeColors colors) => BorderSide(
    color: colors.onSurface.withValues(alpha: colors.isDark ? 0.10 : 0.12),
  );

  /// Cartões por baixo da pílula: cada um um pouco mais perto do fundo.
  static Color behind(AppThemeColors colors, int depth) =>
      Color.lerp(fill(colors), colors.canvas, 0.3 * depth) ?? fill(colors);
}
