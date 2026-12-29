import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import 'spot_look.dart';

/// Uma peça que se toca. Sem [onTap] ela segue na tela, travada.
class SpotPressable extends StatelessWidget {
  const SpotPressable({
    super.key,
    required this.label,
    required this.onTap,
    required this.child,
    this.radius = 999,
  });

  /// A frase do leitor de tela, no lugar dos textos soltos da peça.
  final String label;
  final VoidCallback? onTap;
  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tap = onTap;
    if (tap == null) {
      return Semantics(
        container: true,
        button: true,
        enabled: false,
        label: label,
        excludeSemantics: true,
        child: child,
      );
    }
    return SumulaPressable(
      label: label,
      radius: radius,
      onTap: tap,
      child: child,
    );
  }
}

/// O arco que gira enquanto a resposta não chega; parado para quem pediu menos
/// movimento.
class SpotSpinner extends StatefulWidget {
  const SpotSpinner({
    super.key,
    required this.size,
    required this.stroke,
    required this.color,
    this.sweep = 0.3,
  });

  final double size;
  final double stroke;
  final Color color;

  /// Parte da volta que o arco cobre.
  final double sweep;

  @override
  State<SpotSpinner> createState() => _SpotSpinnerState();
}

class _SpotSpinnerState extends State<SpotSpinner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _turn = AnimationController(
    vsync: this,
    duration: SpotLook.spin,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _turn.stop();
    } else if (!_turn.isAnimating) {
      _turn.repeat();
    }
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RotationTransition(
    turns: _turn,
    child: CustomPaint(
      size: Size.square(widget.size),
      painter: _ArcPainter(
        color: widget.color,
        stroke: widget.stroke,
        sweep: widget.sweep,
      ),
    ),
  );
}

class _ArcPainter extends CustomPainter {
  const _ArcPainter({
    required this.color,
    required this.stroke,
    required this.sweep,
  });

  final Color color;
  final double stroke;
  final double sweep;

  static const double _start = -math.pi / 5;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawArc(
    (Offset.zero & size).deflate(stroke / 2),
    _start,
    sweep * 2 * math.pi,
    false,
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round,
  );

  @override
  bool shouldRepaint(_ArcPainter old) =>
      old.color != color || old.stroke != stroke || old.sweep != sweep;
}

/// Um círculo tracejado com traços de tamanho igual, sem emenda.
void paintDashedCircle(
  Canvas canvas,
  Offset center,
  double radius,
  Paint paint, {
  required double dash,
  required double gap,
}) {
  final count = (2 * math.pi * radius / (dash + gap)).round();
  final step = 2 * math.pi / count;
  final sweep = step * dash / (dash + gap);
  final rect = Rect.fromCircle(center: center, radius: radius);
  for (var i = 0; i < count; i++) {
    canvas.drawArc(rect, i * step, sweep, false, paint);
  }
}

/// Entrada de uma peça, uma vez só: [builder] recebe de 0 a 1.
class SpotEntrance extends StatelessWidget {
  const SpotEntrance({
    super.key,
    required this.duration,
    required this.builder,
    required this.child,
    this.delay = Duration.zero,
  });

  final Duration duration;
  final Duration delay;
  final ValueWidgetBuilder<double> builder;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final total = duration + delay;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: SpotLook.motion(context, total),
      curve: Interval(
        delay.inMilliseconds / total.inMilliseconds,
        1,
        curve: SpotLook.curve,
      ),
      builder: builder,
      child: child,
    );
  }
}
