import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../athlete/presentation/jogar/widgets/jogar_look.dart';
import 'palco_metrics.dart';

/// Elipse de luz (ou de sombra) que some na borda.
void paintPalcoEllipse(
  Canvas canvas, {
  required Offset center,
  required Size radii,
  required List<Color> colors,
  List<double>? stops,
}) {
  final radius = radii.width;
  canvas
    ..save()
    ..translate(center.dx, center.dy)
    ..scale(1, radii.height / radius)
    ..drawCircle(
      Offset.zero,
      radius,
      Paint()
        ..shader = RadialGradient(colors: colors, stops: stops).createShader(
          Rect.fromCircle(center: Offset.zero, radius: radius),
        ),
    )
    ..restore();
}

class PalcoGlow extends CustomPainter {
  const PalcoGlow({
    required this.center,
    required this.radii,
    required this.color,
  });

  final Offset center;
  final Size radii;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    paintPalcoEllipse(
      canvas,
      center: center,
      radii: radii,
      colors: [color, color.withValues(alpha: 0)],
    );
  }

  @override
  bool shouldRepaint(PalcoGlow old) =>
      old.center != center || old.radii != radii || old.color != color;
}

/// Os véus da foto aberta: escuro no alto (relógio), no pé e atrás do nome,
/// que tem de ser lido sobre qualquer capa.
class PalcoVeil extends CustomPainter {
  const PalcoVeil({required this.strength, required this.metrics});

  final double strength;
  final PalcoMetrics metrics;

  @override
  void paint(Canvas canvas, Size size) {
    if (strength <= 0) return;
    final height = metrics.photoHeight;
    final rect = Rect.fromLTWH(0, 0, metrics.size.width, size.height);
    Color veil(double alpha) =>
        JogarLook.ground.withValues(alpha: alpha * strength);
    double at(double y) => (y / height).clamp(0.0, 1.0);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [veil(0.40), veil(0), veil(0), veil(0.34)],
          stops: [
            0,
            at(math.min(110, metrics.titleTop)),
            at(math.max(110, metrics.titleTop - 42)),
            at(metrics.metaTop + 38),
          ],
        ).createShader(rect),
    );
    // Cobre o bloco de texto e um pouco mais, na largura que ele ocupar.
    final top = metrics.titleTop;
    final center = metrics.margins.left + 70;
    final reach = metrics.textRight - center;
    paintPalcoEllipse(
      canvas,
      center: Offset(center, top + (metrics.metaTop - top) * 0.66),
      radii: Size(
        math.max(290, reach * 1.35),
        math.max(150, (metrics.metaTop + metrics.metaLine - top) * 1.4),
      ),
      colors: [veil(0.80), veil(0.62), veil(0)],
      stops: const [0, 0.45, 1],
    );
  }

  @override
  bool shouldRepaint(PalcoVeil old) =>
      old.strength != strength || old.metrics != metrics;
}

/// O vidro da cápsula: escurece a foto desfocada, com o brilho no canto e o
/// fio de luz na borda.
class PalcoCapsuleGloss extends CustomPainter {
  const PalcoCapsuleGloss({required this.strength});

  final double strength;

  static const Color _tint = Color(0xFF0E0A09);

  @override
  void paint(Canvas canvas, Size size) {
    if (strength <= 0) return;
    final rect = Offset.zero & size;
    final radius =
        BorderRadius.circular(PalcoMetrics.capsuleHeight / 2 * strength);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          colors: [
            _tint.withValues(alpha: 0.56 * strength),
            _tint.withValues(alpha: 0.80 * strength),
          ],
          stops: const [0.4, 0.78],
        ).createShader(rect),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.white.withValues(alpha: 0.14 * strength),
            AppColors.white.withValues(alpha: 0.03 * strength),
          ],
          stops: const [0, 0.5],
        ).createShader(rect),
    );
    JogarEdgeLight(
      radius: radius,
      top: AppColors.white.withValues(alpha: 0.32 * strength),
      bottom: AppColors.white.withValues(alpha: 0.14 * strength),
    ).paint(canvas, size);
  }

  @override
  bool shouldRepaint(PalcoCapsuleGloss old) => old.strength != strength;
}
