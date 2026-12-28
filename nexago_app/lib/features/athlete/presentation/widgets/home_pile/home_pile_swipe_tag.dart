import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';

/// "Depois" ou "Já vi": o que soltar o cartão vai fazer. Aparece por baixo
/// dele conforme sai do lugar e acende quando já vale.
class HomePileSwipeTag extends StatelessWidget {
  const HomePileSwipeTag({
    super.key,
    required this.acknowledges,
    required this.isArmed,
  });

  static const double height = 44;

  final bool acknowledges;
  final bool isArmed;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final still = MediaQuery.disableAnimationsOf(context);
    final idle = colors.isDark ? const Color(0xF5303036) : AppColors.white;
    final (fill, ink) = isArmed
        ? (colors.onSurface, colors.canvas)
        : (idle, colors.onSurface);
    return ExcludeSemantics(
      child: AnimatedScale(
        scale: isArmed ? 1.12 : 1,
        duration: still ? Duration.zero : AppMotion.base,
        curve: Curves.easeOutBack,
        child: AnimatedContainer(
          duration: still ? Duration.zero : AppMotion.fast,
          height: height,
          padding: const EdgeInsets.only(left: 14, right: 18),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: AppRadii.pillAll,
            boxShadow: [
              BoxShadow(
                color: AppColors.black.withValues(
                  alpha: colors.isDark ? 0.5 : 0.18,
                ),
                blurRadius: 30,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                acknowledges ? Icons.check_rounded : Icons.schedule_rounded,
                size: 20,
                color: ink,
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                acknowledges ? 'Já vi' : 'Depois',
                style: AppTypography.soraRegular(
                  fontSize: 17,
                  letterSpacing: -0.4,
                  color: ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
