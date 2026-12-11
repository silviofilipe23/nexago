import 'package:flutter/material.dart';

import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';

/// Tinta da cor do jeito de jogar sobre o card: o bastante para distinguir as
/// quatro portas sem brigar com o texto.
const double _tintAlpha = 0.12;
const double _borderAlpha = 0.32;

/// Porta grande da aba Jogar: cor do jeito de jogar, ícone grande no canto,
/// título e uma linha de descrição embaixo.
class JogarDoorCard extends StatefulWidget {
  const JogarDoorCard({
    super.key,
    required this.title,
    required this.description,
    required this.icon,
    required this.accent,
    required this.onTap,
    this.badge,
  });

  /// Proporção largura/altura: mais alto que largo, como no protótipo.
  static const double aspectRatio = 0.82;

  static const double pressedScale = 0.96;

  final String title;
  final String description;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;

  /// Selo claro no canto ("2 pendentes").
  final String? badge;

  @override
  State<JogarDoorCard> createState() => _JogarDoorCardState();
}

class _JogarDoorCardState extends State<JogarDoorCard> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final badge = widget.badge;
    final tint = Color.alphaBlend(
      widget.accent.withValues(alpha: _tintAlpha),
      colors.surfaceCard,
    );

    return Semantics(
      button: true,
      label: badge == null
          ? '${widget.title}. ${widget.description}'
          : '${widget.title}, $badge. ${widget.description}',
      excludeSemantics: true,
      onTap: widget.onTap,
      child: AspectRatio(
        aspectRatio: JogarDoorCard.aspectRatio,
        child: AnimatedScale(
          scale: _pressed ? JogarDoorCard.pressedScale : 1,
          duration: AppMotion.fast,
          curve: AppMotion.curve,
          child: Material(
            color: tint,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: AppRadii.xlAll,
              side: BorderSide(
                color: widget.accent.withValues(alpha: _borderAlpha),
              ),
            ),
            child: InkWell(
              onTap: widget.onTap,
              onHighlightChanged: _setPressed,
              child: Stack(
                children: [
                  Positioned(
                    top: AppSpacing.md,
                    right: AppSpacing.md,
                    child: Icon(widget.icon, size: 56, color: widget.accent),
                  ),
                  if (badge != null)
                    Positioned(
                      top: AppSpacing.md,
                      left: AppSpacing.md,
                      child: _Badge(label: badge),
                    ),
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md + 2),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.titleS.copyWith(
                              color: colors.onSurface,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            widget.description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.bodyS.copyWith(
                              fontSize: 12,
                              height: 1.35,
                              color: colors.onSurfaceMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: colors.onSurface,
        borderRadius: AppRadii.pillAll,
      ),
      child: Text(
        label,
        style: AppTypography.labelS.copyWith(
          fontSize: 11,
          height: 1.25,
          fontWeight: FontWeight.w700,
          color: colors.canvas,
        ),
      ),
    );
  }
}
