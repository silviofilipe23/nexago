import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';

/// "Tudo em dia": o baralho acabou. Sobe de leve e o visto se desenha.
class TriageAllClear extends StatefulWidget {
  const TriageAllClear({super.key, required this.message});

  final String message;

  @override
  State<TriageAllClear> createState() => _TriageAllClearState();
}

class _TriageAllClearState extends State<TriageAllClear>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entry = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
  );
  late final Animation<double> _arrival = _entry.drive(
    CurveTween(curve: const Interval(0, 0.52, curve: Curves.easeOutCubic)),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _entry.value = 1;
    } else if (_entry.value == 0) {
      _entry.forward();
    }
  }

  @override
  void dispose() {
    _entry.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _arrival,
    child: SlideTransition(
      position: _arrival.drive(
        Tween(begin: const Offset(0, 0.06), end: Offset.zero),
      ),
      child: _block(context.themeColors),
    ),
  );

  Widget _block(AppThemeColors colors) => Semantics(
    container: true,
    liveRegion: true,
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.xxl),
      decoration: BoxDecoration(
        color: colors.isDark ? colors.surfaceRaised : colors.surfaceCard,
        borderRadius: BorderRadius.circular(28),
        border: colors.isDark
            ? null
            : Border.all(color: colors.onSurface.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedBuilder(
            animation: _entry,
            builder: (_, _) => CustomPaint(
              size: const Size.square(52),
              painter: _DrawnCheck(progress: _entry.value, color: colors.win),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Tudo em dia',
            style: AppTypography.soraRegular(
              fontSize: 28,
              letterSpacing: -0.6,
              height: 1.15,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            widget.message,
            style: AppTypography.ui(
              fontSize: 16,
              height: 1.4,
              color: colors.onSurfaceMuted,
            ),
          ),
        ],
      ),
    ),
  );
}

/// O anel se fecha e o visto se desenha dentro dele.
class _DrawnCheck extends CustomPainter {
  const _DrawnCheck({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final ring = const Interval(
      0,
      0.875,
      curve: Curves.easeInOutCubic,
    ).transform(progress);
    final check = const Interval(
      0.475,
      1,
      curve: Curves.easeInOutCubic,
    ).transform(progress);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawArc(
      (Offset.zero & size).deflate(1.5),
      -math.pi / 2,
      math.pi * 2 * ring,
      false,
      stroke..strokeWidth = 2.5,
    );
    if (check == 0) return;
    final path = Path()
      ..moveTo(16, 27)
      ..relativeLineTo(7, 7)
      ..relativeLineTo(14, -15);
    final metric = path.computeMetrics().single;
    canvas.drawPath(
      metric.extractPath(0, metric.length * check),
      stroke..strokeWidth = 3.5,
    );
  }

  @override
  bool shouldRepaint(_DrawnCheck oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}
