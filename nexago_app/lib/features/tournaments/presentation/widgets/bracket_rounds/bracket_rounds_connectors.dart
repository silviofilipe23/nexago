import 'dart:math' as math;

import 'package:flutter/rendering.dart';

/// Um jogo da próxima fase e os que o alimentam, já em coordenadas da tela.
class BracketRoundsJunction {
  const BracketRoundsJunction({
    required this.startX,
    required this.endX,
    required this.targetY,
    required this.feeders,
  });

  final double startX;
  final double endX;
  final double targetY;
  final List<BracketRoundsFeeder> feeders;
}

class BracketRoundsFeeder {
  const BracketRoundsFeeder({
    required this.y,
    required this.decided,
    required this.isAthletePath,
  });

  final double y;

  /// Jogo encerrado: linha cheia. Em aberto, tracejada — quem avança ainda não
  /// existe.
  final bool decided;
  final bool isAthletePath;
}

/// Cotovelos entre uma fase e a seguinte.
class BracketRoundsConnectorsPainter extends CustomPainter {
  const BracketRoundsConnectorsPainter({
    required this.junctions,
    required this.color,
    required this.athleteColor,
  });

  final List<BracketRoundsJunction> junctions;
  final Color color;
  final Color athleteColor;

  static const _stroke = 2.0;
  static const _radius = 12.0;

  @override
  void paint(Canvas canvas, Size size) {
    // O caminho do atleta por último: onde as linhas se encontram, ele manda.
    for (final junction in junctions) {
      _paintJunction(canvas, junction, athlete: false);
    }
    for (final junction in junctions) {
      _paintJunction(canvas, junction, athlete: true);
    }
  }

  void _paintJunction(
    Canvas canvas,
    BracketRoundsJunction junction, {
    required bool athlete,
  }) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..color = athlete ? athleteColor : color;
    final midX = (junction.startX + junction.endX) / 2;

    for (final feeder in junction.feeders) {
      if (feeder.isAthletePath != athlete) continue;
      final dy = junction.targetY - feeder.y;
      final radius = math.min(
        _radius,
        math.min(dy.abs(), midX - junction.startX),
      );
      final path = Path()..moveTo(junction.startX, feeder.y);
      if (dy.abs() < 0.5) {
        path.lineTo(midX, feeder.y);
      } else {
        path
          ..lineTo(midX - radius, feeder.y)
          ..quadraticBezierTo(
            midX,
            feeder.y,
            midX,
            feeder.y + radius * dy.sign,
          )
          ..lineTo(midX, junction.targetY);
      }
      _draw(canvas, path, paint, dashed: !feeder.decided);
    }

    // O trecho comum até o card é um só, senão o tracejado de um par cobriria
    // o cheio do outro.
    final stubIsAthlete = junction.feeders.any((f) => f.isAthletePath);
    if (stubIsAthlete != athlete) return;
    _draw(
      canvas,
      Path()
        ..moveTo(midX, junction.targetY)
        ..lineTo(junction.endX, junction.targetY),
      paint,
      dashed: !junction.feeders.every((f) => f.decided),
    );
  }

  void _draw(Canvas canvas, Path path, Paint paint, {required bool dashed}) {
    canvas.drawPath(dashed ? dashPath(path) : path, paint);
  }

  @override
  bool shouldRepaint(BracketRoundsConnectorsPainter oldDelegate) => true;
}

/// Traceja [source] mantendo o arredondado das curvas.
Path dashPath(Path source, {double dash = 4, double gap = 3.5}) {
  final out = Path();
  for (final metric in source.computeMetrics()) {
    var distance = 0.0;
    while (distance < metric.length) {
      out.addPath(
        metric.extractPath(distance, math.min(distance + dash, metric.length)),
        Offset.zero,
      );
      distance += dash + gap;
    }
  }
  return out;
}

/// Borda tracejada: vaga ainda sem dono (jogo no caminho do atleta, slot sem
/// dupla).
class BracketDashedBorderPainter extends CustomPainter {
  const BracketDashedBorderPainter({
    required this.color,
    required this.radius,
    this.strokeWidth = 1.5,
  });

  final Color color;
  final double radius;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(strokeWidth / 2);
    canvas.drawPath(
      dashPath(
        Path()
          ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius))),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(BracketDashedBorderPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.radius != radius ||
      oldDelegate.strokeWidth != strokeWidth;
}
