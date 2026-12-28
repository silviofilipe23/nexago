import 'package:flutter/material.dart';

import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import 'jogar_badge_pill.dart';
import 'jogar_look.dart';
import 'jogar_pressable.dart';

const double _minHeight = 116;
const double _iconSize = 30;

/// Mancha de cor atrás do ícone.
const double _glowRadius = 130;

/// Card compacto do hub Jogar (Clubinho, Bora Jogar): fundo tingido pela cor
/// do jeito de jogar, ícone e selo em cima, título e descrição embaixo.
class JogarCompactCard extends StatelessWidget {
  const JogarCompactCard({
    super.key,
    required this.title,
    required this.description,
    required this.icon,
    required this.accent,
    required this.onTap,
    this.badge,
    this.badgeFilled = false,
  });

  final String title;
  final String description;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;
  final String? badge;

  /// Selo em pílula cheia: o que espera ação do atleta.
  final bool badgeFilled;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final badge = this.badge;

    return JogarPressable(
      semanticLabel: jogarDoorSemanticLabel(
        title: title,
        description: description,
        badge: badge,
      ),
      onTap: onTap,
      edge: JogarEdgeLight.card(colors),
      background: _Tint(accent: accent),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _minHeight),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: 14,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(icon, size: _iconSize, color: accent),
                  const SizedBox(width: AppSpacing.sm),
                  if (badge != null)
                    Expanded(
                      child: JogarBadgePill(
                        label: badge,
                        alignment: Alignment.centerRight,
                        color: badgeFilled ? _onAccent(colors) : accent,
                        fill: badgeFilled ? accent : null,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTypography.titleM.copyWith(
                      fontSize: 17,
                      height: 1.25,
                      color: colors.onSurface,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    description,
                    style: AppTypography.bodyS.copyWith(
                      letterSpacing: 0,
                      fontSize: 13,
                      color: colors.onSurfaceMuted,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// No escuro a cor do destino é clara; no claro, profunda.
  static Color _onAccent(AppThemeColors colors) =>
      colors.isDark ? JogarLook.onVivid : colors.white;
}

class _Tint extends StatelessWidget {
  const _Tint({required this.accent});

  final Color accent;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final strength = colors.isDark ? 0.30 : 0.18;
    return LayoutBuilder(
      builder: (context, constraints) => ColoredBox(
        color: JogarLook.card(colors),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(-0.66, -0.55),
              radius: _glowRadius / constraints.biggest.shortestSide,
              colors: [
                accent.withValues(alpha: strength),
                accent.withValues(alpha: strength * 0.3),
                accent.withValues(alpha: 0),
              ],
              stops: const [0, 0.55, 1],
            ),
          ),
        ),
      ),
    );
  }
}
