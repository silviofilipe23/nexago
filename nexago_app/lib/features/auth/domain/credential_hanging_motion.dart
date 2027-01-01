import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'credential_motion.dart';
import 'credential_spring.dart';

/// A física de uma credencial pendurada no cordão: a queda, o balanço, o puxão
/// e a volta. Só contas, em função do tempo passado em [advance].
///
/// O cadastro e o login penduram a mesma peça; cada um acrescenta o que é dele.
/// Tamanhos em pontos da peça e ângulos em graus.
abstract class CredentialHangingMotion {
  CredentialHangingMotion({this.still = false, double? introAt})
      : _introAt = introAt;

  /// Por mais que o dedo desça, a peça não passa daqui.
  static const double maxPull = 150;

  /// Inclinação em repouso: de lado, como o crachá pende.
  static const ({double x, double y, double z}) restTilt =
      (x: 5, y: -17, z: -1.4);

  /// "Reduzir movimento": tudo vai direto ao lugar, sem mola nem balanço.
  bool still;

  double _now = 0;
  double? _introAt;
  double _wakeAt = 0;
  double _busyUntil = _busyMs;
  bool _hooked = false;
  bool _active = true;
  double? _dragFrom;

  @protected
  final CredentialSpring pullSpring =
      CredentialSpring(stiffness: 190, damping: 16);
  @protected
  final CredentialSpring pitchSpring =
      CredentialSpring(stiffness: 130, damping: 12);
  @protected
  final CredentialSpring yawSpring =
      CredentialSpring(stiffness: 130, damping: 11);
  @protected
  final CredentialSpring swingSpring =
      CredentialSpring(stiffness: 26, damping: 2.4);
  double _lightX = 0;
  double _lightY = 0;
  double _lightTargetX = 0;
  double _lightTargetY = 0;

  /// O relógio, em ms.
  @protected
  double get now => _now;

  /// As molas a mais de quem herda, e para onde vai cada uma.
  @protected
  Map<CredentialSpring, double> get ownSprings;

  /// Ainda há trabalho à vista: o relógio não para.
  @protected
  bool get isBusy => false;

  /// Inclinação na tela, em graus.
  ({double x, double y, double z}) get tilt;

  /// Quanto a peça desceu na mão da pessoa.
  double get pull => pullSpring.value;

  bool get isDragging => _dragFrom != null;

  /// Para onde o dedo puxou a luz.
  ({double x, double y}) get light => (x: _lightX, y: _lightY);

  /// Quanto o cordão ainda falta descer (1 fora da tela, 0 preso na peça).
  double get lanyardAway => 1 - _introSpring(0, _lanyardMs);

  /// Quanto a peça ainda espera embaixo, antes de o cordão a levantar.
  double get waiting => 1 - _introSpring(_liftAfterMs, _liftMs);

  static const double _lanyardMs = 420;
  static const double _liftAfterMs = 260;
  static const double _liftMs = 640;
  static const double _hookAfterMs = 300;

  double _introSpring(double after, double duration) {
    final from = _introAt;
    if (from == null) return 0;
    return still ? 1 : credentialSpring(_now, from + after, duration);
  }

  /// Há quanto tempo (ms) a peça começou a cair; `null` se ainda espera.
  @protected
  double? get sinceIntro {
    final from = _introAt;
    return from == null ? null : _now - from;
  }

  /// Entrada de um texto da primeira tela, [after] ms depois de a peça cair.
  double introduced(double after) => entrance(_introAt, after);

  static const double entranceMs = 420;

  @protected
  double entrance(double? from, double after) {
    if (from == null) return 0;
    if (still) return 1;
    final x = credentialRamp(_now, from + after, entranceMs);
    return 1 - math.pow(1 - x, 3).toDouble();
  }

  /// A respiração do picote aceso. Assenta cheia junto com o balanço.
  double get breath {
    final wave = 0.5 - 0.5 * math.cos((_now - _wakeAt) / 1600 * 2 * math.pi);
    return 1 - 0.65 * _wind * wave;
  }

  /// O balanço de quem está parado: dura um pouco e morre, para o relógio
  /// poder parar.
  double get _wind {
    if (still) return 0;
    return 1 - credentialRamp(_now - _wakeAt, _windMs, _windFadeMs);
  }

  static const double _windMs = 5000;
  static const double _windFadeMs = 2500;

  /// Nada mais se move: o relógio pode parar.
  bool get isResting =>
      !_active &&
      !isDragging &&
      _introAt != null &&
      [pullSpring, pitchSpring, yawSpring, swingSpring, ...ownSprings.keys]
          .every((spring) => spring.isResting);

