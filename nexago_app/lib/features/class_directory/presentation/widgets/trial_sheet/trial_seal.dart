import 'dart:ui' show PathMetric;

import 'package:flutter/widgets.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../palco/palco_look.dart';
import 'trial_sheet_look.dart';

/// Selo da marcada, no lugar das vagas: o certo, que carimba e se risca, ou o
/// relógio de quem espera o centro.
class TrialSeal extends StatelessWidget {
  const TrialSeal({super.key, required this.pending, required this.fresh});

  final bool pending;

  /// Acabou de agendar: o certo entra carimbando.
  final bool fresh;

  static const double _size = 64;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: _size,
        child: pending ? _waiting(context) : _stamped(context),
      );

  Widget _stamped(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: fresh ? 0 : 1, end: 1),
        duration: PalcoLook.motion(context, TrialSheetLook.stamp),
        builder: (_, t, _) => CustomPaint(painter: _CheckPainter(t)),
      );

  Widget _waiting(BuildContext context) {
    final color = context.themeColors.pending;
    return CustomPaint(painter: _ClockPainter(color));
  }
}

class _CheckPainter extends CustomPainter {
  const _CheckPainter(this.t);

  /// 0 a 1 em [TrialSheetLook.stamp].
  final double t;

  static const Interval _stamp =
      Interval(0, 0.66, curve: Cubic(0.2, 0.8, 0.2, 1));
  static const Interval _draw =
      Interval(0.34, 0.96, curve: Cubic(0.2, 0.8, 0.2, 1));
  static const Interval _wave = Interval(0.3, 1);
  static const double _fromScale = 0.4;
  static const double _overshoot = 0.08;
  static const double _icon = 36;
  static const double _grid = 24;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2;
    final wave = _wave.transform(t);
    if (wave > 0 && wave < 1) {
      canvas.drawCircle(
        center,
        radius * (0.8 + 0.75 * wave),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = AppColors.win.withValues(alpha: 0.7 * (1 - wave)),
      );
    }
    final p = _stamp.transform(t);
    if (p <= 0) return;
    // Passa um pouco do tamanho e assenta.
    final bump = p < 1 ? _overshoot * 4 * p * (1 - p) : 0;
    final disc = Rect.fromCircle(center: Offset.zero, radius: radius);
    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..scale(_fromScale + (1 - _fromScale) * p + bump)
      ..drawCircle(
        const Offset(0, 12),
        radius - 8,
        Paint()
          ..color = AppColors.win.withValues(alpha: 0.6 * p)
          ..maskFilter = MaskFilter.blur(
            BlurStyle.normal,
            Shadow.convertRadiusToSigma(32),
          ),
      )
      ..drawCircle(
        Offset.zero,
        radius,
        Paint()..color = AppColors.win.withValues(alpha: p),
      )
      ..drawCircle(
        Offset.zero,
        radius - 0.5,
        Paint()
          ..style = PaintingStyle.stroke
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.center,
            colors: [
              AppColors.white.withValues(alpha: 0.5 * p),
              AppColors.white.withValues(alpha: 0),
            ],
          ).createShader(disc),
      )
      ..scale(_icon / _grid)
      ..translate(-_grid / 2, -_grid / 2);
    final check = Path()
      ..moveTo(5, 12.5)
      ..lineTo(10, 17.5)
      ..lineTo(19.5, 7);
    final drawn = Path();
    for (final PathMetric m in check.computeMetrics()) {
      drawn.addPath(
        m.extractPath(0, m.length * _draw.transform(t)),
        Offset.zero,
      );
    }
    canvas
      ..drawPath(
        drawn,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.8
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = PalcoLook.onWin,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_CheckPainter old) => old.t != t;
}

class _ClockPainter extends CustomPainter {
  const _ClockPainter(this.color);

  final Color color;

  static const double _ring = 2;
  static const double _scale = 38 / 24;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2;
    Offset at(double x, double y) => center + Offset(x - 12, y - 12) * _scale;
    canvas
      ..drawCircle(
        center,
        radius,
        Paint()..color = color.withValues(alpha: 0.14),
      )
      ..drawCircle(
        center,
        radius - _ring / 2,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _ring
          ..color = color,
      )
      ..drawPath(
        Path()..addPolygon([at(12, 6.5), at(12, 12.2), at(15.8, 14.5)], false),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2 * _scale
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = color,
      );
  }

  @override
  bool shouldRepaint(_ClockPainter old) => old.color != color;
}
