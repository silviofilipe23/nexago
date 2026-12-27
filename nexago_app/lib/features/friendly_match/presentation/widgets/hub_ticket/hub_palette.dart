import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';

/// Preenchimento, borda de luz e sombra de uma peça de vidro.
class HubSurface {
  const HubSurface({
    required this.base,
    required this.sheen,
    required this.rimTop,
    required this.rim,
    required this.shadow,
    required this.shadowOffset,
    required this.shadowBlur,
    required this.shadowInset,
  });

  final Color base;

  /// Luz de cima para baixo sobre [base].
  final Gradient sheen;
  final Color rimTop;
  final Color rim;
  final Color shadow;
  final double shadowOffset;
  final double shadowBlur;
  final double shadowInset;
}

const _warmInk = Color(0xFF14100F);
const _warmPaper = Color(0xFFEFEAE3);
const _onBrand = Color(0xFF1A0700);
const _glowCore = Color(0xFFFF7022);

/// Cores do cabeçalho e do fundo do hub. No escuro são as do desenho; no
/// claro, vidro de papel quente sobre o canvas.
extension HubPalette on AppThemeColors {
  Color get hubInk => onSurface;

  /// Aba fora de foco.
  Color get hubSoftInk =>
      isDark ? const Color(0xFFC3C3CB) : const Color(0xFF55534F);
  Color get hubOnBrand => _onBrand;

  /// Selo de contagem dos grupos fora de foco.
  Color get hubBadge => isDark
      ? white.withValues(alpha: 0.17)
      : onSurface.withValues(alpha: 0.10);

  /// Realce do toque.
  Color get hubPressed => isDark
      ? white.withValues(alpha: 0.12)
      : onSurface.withValues(alpha: 0.06);

  /// Luz do topo, do centro para a borda.
  List<Color> get hubGlow => [
        _glowCore.withValues(alpha: isDark ? 0.30 : 0.26),
        AppColors.brand.withValues(alpha: isDark ? 0.12 : 0.10),
        AppColors.brand.withValues(alpha: 0),
      ];

  HubSurface get hubGlass => HubSurface(
        base: isDark
            ? _warmInk.withValues(alpha: 0.56)
            : _warmPaper.withValues(alpha: 0.72),
        sheen: LinearGradient(
          begin: const Alignment(-0.35, -1),
          end: const Alignment(0.35, 1),
          stops: const [0, 0.5],
          colors: [
            white.withValues(alpha: isDark ? 0.13 : 0.55),
            white.withValues(alpha: isDark ? 0.04 : 0.15),
          ],
        ),
        rimTop: white.withValues(alpha: isDark ? 0.34 : 0.95),
        rim: isDark
            ? white.withValues(alpha: 0.14)
            : onSurface.withValues(alpha: 0.12),
        shadow: black.withValues(alpha: isDark ? 0.70 : 0.16),
        shadowOffset: 12,
        shadowBlur: 26,
        shadowInset: 12,
      );

  /// Indicador do controle segmentado.
  HubSurface get hubThumb => HubSurface(
        base: white.withValues(alpha: isDark ? 0.17 : 0.92),
        sheen: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            white.withValues(alpha: isDark ? 0.12 : 0),
            white.withValues(alpha: 0),
          ],
        ),
        rimTop: white.withValues(alpha: isDark ? 0.34 : 1),
        rim: isDark
            ? white.withValues(alpha: 0)
            : onSurface.withValues(alpha: 0.06),
        shadow: black.withValues(alpha: isDark ? 0.60 : 0.22),
        shadowOffset: 4,
        shadowBlur: 12,
        shadowInset: 4,
      );
}
