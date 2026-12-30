import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../../../domain/registration_credential/credential_physics.dart';

/// Move a credencial quadro a quadro, e para o relógio quando ela assenta.
class CredentialMotion extends ChangeNotifier {
  CredentialMotion(TickerProvider vsync, {required this.onSide}) {
    _ticker = vsync.createTicker(_tick);
  }

  /// Avisa assim que se decide o lado, antes de a volta terminar.
  final ValueChanged<bool> onSide;

  final CredentialPhysics physics = CredentialPhysics();

  /// Onde está o reflexo do plástico.
  final ValueNotifier<double> glare = ValueNotifier(0);

  /// Sem animação: vira na hora e não balança.
  bool isStill = false;

  static const double _arrival = 3.4;
  static const double _glareTurn = 340;
  static const double _glareSwing = 34;

  late final Ticker _ticker;
  Duration _last = Duration.zero;
  bool _isBack = false;

  bool get isBack => _isBack;

  void arrive([double degrees = _arrival]) {
    if (isStill) return;
    physics.push(degrees);
    _wake();
  }

  void turnTo({required bool back}) {
    physics.turnTo(back: back);
    _decide();
  }

  void hold() {
    physics.hold();
    _wake();
  }

  void drag(double dx) => physics.drag(dx);

  void release(double velocity) {
    physics.release(velocity);
    _decide();
  }

  void reset() {
    physics.reset();
    _isBack = false;
    _emit();
  }

  void _decide() {
    final side = physics.isHeadingBack;
    if (side != _isBack) {
      _isBack = side;
      onSide(side);
    }
    if (isStill) {
      physics.settle();
      _emit();
    }
    _wake();
  }

  void _wake() {
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  void _tick(Duration elapsed) {
    final seconds = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    physics.step(seconds);
    if (physics.isSettled) {
      physics.settle();
      _ticker.stop();
    }
    _emit();
  }

  void _emit() {
    final lean = math.sin(physics.angle * math.pi / CredentialPhysics.halfTurn);
    glare.value = lean * _glareTurn + physics.swing * _glareSwing;
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker.dispose();
    glare.dispose();
    super.dispose();
  }
}
