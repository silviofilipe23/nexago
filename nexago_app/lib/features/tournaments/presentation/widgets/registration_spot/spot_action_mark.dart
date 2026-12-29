import 'package:flutter/material.dart';

import 'spot_atoms.dart';
import 'spot_holes.dart';

/// A vaga em miniatura no botão principal, com todos os lugares cheios.
class SpotSeatsMark extends StatelessWidget {
  const SpotSeatsMark({super.key, required this.size, required this.color});

  /// Lugares da vaga.
  final int size;
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: size == 1 ? _MarkMetrics.single : _MarkMetrics.pair,
    painter: _SeatsPainter(size: size, color: color),
  );
}

/// A mesma miniatura no botão de guardar: um lugar cheio e um esperando.
class SpotHeldMark extends StatelessWidget {
  const SpotHeldMark({super.key, required this.seat, required this.held});

  final Color seat;
  final Color held;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: _MarkMetrics.pair,
    painter: _HeldPainter(seat: seat, held: held),
  );
}

abstract final class _MarkMetrics {
  static const Size single = Size.square(26);
  static const Size pair = Size(44, 26);
  static const double radius = 10;
  static const Offset first = Offset(11, 13);
  static const Offset second = Offset(33, 13);

  /// O encaixe dos lugares do elenco.
  static const double cluster = 25;
}

class _SeatsPainter extends CustomPainter {
  const _SeatsPainter({required this.size, required this.color});

  final int size;
  final Color color;

  @override
  void paint(Canvas canvas, Size area) {
    final paint = Paint()..color = color;
    if (size == 1) {
      canvas.drawCircle(area.center(Offset.zero), _MarkMetrics.radius, paint);
      return;
    }
    canvas.drawCircle(_MarkMetrics.first, _MarkMetrics.radius, paint);
    if (size == 2) {
      canvas.drawCircle(_MarkMetrics.second, _MarkMetrics.radius, paint);
      return;
    }
    const cluster = _MarkMetrics.cluster;
    final corner = _MarkMetrics.second - const Offset(cluster / 2, cluster / 2);
    for (final hole in spotHoles(size - 1)) {
      final radius = hole.size * cluster / 2;
      canvas.drawCircle(
        corner +
            Offset(hole.left * cluster + radius, hole.top * cluster + radius),
        radius * 0.86,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_SeatsPainter old) =>
      old.size != size || old.color != color;
}

class _HeldPainter extends CustomPainter {
  const _HeldPainter({required this.seat, required this.held});

  final Color seat;
  final Color held;

  static const double _stroke = 2;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawCircle(
      _MarkMetrics.first,
      _MarkMetrics.radius,
      Paint()..color = seat,
    );
    paintDashedCircle(
      canvas,
      _MarkMetrics.second,
      _MarkMetrics.radius - _stroke / 2,
      Paint()
        ..color = held
        ..style = PaintingStyle.stroke
        ..strokeWidth = _stroke,
      dash: 3.7,
      gap: 2.6,
    );
  }

  @override
  bool shouldRepaint(_HeldPainter old) => old.seat != seat || old.held != held;
}
