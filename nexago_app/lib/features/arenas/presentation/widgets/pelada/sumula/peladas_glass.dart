import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../../../../core/theme/app_theme_colors.dart';
import 'sumula_look.dart';

/// O vidro da barra do topo. A força entra no desfoque e nas cores, e não numa
/// camada de opacidade: dentro dela o filtro não enxerga o fundo.
abstract final class PeladasGlass {
  PeladasGlass._();

  /// Distância rolada em que ele acende por inteiro.
  static const double _fade = 20;
  static const double _sigma = 24;
  static const double _saturation = 1.6;

  static double strengthAfter(double travelled) =>
      (travelled / _fade).clamp(0.0, 1.0);

  static ui.ImageFilter blur(double strength) {
    final s = 1 + (_saturation - 1) * strength;
    const r = 0.2126, g = 0.7152, b = 0.0722;
    return ui.ImageFilter.compose(
      outer: ui.ColorFilter.matrix([
        r + (1 - r) * s, g - g * s, b - b * s, 0, 0, //
        r - r * s, g + (1 - g) * s, b - b * s, 0, 0,
        r - r * s, g - g * s, b + (1 - b) * s, 0, 0,
        0, 0, 0, 1, 0,
      ]),
      inner: ui.ImageFilter.blur(
        sigmaX: _sigma * strength,
        sigmaY: _sigma * strength,
      ),
    );
  }

  static void paint(
    Canvas canvas,
    Rect rect,
    double strength, {
    required Color fill,
    required Color line,
  }) {
    Color faded(Color c) => c.withValues(alpha: c.a * strength);
    canvas
      ..drawRect(rect, Paint()..color = faded(fill))
      ..drawRect(
        Rect.fromLTRB(rect.left, rect.bottom - 1, rect.right, rect.bottom),
        Paint()..color = faded(line),
      );
  }
}

/// O mesmo vidro, sem filtro para receber: a página vazia, carregando ou com
/// erro, quando o conteúdo passa por baixo da barra.
class PeladasGlassBar extends StatelessWidget {
  const PeladasGlassBar({
    super.key,
    required this.controller,
    required this.height,
    required this.from,
  });

  final ScrollController controller;
  final double height;
  final double from;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: controller,
        builder: (_, _) {
          final pixels = controller.hasClients ? controller.offset : 0.0;
          final strength = PeladasGlass.strengthAfter(pixels - from);
          if (strength == 0) return const SizedBox.shrink();
          return ClipRect(
            child: BackdropFilter(
              filter: PeladasGlass.blur(strength),
              child: CustomPaint(
                size: Size(double.infinity, height),
                painter: _GlassPainter(
                  strength,
                  SumulaLook.glass(colors),
                  SumulaLook.glassLine(colors),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _GlassPainter extends CustomPainter {
  const _GlassPainter(this.strength, this.fill, this.line);

  final double strength;
  final Color fill;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) => PeladasGlass.paint(
        canvas,
        Offset.zero & size,
        strength,
        fill: fill,
        line: line,
      );

  @override
  bool shouldRepaint(_GlassPainter old) =>
      old.strength != strength || old.fill != fill || old.line != line;
}
