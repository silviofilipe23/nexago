import 'package:flutter/material.dart';

/// A faísca que sai da marca de um aceite e vai encher a doca. Fica por cima
/// da tela, sem receber toque.
class ConsentSpark extends StatefulWidget {
  const ConsentSpark({super.key});

  @override
  State<ConsentSpark> createState() => ConsentSparkState();
}

class ConsentSparkState extends State<ConsentSpark>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flight = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  Offset _from = Offset.zero;
  Offset _to = Offset.zero;

  /// Pontos globais.
  void fly({required Offset from, required Offset to}) {
    final box = context.findRenderObject();
    if (box is! RenderBox) return;
    _from = box.globalToLocal(from);
    _to = box.globalToLocal(to);
    _flight.forward(from: 0);
  }

  @override
  void dispose() {
    _flight.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: CustomPaint(
        size: Size.infinite,
        painter: _SparkPainter(_flight, () => (_from, _to)),
      ),
    ),
  );
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.flight, this.path) : super(repaint: flight);

  final Animation<double> flight;
  final (Offset, Offset) Function() path;

  static const double _radius = 10;
  static const Cubic _ease = Cubic(0.4, 0, 0.5, 1);

  @override
  void paint(Canvas canvas, Size size) {
    if (!flight.isAnimating) return;
    final (from, to) = path();
    // Acende parada, faz a curva e apaga ao encostar na doca.
    final t = _ease.transform(flight.value);
    final (at, scale, alpha) = switch (t) {
      < 0.2 => (from, 0.6 + 3 * t, t / 0.2),
      < 0.6 => (
        _between(from, to, (t - 0.2) / 0.4),
        1.2 - 0.75 * (t - 0.2),
        1.0,
      ),
      _ => (
        Offset.lerp(_turn(from, to), to, (t - 0.6) / 0.4)!,
        0.9 - (t - 0.6),
        1 - (t - 0.6) / 0.4,
      ),
    };
    final radius = _radius * scale;
    canvas.drawCircle(
      at,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFF1E6).withValues(alpha: alpha),
            const Color(0xFFFFB48C).withValues(alpha: alpha),
            const Color(0x00FF6A1A),
          ],
          stops: const [0, 0.34, 1],
        ).createShader(Rect.fromCircle(center: at, radius: radius)),
    );
  }

  static Offset _turn(Offset from, Offset to) =>
      Offset((from.dx * 2 + to.dx) / 3, (from.dy + to.dy) / 2);

  static Offset _between(Offset from, Offset to, double t) =>
      Offset.lerp(from, _turn(from, to), t)!;

  @override
  bool shouldRepaint(_SparkPainter old) => old.flight != flight;
}
