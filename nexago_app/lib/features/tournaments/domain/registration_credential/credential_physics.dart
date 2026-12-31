import 'dart:math' as math;

/// A credencial pendurada: o quanto virou e o quanto balança.
///
/// Ângulos em graus. A volta é uma mola com atrito alto, que não passa do
/// ponto; o balanço é um pêndulo que assenta sozinho.
class CredentialPhysics {
  static const double halfTurn = 180;

  static const double _turnSpring = 210;
  static const double _turnDamping = 25;
  static const double _swingSpring = 62;
  static const double _swingDamping = 3.6;

  /// Quanto arrastar para dar meia-volta.
  static const double _dragPerHalfTurn = 260;
  static const double _dragSwing = 0.16;
  static const double _turnSwing = 9;

  /// Impulso do dedo: quanto adianta a volta, e o máximo dela.
  static const double _flingReach = 0.18;
  static const double _maxReach = 110;
  static const double _maxSpin = 900;

  static const double _maxStep = 0.032;
  static const double _substep = 0.008;

  double _angle = 0;
  double _spin = 0;
  double _target = 0;
  double _swing = 0;
  double _swingSpeed = 0;
  bool _isHeld = false;

  double get angle => _angle;
  double get swing => _swing;
  double get swingSpeed => _swingSpeed;

  /// 0 na frente, 1 no verso.
  double get turned => (1 - math.cos(_angle * math.pi / halfTurn)) / 2;

  /// O lado para onde a volta está indo.
  bool get isHeadingBack => (_target / halfTurn).round().isOdd;

  bool get isSettled =>
      !_isHeld &&
      (_target - _angle).abs() < 0.05 &&
      _spin.abs() < 0.5 &&
      _swing.abs() < 0.02 &&
      _swingSpeed.abs() < 0.1;

  void push(double degrees) {
    _swing += degrees;
    _swingSpeed -= degrees * 2;
  }

  /// Vira para o verso ou volta para a frente.
  void turnTo({required bool back}) {
    if (back == isHeadingBack) return;
    final step = back ? halfTurn : -halfTurn;
    _target += step;
    _swingSpeed += step.sign * _turnSwing;
  }

  void hold() {
    _isHeld = true;
    _spin = 0;
  }

  void drag(double dx) {
    _angle += dx / _dragPerHalfTurn * halfTurn;
    _swingSpeed += dx * _dragSwing;
  }

  /// Solta com a velocidade do dedo, em pontos por segundo.
  void release(double velocity) {
    _isHeld = false;
    final spin = velocity / _dragPerHalfTurn * halfTurn;
    final reach = (spin * _flingReach).clamp(-_maxReach, _maxReach);
    _target = ((_angle + reach) / halfTurn).roundToDouble() * halfTurn;
    _spin = spin.clamp(-_maxSpin, _maxSpin);
  }

  void step(double seconds) {
    var left = math.min(seconds, _maxStep);
    // Passos curtos: a mola não desanda quando um quadro demora.
    while (left > 0) {
      final dt = math.min(left, _substep);
      left -= dt;
      if (!_isHeld) {
        _spin += ((_target - _angle) * _turnSpring - _spin * _turnDamping) * dt;
        _angle += _spin * dt;
      }
      _swingSpeed +=
          (-_swing * _swingSpring - _swingSpeed * _swingDamping) * dt;
      _swing += _swingSpeed * dt;
    }
  }

  /// Para no lugar certo, sem movimento.
  void settle() {
    _target = isHeadingBack ? halfTurn : 0;
    _angle = _target;
    _spin = _swing = _swingSpeed = 0;
  }

  /// De volta à frente, parada.
  void reset() {
    _target = 0;
    settle();
  }
}
