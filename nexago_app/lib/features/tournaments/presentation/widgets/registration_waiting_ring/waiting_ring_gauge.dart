import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../domain/registration_waiting_ring/waiting_ring_time.dart';
import '../registration_spot/spot_look.dart';
import 'waiting_ring_look.dart';

/// O anel do convite: um gomo por hora, aberto embaixo para a plaquinha.
///
/// Ele escorre de cheio até [lit] ao aparecer, uma vez só.
class WaitingRingGauge extends StatelessWidget {
  const WaitingRingGauge({
    super.key,
    required this.lit,
    required this.opening,
    this.isLow = false,
    this.isDim = false,
    this.track = WaitingRingTrack.waiting,
  });

  /// Gomos acesos.
  final int lit;

  /// Meio ângulo da abertura.
  final double opening;
  final bool isLow;

  /// Apagado enquanto o disco está fora do lugar.
  final bool isDim;

  /// Por onde os gomos correm.
  final WaitingRingTrack track;

  @override
  Widget build(BuildContext context) {
    final palette = SpotPalette.of(context);
    final color = WaitingRingLook.lit(palette, isDim: isDim);
    if (lit == 0) return _segments(palette, color, 0);
    return TweenAnimationBuilder<double>(
      tween: Tween(
        begin: WaitingRingTime.segments.toDouble(),
        end: lit.toDouble(),
      ),
      duration: SpotLook.motion(context, WaitingRingLook.drain),
      curve: Curves.easeOutCubic,
      builder: (_, value, _) => Stack(
        fit: StackFit.expand,
        children: [
          _Breath(
            duration: isLow
                ? WaitingRingLook.shortBreath
                : WaitingRingLook.breath,
            child: CustomPaint(
              painter: _GlowPainter(
                lit: value,
                segments: _Segments(opening, track),
                color: color,
              ),
            ),
          ),
          _segments(palette, color, value),
        ],
      ),
    );
  }

  Widget _segments(SpotPalette palette, Color color, double value) =>
      CustomPaint(
        painter: _SegmentsPainter(
          lit: value,
          segments: _Segments(opening, track),
          color: color,
          spent: WaitingRingLook.spent(palette),
        ),
      );
}

/// Onde o anel fica e a grossura dele.
@immutable
class WaitingRingTrack {
  const WaitingRingTrack({
    required this.center,
    required this.radius,
    this.isOpenOnTop = false,
    this.litWidth = 10,
    this.spentWidth = 9,
  });

  /// O da espera, com a plaquinha embaixo.
  static const WaitingRingTrack waiting = WaitingRingTrack(
    center: WaitingRingPlan.seat,
    radius: WaitingRingPlan.radius,
  );

  final Offset center;
  final double radius;

  /// A abertura da plaquinha fica em cima, e não embaixo.
  final bool isOpenOnTop;
  final double litWidth;
  final double spentWidth;

  Rect get _rect => Rect.fromCircle(center: center, radius: radius);
}

/// A conta dos gomos, do pé da abertura no sentido do relógio.
@immutable
class _Segments {
  const _Segments(this.opening, [this.track = WaitingRingTrack.waiting]);

  final double opening;
  final WaitingRingTrack track;

  static const double _gap = 1.7 * math.pi / 180;

  /// Onde o anel começa, contado das 3 horas como o [Canvas.drawArc].
  double get start =>
      (track.isOpenOnTop ? -math.pi / 2 : math.pi / 2) + opening;
  double get _step => (2 * math.pi - opening * 2) / WaitingRingTime.segments;
  double get _full => _step - _gap;

  void draw(
    Canvas canvas,
    Paint paint, {
    required double from,
    required double to,
  }) {
    for (var i = 0; i < WaitingRingTime.segments; i++) {
      final begin = (from - i).clamp(0.0, 1.0);
      final end = (to - i).clamp(0.0, 1.0);
      if (end - begin < _speck) continue;
      canvas.drawArc(
        track._rect,
        start + _step * i + _gap / 2 + _full * begin,
        _full * (end - begin),
        false,
        paint,
      );
    }
  }

