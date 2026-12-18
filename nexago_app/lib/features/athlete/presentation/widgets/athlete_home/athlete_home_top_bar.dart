import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';

/// Topo da Início: avatar com o anel de XP, "Oi, Nome ⌄" e a frase do dia,
/// e à direita mensagens e sino. Sem arte de fundo: o topo é de app, não de
/// página, e o primeiro card aparece logo abaixo.
class AthleteHomeTopBar extends StatelessWidget {
  const AthleteHomeTopBar({
    super.key,
    required this.name,
    required this.tagline,
    required this.avatar,
    required this.xpProgress,
    required this.onIdentityTap,
    required this.identitySemanticLabel,
    required this.actions,
  });

  final String name;
  final String tagline;

  /// Avatar de 48 (com a moldura do Sand Rank quando ligada).
  final Widget avatar;

  /// Progresso no nível atual, de 0 a 1: pinta o anel em volta do avatar.
  final double xpProgress;

  /// Avatar e saudação abrem o menu da conta juntos.
  final VoidCallback onIdentityTap;
  final String identitySemanticLabel;
  final Widget actions;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.screenH,
        MediaQuery.paddingOf(context).top + 12,
        AppSpacing.screenH,
        0,
      ),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              button: true,
              label: identitySemanticLabel,
              excludeSemantics: true,
              child: InkWell(
                key: const Key('athlete-home-identity'),
                onTap: onIdentityTap,
                borderRadius: BorderRadius.circular(32),
                child: Row(
                  children: [
                    _XpRing(progress: xpProgress, child: avatar),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  'Oi, $name',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.soraRegular(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w700,
                                    color: colors.onSurface,
                                    letterSpacing: -0.4,
                                    height: 1.2,
                                  ),
                                ),
                              ),
                              Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 22,
                                color: colors.onSurfaceMuted,
                              ),
                            ],
                          ),
                          if (tagline.isNotEmpty)
                            Text(
                              tagline,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.ui(
                                fontSize: 13,
                                color: colors.onSurfaceMuted,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          actions,
        ],
      ),
    );
  }
}

/// Anel de XP em volta do avatar: o nível do atleta sem pílula extra.
class _XpRing extends StatelessWidget {
  const _XpRing({required this.progress, required this.child});

  static const double _size = 56;

  final double progress;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _size,
      height: _size,
      child: CustomPaint(
        painter: _RingPainter(
          progress: progress.clamp(0, 1).toDouble(),
          track: context.themeColors.onSurface.withValues(alpha: 0.12),
        ),
        child: Center(child: child),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({required this.progress, required this.track});

  static const double _stroke = 3;

  final double progress;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final arc = rect.deflate(_stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(arc, 0, math.pi * 2, false, paint..color = track);
    if (progress <= 0) return;
    canvas.drawArc(
      arc,
      -math.pi / 2,
      math.pi * 2 * progress,
      false,
      paint..color = AppColors.brand,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.track != track;
}