  /// Solta a queda que esperava outra credencial sair da frente.
  void drop() {
    if (_introAt != null) return;
    _introAt = _now;
    wake();
  }

  /// Quem sai antes de a queda acabar não a vê de novo na volta: conta como se
  /// ela tivesse começado há pelo menos [ms].
  @protected
  void skipIntro(double ms) {
    _introAt = math.min(_introAt ?? _now, _now - ms);
    _hooked = true;
  }

  void grab() {
    final pull = pullSpring.value;
    _dragFrom = pull <= 0
        ? 0
        : -maxPull * math.log(1 - math.min(pull, 148) / maxPull);
    pullSpring
      ..target = 0
      ..velocity = 0;
    wake();
  }

  /// [dx] e [dy] desde que o dedo encostou; [lightX] e [lightY] são o dedo em
  /// relação ao meio da peça.
  void drag(double dx, double dy, {double lightX = 0, double lightY = 0}) {
    final from = _dragFrom;
    if (from == null) return;
    final raw = from + dy;
    pullSpring.value = raw > 0
        ? maxPull * (1 - math.exp(-raw / maxPull))
        : -34 * (1 - math.exp(raw / 90));
    yawSpring.target = (dx * 0.22).clamp(-28, 40).toDouble();
    pitchSpring.target = (-dy * 0.07).clamp(-13, 16).toDouble();
    swingSpring.target = (-dx * 0.022).clamp(-3, 3).toDouble();
    _lightTargetX = (lightX * 0.5).clamp(-90, 90).toDouble();
    _lightTargetY = (lightY * 0.5).clamp(-120, 120).toDouble();
    wake();
  }

  /// Abre a mão: tudo volta ao lugar.
  @protected
  void letGo() {
    _dragFrom = null;
    for (final spring in [pullSpring, pitchSpring, yawSpring, swingSpring]) {
      spring.target = 0;
    }
    _lightTargetX = 0;
    _lightTargetY = 0;
  }

  /// A entrada mais demorada da tela, com folga.
  static const double _busyMs = 1200;

  @protected
  void wake() {
    _busyUntil = _now + _busyMs;
    if (_active) return;
    _active = true;
    _wakeAt = _now;
  }

  /// Avança [ms]. As molas andam em passos curtos: um quadro perdido não as
  /// faz explodir.
  void advance(double ms) {
    if (ms <= 0) return;
    final from = _now;
    _now += ms;
    _hook(from);
    if (still) {
      _settle();
    } else {
      final span = math.min(ms, 1000) / 1000;
      final steps = (span / 0.004).ceil();
      final own = ownSprings;
      for (var i = 0; i < steps; i++) {
        _step(span / steps, own);
      }
    }
    _active = !_isQuiet;
  }

  bool get _isQuiet {
    if (still) return true;
    if (isBusy) return false;
    return _now >= math.max(_busyUntil, _wakeAt + _windMs + _windFadeMs);
  }

  /// O cordão chega e dá um tranco na peça.
  void _hook(double from) {
    final intro = _introAt;
    if (_hooked || still || intro == null || _now <= intro + _hookAfterMs) {
      return;
    }
    _hooked = true;
    swingSpring.velocity = 16;
    yawSpring.velocity = -70;
  }

  void _step(double h, Map<CredentialSpring, double> own) {
    final t = _now - _wakeAt;
    final wind = _wind;
    for (final MapEntry(key: spring, value: goal) in own.entries) {
      spring.step(h, goal);
    }
    if (!isDragging) pullSpring.step(h, pullSpring.target);
    pitchSpring.step(h, pitchSpring.target + wind * 1.1 * math.sin(t / 1700));
    yawSpring.step(h, yawSpring.target + wind * 3.2 * math.sin(t / 2300));
    swingSpring.step(h, swingSpring.target + wind * 0.55 * math.sin(t / 1300));
    _lightX += (_lightTargetX - _lightX) * h * 12;
    _lightY += (_lightTargetY - _lightY) * h * 12;
  }

  void _settle() {
    for (final MapEntry(key: spring, value: goal) in ownSprings.entries) {
      spring.jumpTo(goal);
    }
    if (!isDragging) pullSpring.jumpTo(pullSpring.target);
    pitchSpring.jumpTo(pitchSpring.target);
    yawSpring.jumpTo(yawSpring.target);
    swingSpring.jumpTo(0);
    _lightX = _lightTargetX;
    _lightY = _lightTargetY;
  }
}