  static const double _speck = 0.04;

  @override
  bool operator ==(Object other) =>
      other is _Segments && other.opening == opening && other.track == track;

  @override
  int get hashCode => Object.hash(opening, track);
}

class _SegmentsPainter extends CustomPainter {
  const _SegmentsPainter({
    required this.lit,
    required this.segments,
    required this.color,
    required this.spent,
  });

  final double lit;
  final _Segments segments;
  final Color color;
  final Color spent;

  @override
  void paint(Canvas canvas, Size size) {
    Paint stroke(Color color, double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    segments
      ..draw(
        canvas,
        stroke(spent, segments.track.spentWidth),
        from: lit,
        to: WaitingRingTime.segments.toDouble(),
      )
      ..draw(canvas, stroke(color, segments.track.litWidth), from: 0, to: lit);
  }

  @override
  bool shouldRepaint(_SegmentsPainter old) =>
      old.lit != lit ||
      old.segments != segments ||
      old.color != color ||
      old.spent != spent;
}

/// O brilho em volta dos gomos acesos.
class _GlowPainter extends CustomPainter {
  const _GlowPainter({
    required this.lit,
    required this.segments,
    required this.color,
  });

  final double lit;
  final _Segments segments;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => segments.draw(
    canvas,
    Paint()
      ..color = color.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 16
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    from: 0,
    to: lit,
  );

  @override
  bool shouldRepaint(_GlowPainter old) =>
      old.lit != lit || old.segments != segments || old.color != color;
}

/// O brilho que respira devagar; parado para quem pediu menos movimento.
class _Breath extends StatefulWidget {
  const _Breath({required this.duration, required this.child});

  /// A ida e a volta.
  final Duration duration;
  final Widget child;

  @override
  State<_Breath> createState() => _BreathState();
}

class _BreathState extends State<_Breath> with SingleTickerProviderStateMixin {
  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: widget.duration ~/ 2,
  );
  late final Animation<double> _strength = _breath.drive(
    Tween<double>(
      begin: 1,
      end: _rest,
    ).chain(CurveTween(curve: Curves.easeInOut)),
  );

  static const double _rest = 0.45;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_Breath old) {
    super.didUpdateWidget(old);
    if (old.duration == widget.duration) return;
    _breath
      ..duration = widget.duration ~/ 2
      ..stop();
    _sync();
  }

  void _sync() {
    if (MediaQuery.disableAnimationsOf(context)) {
      _breath
        ..stop()
        ..value = 0;
    } else if (!_breath.isAnimating) {
      _breath.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _strength,
    // O brilho é desenhado uma vez: respirar só muda a opacidade da camada.
    child: RepaintBoundary(child: widget.child),
  );
}

/// O aceite: o que restava do anel fecha a volta inteira em verde.
class WaitingRingClosing extends StatelessWidget {
  const WaitingRingClosing({
    super.key,
    required this.lit,
    required this.opening,
  });

  final int lit;
  final double opening;

  @override
  Widget build(BuildContext context) {
    final ring = 1 - opening / math.pi;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: ring * lit / WaitingRingTime.segments, end: 1),
      duration: SpotLook.motion(context, WaitingRingLook.close),
      curve: Curves.easeInOut,
      builder: (_, turn, _) => CustomPaint(
        painter: _ClosingPainter(
          start: _Segments(opening).start,
          sweep: 2 * math.pi * turn,
        ),
      ),
    );
  }
}

class _ClosingPainter extends CustomPainter {
  const _ClosingPainter({required this.start, required this.sweep});

  final double start;
  final double sweep;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawArc(
    Rect.fromCircle(
      center: WaitingRingPlan.seat,
      radius: WaitingRingPlan.radius,
    ),
    start,
    sweep,
    false,
    Paint()
      ..color = WaitingRingLook.green
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round,
  );

  @override
  bool shouldRepaint(_ClosingPainter old) =>
      old.start != start || old.sweep != sweep;
}
