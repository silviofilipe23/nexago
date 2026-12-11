import 'package:flutter/material.dart';

import '../../../../../core/theme/app_borders.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import 'jogar_badge_pill.dart';

const double _pressedScale = 0.97;

/// Card compacto do hub Jogar (Clubinho, Bora Jogar): ícone com a cor do
/// jeito de jogar e selo em cima, título e descrição embaixo.
class JogarCompactCard extends StatefulWidget {
  const JogarCompactCard({
    super.key,
    required this.title,
    required this.description,
    required this.icon,
    required this.accent,
    required this.onTap,
    this.badge,
    this.roomy = false,
  });

  final String title;
  final String description;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;
  final String? badge;

  /// Tablet: mais respiro, descrição em duas linhas e seta à direita.
  final bool roomy;

  @override
  State<JogarCompactCard> createState() => _JogarCompactCardState();
}

class _JogarCompactCardState extends State<JogarCompactCard> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final badge = widget.badge;
    final roomy = widget.roomy;
    final padding = roomy ? 16.0 : 12.0;

    return Semantics(
      button: true,
      label: badge == null
          ? '${widget.title}. ${widget.description}'
          : '${widget.title}, $badge. ${widget.description}',
      excludeSemantics: true,
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? _pressedScale : 1,
        duration: AppMotion.fast,
        curve: AppMotion.curve,
        child: Material(
          color: colors.surfaceCard,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadii.xlAll,
            side: AppBorders.baseSide(colors),
          ),
          child: InkWell(
            onTap: widget.onTap,
            onHighlightChanged: _setPressed,
            child: Padding(
              padding: EdgeInsets.all(padding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: roomy ? 40 : 36,
                        height: roomy ? 40 : 36,
                        decoration: BoxDecoration(
                          color: widget.accent.withValues(alpha: 0.15),
                          borderRadius: AppRadii.mdAll,
                        ),
                        child: Icon(
                          widget.icon,
                          size: roomy ? 21 : 19,
                          color: widget.accent,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          heightFactor: 1,
                          child: badge == null
                              ? null
                              : JogarBadgePill(
                                  label: badge,
                                  color: widget.accent,
                                  // Celular: só o número colorido, como no
                                  // protótipo; tablet: pílula.
                                  background: roomy
                                      ? widget.accent.withValues(alpha: 0.12)
                                      : Colors.transparent,
                                  dense: !roomy,
                                ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: roomy ? 16 : 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.titleS.copyWith(
                                fontSize: roomy ? 18 : 16,
                                height: 1.25,
                                fontWeight: FontWeight.w700,
                                color: colors.onSurface,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              widget.description,
                              maxLines: roomy ? 2 : 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.bodyS.copyWith(
                                fontSize: 13,
                                height: 1.35,
                                color: colors.onSurfaceMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (roomy) ...[
                        const SizedBox(width: 8),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                          color: colors.onSurfaceMuted,
                        ),
                      ],
                    ],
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
