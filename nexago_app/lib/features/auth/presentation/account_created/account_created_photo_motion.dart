import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

/// Deslocamento da foto pelo dedo: segue com resistência e volta com mola ao
/// soltar. [x] e [y] vão de -1 a 1.
class AccountCreatedPhotoMotion {
  AccountCreatedPhotoMotion(TickerProvider vsync)
      : _x = AnimationController.unbounded(vsync: vsync),
        _y = AnimationController.unbounded(vsync: vsync);

  /// Quanto o dedo anda até a resistência pesar.
  static const double _reach = 130;

  static const SpringDescription _spring = SpringDescription(
    mass: 1,
    stiffness: 70,
    damping: 10,
  );

  final AnimationController _x;
  final AnimationController _y;

  Offset _from = Offset.zero;
  Offset _finger = Offset.zero;

  late final Listenable changes = Listenable.merge([_x, _y]);

  double get x => _x.value;
  double get y => _y.value;

  void start() {
    _x.stop();
    _y.stop();
    _from = Offset(x, y);
    _finger = Offset.zero;
  }

  void drag(Offset delta) {
    _finger += delta;
    _x.value = _soft(_from.dx, _finger.dx);
    _y.value = _soft(_from.dy, _finger.dy);
  }

  void release() {
    for (final axis in [_x, _y]) {
      axis.animateWith(
        SpringSimulation(_spring, axis.value, 0, 0, snapToEnd: true),
      );
    }
  }

  void rest() {
    _x.value = 0;
    _y.value = 0;
  }

  void dispose() {
    _x.dispose();
    _y.dispose();
  }

  static double _soft(double from, double moved) {
    final pull = math.exp(2 * moved / _reach);
    return (from + (pull - 1) / (pull + 1)).clamp(-1.0, 1.0);
  }
}
