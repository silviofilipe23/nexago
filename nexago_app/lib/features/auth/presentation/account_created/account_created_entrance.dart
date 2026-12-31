import 'dart:math' as math;

import 'package:flutter/animation.dart';

import 'account_created_look.dart';

/// A entrada da tela, 1,6 s, tocada uma vez: o sol acende, a luz voa até o
/// selo, o título sobe e a folha chega com mola. No fim, cada peça está no
/// estado de repouso.
class AccountCreatedEntrance {
  const AccountCreatedEntrance(this.clock);

  static const Duration duration = Duration(milliseconds: 1600);

  static const Curve _inOut = Cubic(0.4, 0, 0.2, 1);
  static const Curve _pop = Cubic(0.2, 1.6, 0.4, 1);

  /// De 0 a 1 em [duration].
  final Animation<double> clock;

  double _phase(int start, int length, [Curve curve = Curves.linear]) {
    final now = clock.value * duration.inMilliseconds;
    return curve.transform(((now - start) / length).clamp(0.0, 1.0));
  }

  double get photo => _phase(0, 1200, AccountCreatedLook.settle);
  double get night => 1 - _phase(0, 800, Curves.easeOut);
  double get glow => _phase(0, 1000, Curves.easeOut);
  double get flight => _phase(200, 460, const Cubic(0.5, 0, 0.3, 1));
  double get sealRing => _phase(620, 420, _inOut);
  double get sealDisc => _phase(600, 480, const Cubic(0.2, 1.7, 0.4, 1));
  double get sealCheck => _phase(880, 280, const Cubic(0.2, 0.8, 0.2, 1));
  double get subtitle => _phase(640, 460, AccountCreatedLook.settle);
  double get sheet => _phase(460, 900, const _SheetSpring());
  double get thread => _phase(1060, 360, Curves.easeOut);
  double get sheen => _phase(1130, 460, Curves.easeOut);

  double titleLine(int index) =>
      _phase(360 + 80 * index, 640, AccountCreatedLook.settle);

  double step(int index) => _phase(900 + 90 * index, 380, _pop);
}

/// Mola que passa cerca de 3% do lugar antes de assentar.
class _SheetSpring extends Curve {
  const _SheetSpring();

  static const double _decay = 7.2;
  static const double _swing = 6.68;

  @override
  double transformInternal(double t) =>
      1 -
      math.exp(-_decay * t) *
          (math.cos(_swing * t) + _decay / _swing * math.sin(_swing * t));
}
