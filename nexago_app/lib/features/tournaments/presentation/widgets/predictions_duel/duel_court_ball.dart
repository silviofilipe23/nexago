import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'duel_ball.dart';

/// A bola em quadra, com o alvo de toque. Quem põe o dedo nela já está
/// puxando: vence o arrasto lateral do palco sem esperar folga de movimento.
class DuelCourtBall extends StatelessWidget {
  const DuelCourtBall({
    super.key,
    required this.sport,
    required this.scale,
    required this.lift,
    required this.liftDuration,
    required this.onStart,
    required this.onMove,
    required this.onRelease,
    required this.onCancel,
  });

  static const double _ball = 54;
  static const double _target = 64;
  static const double _minTarget = 44;

  /// Lado do quadrado que recebe o toque.
  static double targetSize(double scale) =>
      math.max(_minTarget, _target * scale);

  /// Distância do centro à borda da bola.
  static double radius(double scale) => _ball * scale / 2;

  final String sport;
  final double scale;

  /// Quanto a bola cresce na mão de quem puxa.
  final double lift;
  final Duration liftDuration;

  /// Nulo quando a bola não pode ser puxada.
  final VoidCallback? onStart;
  final ValueChanged<Offset> onMove;
  final VoidCallback onRelease;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final target = targetSize(scale);
    final ball = SizedBox.square(
      dimension: target,
      child: Center(
        child: AnimatedScale(
          scale: lift,
          duration: liftDuration,
          child: DuelBall(sport: sport, size: _ball * scale),
        ),
      ),
    );
    final onStart = this.onStart;
    if (onStart == null) return IgnorePointer(child: ball);
    return Listener(
      // O reconhecedor trata o cancelamento do sistema como soltura; aqui ele
      // chega antes e desfaz o arrasto.
      onPointerCancel: (_) => onCancel(),
      child: RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        gestures: {
          _GrabRecognizer:
              GestureRecognizerFactoryWithHandlers<_GrabRecognizer>(
                _GrabRecognizer.new,
                (recognizer) => recognizer
                  ..dragStartBehavior = DragStartBehavior.down
                  ..onStart = ((_) => onStart())
                  ..onUpdate = ((details) => onMove(details.delta))
                  ..onEnd = ((_) => onRelease()),
              ),
        },
        child: ball,
      ),
    );
  }
}

class _GrabRecognizer extends PanGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}
