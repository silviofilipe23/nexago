import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/home_pile/home_pile_card.dart';
import 'home_pile_palette.dart';

/// O clarão atrás da pilha, na cor do cartão da frente. Muda junto com ele.
class HomePilePageAura extends StatelessWidget {
  const HomePilePageAura({super.key, required this.tone});

  final HomePileTone tone;

  static const double _bleed = 60;
  static const double _topBleed = 40;
  static const double _height = 560;
  static const Duration _change = Duration(milliseconds: 520);

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned(
        top: -_topBleed,
        left: -_bleed,
        right: -_bleed,
        height: _height,
        child: TweenAnimationBuilder<Color?>(
          tween: ColorTween(end: _glow(context)),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : _change,
          curve: Curves.ease,
          builder: (_, color, _) => DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                colors: [
                  color ?? Colors.transparent,
                  (color ?? Colors.transparent).withValues(alpha: 0),
                ],
              ),
            ),
          ),
        ),
      ),
    ],
  );

  Color _glow(BuildContext context) {
    final palette = homePilePaletteOf(context, tone);
    if (!context.themeColors.isDark) {
      return palette.surface.withValues(alpha: 0.9);
    }
    // O destaque do neutro é branco: aceso, viraria um farol.
    final color = tone == HomePileTone.neutral
        ? palette.surface
        : Color.lerp(palette.accent, AppColors.black, 0.35);
    return (color ?? palette.surface).withValues(alpha: 0.42);
  }
}
