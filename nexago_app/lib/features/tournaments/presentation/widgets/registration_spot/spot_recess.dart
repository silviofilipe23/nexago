import 'package:flutter/material.dart';

import 'spot_look.dart';

/// Uma peça cavada no estojo: escura na quina de cima, com um fio de luz na de
/// baixo.
class SpotRecess extends StatelessWidget {
  const SpotRecess({
    super.key,
    required this.radius,
    required this.child,
    this.depth = 8,
  });

  final double radius;

  /// Quanto a sombra desce da borda de cima.
  final double depth;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _RecessPainter(
      palette: SpotPalette.of(context),
      radius: radius,
      depth: depth,
    ),
    child: child,
  );
}

class _RecessPainter extends CustomPainter {
  const _RecessPainter({
    required this.palette,
    required this.radius,
    required this.depth,
  });

  final SpotPalette palette;
  final double radius;
  final double depth;

  static const double _lightWidth = 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    canvas
      ..drawRRect(shape.inflate(1), Paint()..color = palette.recessRing)
      ..drawRRect(shape, Paint()..color = palette.recess);
    paintInnerShade(
      canvas,
      Path()..addRRect(shape),
      color: palette.recessShade,
      offset: Offset(0, depth),
      blur: depth * 2,
    );
    canvas.drawRRect(
      shape.deflate(_lightWidth / 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _lightWidth
        ..shader = LinearGradient(
          begin: Alignment.center,
          end: Alignment.bottomCenter,
          colors: [
            palette.recessLight.withValues(alpha: 0),
            palette.recessLight,
          ],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_RecessPainter old) =>
      old.palette.isDark != palette.isDark ||
      old.radius != radius ||
      old.depth != depth;
}

/// Sombra por dentro de [shape], caindo de [offset] (o `inset` do CSS).
void paintInnerShade(
  Canvas canvas,
  Path shape, {
  required Color color,
  required Offset offset,
  required double blur,
}) {
  final around = shape.getBounds().inflate(blur * 2 + offset.distance);
  final cast = Path()
    ..fillType = PathFillType.evenOdd
    ..addRect(around)
    ..addPath(shape, offset);
  canvas
    ..save()
    ..clipPath(shape)
    ..drawPath(
      cast,
      Paint()
        ..color = color
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur / 2),
    )
    ..restore();
}
