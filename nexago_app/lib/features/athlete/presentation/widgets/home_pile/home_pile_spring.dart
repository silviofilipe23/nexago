import 'package:flutter/physics.dart';

/// Um número preso a uma mola. Guarda posição e velocidade, então trocar o
/// alvo no meio do caminho (ou soltar o dedo) continua o movimento em vez de
/// recomeçar.
///
/// O passo usa a solução exata do [SpringSimulation]: quadro lento não muda a
/// trajetória.
class HomePileSpring {
  HomePileSpring(
    double value, {
    double stiffness = 260,
    double damping = 26,
    this.tolerance = 0.001,
  }) : _value = value,
       _target = value,
       _description = SpringDescription(
         mass: 1,
         stiffness: stiffness,
         damping: damping,
       );

  /// Para valores em pontos na tela.
  HomePileSpring.pixels(double value) : this(value, tolerance: 0.1);

  final SpringDescription _description;

  /// Distância do alvo em que a mola para, na unidade do valor.
  final double tolerance;

  double _value;
  double _target;
  double _velocity = 0;
  bool _held = false;

  double get value => _value;
  double get target => _target;
  double get velocity => _velocity;

  /// Preso no dedo: a mola não puxa.
  bool get isHeld => _held;
  bool get isAtRest => _held || (_value == _target && _velocity == 0);

  /// Segue o dedo.
  void hold(double value) {
    _held = true;
    _value = value;
    _target = value;
    _velocity = 0;
  }

  /// Vai até [target] a partir de onde está. Sem [velocity], leva a que tinha.
  void springTo(double target, {double? velocity}) {
    _held = false;
    _target = target;
    if (velocity != null) _velocity = velocity;
  }

  /// Muda de lugar sem animar.
  void jumpTo(double value) {
    _held = false;
    _value = value;
    _target = value;
    _velocity = 0;
  }

  /// Direto ao fim (reduzir movimento).
  void settle() {
    if (!_held) jumpTo(_target);
  }

  /// Avança [seconds]. Devolve `true` enquanto ainda há movimento.
  bool advance(double seconds) {
    if (isAtRest) return false;
    final simulation = SpringSimulation(
      _description,
      _value,
      _target,
      _velocity,
    );
    _value = simulation.x(seconds);
    _velocity = simulation.dx(seconds);
    final still =
        (_value - _target).abs() < tolerance &&
        _velocity.abs() < tolerance * _restVelocityFactor;
    if (still) jumpTo(_target);
    return !still;
  }

  static const _restVelocityFactor = 20;
}
