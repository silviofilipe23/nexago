import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';

/// Setas, traços e "4 de 11" logo abaixo do baralho.
class SpotlightPager extends StatelessWidget {
  const SpotlightPager({
    super.key,
    required this.index,
    required this.count,
    required this.onPrevious,
    required this.onNext,
  });

  static const double height = 48;

  static const int _maxTicks = 11;
  static const double _tickWidth = 8;
  static const double _currentTickWidth = 20;
  static const double _tickGap = 4;
  static const double _arrowExtent = 48;
  static const Duration _tickMotion = Duration(milliseconds: 240);

  final int index;
  final int count;

  /// Nulo desliga a seta (ponta do baralho).
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  /// Quantos traços cabem em [available] sem empurrar o contador.
  static int ticksThatFit(double available, int count) {
    final room = available - _currentTickWidth;
    final extra = room <= 0 ? 0 : (room / (_tickWidth + _tickGap)).floor();
    return math.min(count, (extra + 1).clamp(1, _maxTicks));
  }

  /// Primeiro traço da janela deslizante, mantendo o atual no meio.
  static int windowStart(int index, int count, int visible) {
    if (count <= visible) return 0;
    return (index - visible ~/ 2).clamp(0, count - visible);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final position = '${index + 1} de $count';
    final counter = Text(
      position,
      maxLines: 1,
      style: AppTypography.mono(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: colors.onSurface,
        height: 16 / 12,
      ),
    );

    return SizedBox(
      height: height,
      child: Row(
        children: [
          _PagerArrow(
            icon: Icons.chevron_left_rounded,
            label: 'Pôster anterior',
            onTap: onPrevious,
          ),
          Expanded(
            child: Semantics(
              label: 'Pôster $position',
              liveRegion: true,
              excludeSemantics: true,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final textScale = MediaQuery.textScalerOf(context).scale(12);
                  // Reserva do contador: até "99 de 99" na fonte escalada.
                  final counterRoom = textScale * 5.4 + 12;
                  final visible = ticksThatFit(
                    constraints.maxWidth - counterRoom,
                    count,
                  );
                  final start = windowStart(index, count, visible);
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = start; i < start + visible; i++)
                        _PagerTick(
                          current: i == index,
                          last: i == start + visible - 1,
                        ),
                      const SizedBox(width: 12),
                      counter,
                    ],
                  );
                },
              ),
            ),
          ),
          _PagerArrow(
            icon: Icons.chevron_right_rounded,
            label: 'Próximo pôster',
            onTap: onNext,
          ),
        ],
      ),
    );
  }
}

class _PagerTick extends StatelessWidget {
  const _PagerTick({required this.current, required this.last});

  final bool current;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Padding(
      padding: EdgeInsets.only(right: last ? 0 : SpotlightPager._tickGap),
      child: AnimatedContainer(
        duration: reduceMotion ? Duration.zero : SpotlightPager._tickMotion,
        curve: Curves.easeOut,
        width: current
            ? SpotlightPager._currentTickWidth
            : SpotlightPager._tickWidth,
        height: 4,
        decoration: BoxDecoration(
          color: current
              ? AppColors.brand
              : colors.onSurface.withValues(alpha: 0.28),
          borderRadius: AppRadii.pillAll,
        ),
      ),
    );
  }
}

class _PagerArrow extends StatelessWidget {
  const _PagerArrow({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final enabled = onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        radius: 24,
        child: SizedBox.square(
          dimension: SpotlightPager._arrowExtent,
          child: Icon(
            icon,
            size: 24,
            color: colors.onSurface.withValues(alpha: enabled ? 1 : 0.28),
          ),
        ),
      ),
    );
  }
}
