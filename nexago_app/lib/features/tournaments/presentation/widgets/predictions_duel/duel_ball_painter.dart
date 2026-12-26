import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../predictions_ranking/ranking_palette.dart';
import 'duel_ball.dart';

/// Desenha a bola numa grade de 24 × 24, escalada para o tamanho pedido.
class DuelBallPainter extends CustomPainter {
  const DuelBallPainter(this.kind);

  static const double _grid = 24;
  static const Offset _center = Offset(12, 12);
  static const double _radius = 11.4;
  static const double _stroke = 1.1;
  static const Color _line = RankingPalette.ground;
  static const Color _white = RankingPalette.ink;
  static const Color _tennis = Color(0xFFDDF24B);
  static const Color _neutralShade = Color(0xFFC9C9D1);

  final DuelBallKind kind;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / _grid, size.height / _grid);
    final fill = kind == DuelBallKind.tennis ? _tennis : _white;
    canvas
      ..drawCircle(_center, _radius, Paint()..color = fill)
      ..save()
      ..clipPath(
        Path()..addOval(Rect.fromCircle(center: _center, radius: _radius)),
      );
    switch (kind) {
      case DuelBallKind.volleyball:
        canvas.drawPath(_volleyballSeams, _pen(_line, _stroke));
      case DuelBallKind.tennis:
        _paintTennis(canvas);
      case DuelBallKind.football:
        _paintFootball(canvas);
      case DuelBallKind.neutral:
        _paintNeutral(canvas);
    }
    canvas
      ..restore()
      ..drawCircle(_center, _radius, _pen(_line, _stroke))
      ..restore();
  }

  static Paint _pen(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..strokeWidth = width;

  static final Path _volleyballSeams = Path()
    ..moveTo(11.1, 7.1)
    ..relativeArcToPoint(
      const Offset(11.5, 4.3),
      radius: const Radius.circular(16.55),
    )
    ..moveTo(12, 12)
    ..relativeArcToPoint(
      const Offset(-9.7, 5.2),
      radius: const Radius.circular(12.6),
    )
    ..moveTo(16.8, 13.6)
    ..relativeArcToPoint(
      const Offset(-9.8, 8.3),
      radius: const Radius.circular(16.55),
    )
    ..moveTo(21.6, 17.5)
    ..relativeArcToPoint(
      const Offset(-9.6, -5.5),
      radius: const Radius.circular(12.8),
      clockwise: false,
    )
    ..relativeArcToPoint(
      const Offset(-0.2, -11.2),
      radius: const Radius.circular(13.3),
    )
    ..moveTo(5.7, 2.8)
    ..relativeArcToPoint(
      const Offset(2.5, 12.5),
      radius: const Radius.circular(16.55),
      clockwise: false,
    );

  /// A costura branca em duas curvas que se dão as costas, com fio escuro para
  /// não sumir no amarelo.
  void _paintTennis(Canvas canvas) {
    const tilt = -math.pi / 7;
    const seamRadius = 9.0;
    const seamReach = 13.2;
    canvas
      ..save()
      ..translate(_center.dx, _center.dy)
      ..rotate(tilt);
    for (final x in [-seamReach, seamReach]) {
      canvas
        ..drawCircle(Offset(x, 0), seamRadius, _pen(_line, 2.6))
        ..drawCircle(Offset(x, 0), seamRadius, _pen(_white, 1.3));
    }
    canvas.restore();
  }

  /// Gomos de bola de futebol: um pentágono no meio, cinco na borda.
  void _paintFootball(Canvas canvas) {
    const inner = 4.1;
    const seamEnd = 7.9;
    const outer = 11.6;
    const outerSize = 3.9;
    final seam = _pen(_line, _stroke);
    final patch = Paint()..color = _line;
    canvas.drawPath(_pentagon(_center, inner, -math.pi / 2), patch);
    for (var i = 0; i < 5; i++) {
      final angle = -math.pi / 2 + i * 2 * math.pi / 5;
      final between = angle + math.pi / 5;
      final joint = _polar(angle, seamEnd);
      canvas
        ..drawLine(_polar(angle, inner), joint, seam)
        ..drawPath(
          _pentagon(_polar(angle, outer), outerSize, angle + math.pi),
          patch,
        )
        ..drawLine(_polar(between, 9.2), _polar(between, _radius), seam)
        ..drawLine(_polar(between, 9.2), _polar(angle + 0.24, 9.2), seam)
        ..drawLine(
          _polar(between, 9.2),
          _polar(angle + 2 * math.pi / 5 - 0.24, 9.2),
          seam,
        );
    }
  }

  /// Uma bola lisa, só com volume: serve a qualquer esporte.
  void _paintNeutral(Canvas canvas) {
    final shade = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: _center, radius: _radius)),
      Path()..addOval(
        Rect.fromCircle(center: const Offset(9.4, 8.8), radius: _radius),
      ),
    );
    canvas
      ..drawPath(shade, Paint()..color = _neutralShade)
      ..drawArc(
        Rect.fromCircle(center: _center, radius: 7.6),
        math.pi * 1.05,
        math.pi * 0.38,
        false,
        _pen(_line, _stroke),
      );
  }

  static Offset _polar(double angle, double radius) =>
      _center + Offset.fromDirection(angle, radius);

  static Path _pentagon(Offset center, double radius, double angle) =>
      Path()..addPolygon([
        for (var i = 0; i < 5; i++)
          center + Offset.fromDirection(angle + i * 2 * math.pi / 5, radius),
      ], true);

  @override
  bool shouldRepaint(DuelBallPainter old) => old.kind != kind;
}
