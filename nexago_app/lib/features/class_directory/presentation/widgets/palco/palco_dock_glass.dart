import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/peladas_glass.dart';
import 'palco_look.dart';

/// Vidro com o fio de luz, e a sombra só por fora: por baixo ela sujaria o
/// desfoque.
class PalcoDockGlass extends StatelessWidget {
  const PalcoDockGlass({super.key, required this.child, this.solid});

  final Widget child;

  /// Cor cheia no lugar do desfoque, quando atrás da doca não passa nada.
  final Color? solid;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final radius = BorderRadius.circular(PalcoLook.dockRadius);
    Color white(double alpha) =>
        AppColors.white.withValues(alpha: colors.isDark ? alpha : 0);
    final glass = CustomPaint(
      foregroundPainter: PalcoLook.edge(
        colors,
        radius: PalcoLook.dockRadius,
        top: 0.28,
        bottom: 0.11,
      ),
      child: ColoredBox(
        color: solid ?? PalcoLook.dock(colors),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: const Alignment(-0.6, -3),
              end: const Alignment(0.6, 3),
              colors: [white(0.15), white(0.05)],
              stops: const [0, 0.55],
            ),
          ),
          child: child,
        ),
      ),
    );
    return CustomPaint(
      painter: _DockShadow(
        AppColors.black.withValues(alpha: colors.isDark ? 0.55 : 0.18),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: solid == null
            ? BackdropFilter(filter: PeladasGlass.blur(1), child: glass)
            : glass,
      ),
    );
  }
}

class _DockShadow extends CustomPainter {
  const _DockShadow(this.color);

  final Color color;

  static const double _drop = 18;
  static const double _blur = 40;

  @override
  void paint(Canvas canvas, Size size) {
    final dock = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(PalcoLook.dockRadius),
    );
    canvas
      ..save()
      ..clipPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(dock.outerRect.inflate(2 * _blur))
          ..addRRect(dock),
      )
      ..drawRRect(
        dock.shift(const Offset(0, _drop)),
        Paint()
          ..color = color
          ..maskFilter = MaskFilter.blur(
            BlurStyle.normal,
            Shadow.convertRadiusToSigma(_blur),
          ),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_DockShadow old) => old.color != color;
}
