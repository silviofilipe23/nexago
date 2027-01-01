import 'dart:math' as math;

import '../../../auth/domain/credential_motion.dart';

/// As quatro telas que dividem a mesma credencial, na ordem do cadastro.
enum OnboardingOpeningStage {
  welcome,
  primarySport(OnboardingCredentialField.sport),
  level(OnboardingCredentialField.level),
  profile(OnboardingCredentialField.profile);

  const OnboardingOpeningStage([this.field]);

  /// O campo que a tela preenche na credencial.
  final OnboardingCredentialField? field;
}

/// O que soltar a credencial pede para a tela fazer.
enum OnboardingCredentialRelease { none, start, goBack }

/// O que está escrito na credencial, de cima para baixo.
enum OnboardingCredentialField { account, sport, level, profile }

/// A física da credencial pendurada: queda, balanço, puxão, a subida para os
/// passos e a saída. Só contas, em função do tempo passado em [advance].
///
/// Tamanhos em pontos da peça (312 × 376) e ângulos em graus.
class OnboardingCredentialMotion {
  OnboardingCredentialMotion({
    OnboardingOpeningStage stage = OnboardingOpeningStage.welcome,
    this.still = false,

    /// Espera [drop] para cair: outra credencial ainda está na tela.
    bool held = false,
  }) : _stage = stage {
    _travel.value = _travelTarget;
    _reveal.value = _revealTarget;
    // Só as boas-vindas têm a queda: nos passos a peça já subiu.
    _introAt = switch (stage) {
      OnboardingOpeningStage.welcome => held ? null : 0,
      _ => -_introDoneMs,
    };
  }

  /// Quanto puxar para começar, e de um passo quanto puxar para voltar.
  static const double startPull = 84;
  static const double backPull = 44;

  /// Por mais que o dedo desça, a peça não passa daqui.
  static const double maxPull = 150;

  /// "Reduzir movimento": tudo vai direto ao lugar, sem mola nem balanço.
  bool still;

  double _now = 0;
  double? _introAt;
  double _stageAt = 0;
  double _wakeAt = 0;
  double _busyUntil = _busyMs;
  bool _hooked = false;
  bool _active = true;
  OnboardingOpeningStage _stage;
  OnboardingOpeningStage? _previousStage;
  double? _dragFrom;
  double _tuck = 0;

  final _Spring _travel = _Spring(stiffness: 120, damping: 20);
  final _Spring _reveal = _Spring(stiffness: 120, damping: 20);
  final _Spring _pull = _Spring(stiffness: 190, damping: 16);
  final _Spring _pitch = _Spring(stiffness: 130, damping: 12);
  final _Spring _yaw = _Spring(stiffness: 130, damping: 11);
  final _Spring _swing = _Spring(stiffness: 26, damping: 2.4);
  double _lightX = 0;
  double _lightY = 0;
  double _lightTargetX = 0;
  double _lightTargetY = 0;

  final Map<OnboardingCredentialField, double> _cutAt = {};
  final Map<OnboardingCredentialField, double> _writtenAt = {};
  double? _chadAt;
  OnboardingCredentialField? _chadField;
  double _photoAt = double.negativeInfinity;
  double? _leaveAt;

  OnboardingOpeningStage get stage => _stage;
  double get _travelTarget =>
      _stage == OnboardingOpeningStage.welcome ? 0 : 1;
  double get _revealTarget => _stage == OnboardingOpeningStage.profile ? 1 : 0;

  /// Das boas-vindas (0) aos passos (1). Passa um pouco do alvo.
  double get travel => _travel.value;
  double get travelUnit => credentialUnit(travel);

  /// Da faixa dos passos (0) à credencial de foto e nome do passo 3 (1).
  double get reveal => _reveal.value;
  double get revealUnit => credentialUnit(reveal);

  /// Quanto a credencial do passo 3 já encolheu para dar lugar aos campos.
  /// Ao sair ela abre de novo, para se despedir inteira.
  double get tuck =>
      _tuck * (1 - credentialSpring(_now, _leaveAt, _unfoldMs, still: still));
  set tuck(double value) => _tuck = credentialUnit(value);

  static const double _unfoldMs = 320;

  /// Quanto a peça desceu na mão da pessoa.
  double get pull => _pull.value;

  /// O puxão em relação ao que falta para começar; 1 é o ponto de soltar.
  double get pullRatio => travelUnit < 0.5
      ? (pull / startPull).clamp(0, maxPull / startPull).toDouble()
      : 0;

  bool get isDragging => _dragFrom != null;
  bool get isArmed =>
      isDragging &&
      _stage == OnboardingOpeningStage.welcome &&
      pull > startPull;

  /// Inclinação em repouso: de lado, como o crachá pende.
  static const ({double x, double y, double z}) restTilt =
      (x: 5, y: -17, z: -1.4);

  ({double x, double y, double z}) get tilt {
    final free = 1 - travelUnit;
    // Já como faixa no topo a peça quase não vira.
    final loose = credentialLerp(1, 0.35, travelUnit);
    return (
      x: restTilt.x * free + _pitch.value * loose,
      y: restTilt.y * free + _yaw.value * loose,
      z: restTilt.z * free,
    );
  }

  double get swing => _swing.value * (1 - travelUnit);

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

  /// Queda, textos e a seta da dica, tudo já visto.
  static const double _introDoneMs = 8000;

  double _introSpring(double after, double duration) {
    final from = _introAt;
    if (from == null) return 0;
    return still ? 1 : credentialSpring(_now, from + after, duration);
  }

  /// Entrada de um texto das boas-vindas, [after] ms depois de a peça cair.
  double introduced(double after) => _entrance(_introAt, after);

  /// Entrada de um item da tela atual, [after] ms depois da troca.
  double entered(double after) => _entrance(_stageAt, after);

  /// Entrada de um item de [stage]. De quem sai, tudo fica no lugar.
  double enteredOn(OnboardingOpeningStage stage, double after) =>
      stage == _stage ? entered(after) : 1;

  /// Quanto de um passo está à vista. Entre dois passos o que sai se apaga
  /// antes de o outro chegar; para as boas-vindas, sai com a peça.
  double shown(OnboardingOpeningStage stage) {
    if (stage == _stage) return 1;
    if (stage != _previousStage) return 0;
    return _stage == OnboardingOpeningStage.welcome
        ? credentialUnit(travelUnit * 3 - 2)
        : 1 - credentialRamp(_now, _stageAt, _stepOutMs, still: still);
  }

  static const double _stepOutMs = 160;

  static const double _entranceMs = 420;

  double _entrance(double? from, double after) {
    if (from == null) return 0;
    if (still) return 1;
    final x = credentialRamp(_now, from + after, _entranceMs);
    return 1 - math.pow(1 - x, 3).toDouble();
  }

  /// De 0 a 1: a seta da dica desce e volta, três vezes.
  double get hintNudge {
    final from = _introAt;
    if (from == null || still) return 0;
    final x = (_now - from - _nudgeAfterMs) / _nudgeMs;
    if (x < 0 || x >= _nudges) return 0;
    final cycle = x % 1;
    if (cycle < 0.4) return math.sin(cycle / 0.4 * math.pi / 2);
    if (cycle < 0.8) return math.cos((cycle - 0.4) / 0.4 * math.pi / 2);
    return 0;
  }

  static const double _nudgeAfterMs = 1600;
  static const double _nudgeMs = 1800;
  static const int _nudges = 3;

  /// Quanto o picote da vez está aceso, de 0 a 1.
  double get lit =>
      math.max(credentialUnit((pullRatio - 0.15) * 1.2), travelUnit);

  /// Quanto o picote de [field] está aceso. Cada passo acende só o dele; nas
  /// boas-vindas, o do esporte ou o de [next], o primeiro por preencher.
  double litOf(
    OnboardingCredentialField field, {
    required OnboardingCredentialField? next,
  }) {
    final own = _stage.field;
    if (field == own) {
      return own == OnboardingCredentialField.sport
          ? lit
          : math.min(lit, entered(0));
    }
    if (own == null && field == OnboardingCredentialField.sport) return lit;
    return field == next ? math.max(0, lit - travelUnit) : 0;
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

  /// Quanto o furo do campo já foi cortado; `null` com o picote inteiro.
  double? cut(OnboardingCredentialField field) {
    final at = _cutAt[field];
    return at == null
        ? null
        : credentialSpring(_now, at, _cutMs, still: still);
  }

  static const double _cutMs = 240;

  /// Quanto do esporte já foi escrito.
  double get written => writtenOf(OnboardingCredentialField.sport);

  /// Quanto do campo já foi escrito.
  double writtenOf(OnboardingCredentialField field) {
    final x =
        credentialRamp(_now, _writtenAt[field], _entranceMs, still: still);
    return x * x * (3 - 2 * x);
  }

  /// Quanto a foto do disco já chegou.
  double get photo => credentialSpring(_now, _photoAt, _photoMs, still: still);

  static const double _photoMs = 360;

  /// Quanto a peça completa já subiu para fora da tela.
  double get exit {
    final x = credentialRamp(
      _now,
      _leaveAt == null ? null : _leaveAt! + _farewellMs,
      _exitMs,
      still: still,
    );
    return x * x * x;
  }

  /// O tempo de ver a peça completa, contando o último picote.
  static const double _farewellMs = 640;
  static const double _exitMs = 300;

  /// O pedaço que o picote soltou, de 0 a 1; `null` quando não há nenhum.
  double? get chad {
    final at = _chadAt;
    if (at == null || still) return null;
    final x = (_now - at) / _chadMs;
    return x >= 1 ? null : x;
  }

  static const double _chadMs = 800;

  /// De qual picote é o pedaço.
  OnboardingCredentialField? get chadField => _chadField;

  /// Nada mais se move: o relógio pode parar.
  bool get isResting =>
      !_active &&
      !isDragging &&
      _introAt != null &&
      [_travel, _reveal, _pull, _pitch, _yaw, _swing].every((s) => s.isResting);

  /// Solta a queda que esperava a credencial da abertura sair da frente.
  void drop() {
    if (_introAt != null) return;
    _introAt = _now;
    _wake();
  }

  void goTo(OnboardingOpeningStage stage) {
    if (_stage == stage) return;
    final isForward = stage.index > _stage.index;
    _previousStage = _stage;
    _stage = stage;
    _stageAt = _now;
    // Quem começa antes de a queda acabar não a vê de novo na volta.
    _introAt = math.min(_introAt ?? _now, _now - _introDoneMs);
    _hooked = true;
    _dragFrom = null;
    _release();
    if (stage == OnboardingOpeningStage.welcome) {
      _swing.velocity += 14;
    } else {
      _yaw.velocity += isForward ? -70 : 70;
    }
    _wake();
  }

  /// O campo já estava preenchido ao abrir a tela.
  void prefill(OnboardingCredentialField field) {
    _cutAt[field] = double.negativeInfinity;
    _writtenAt[field] = double.negativeInfinity;
  }

  void writeSport() => write(OnboardingCredentialField.sport);

  /// Escreve o campo; na primeira vez também fura o picote.
  void write(OnboardingCredentialField field) {
    _writtenAt[field] = _now;
    if (!_cutAt.containsKey(field)) {
      _cutAt[field] = _now;
      _chadAt = _now;
      _chadField = field;
      _yaw.velocity -= 110;
      _pitch.velocity += 60;
      _pull.velocity += 90;
    }
    _wake();
  }

  void showPhoto() {
    _photoAt = _now;
    _wake();
  }

  /// Fura o último picote, mostra a peça completa e a leva embora.
  void leave() {
    write(OnboardingCredentialField.profile);
    _leaveAt = _now;
  }

  void grab() {
    _dragFrom = _pull.value <= 0
        ? 0
        : -maxPull * math.log(1 - math.min(_pull.value, 148) / maxPull);
    _pull
      ..target = 0
      ..velocity = 0;
    _wake();
  }

  /// [dx] e [dy] desde que o dedo encostou; [lightX] e [lightY] são o dedo em
  /// relação ao meio da peça.
  void drag(double dx, double dy, {double lightX = 0, double lightY = 0}) {
    final from = _dragFrom;
    if (from == null) return;
    final raw = from + dy;
    _pull.value = raw > 0
        ? maxPull * (1 - math.exp(-raw / maxPull))
        : -34 * (1 - math.exp(raw / 90));
    _yaw.target = (dx * 0.22).clamp(-28, 40).toDouble();
    _pitch.target = (-dy * 0.07).clamp(-13, 16).toDouble();
    _swing.target = (-dx * 0.022).clamp(-3, 3).toDouble();
    _lightTargetX = (lightX * 0.5).clamp(-90, 90).toDouble();
    _lightTargetY = (lightY * 0.5).clamp(-120, 120).toDouble();
    _wake();
  }

  /// [cancelled]: o sistema tomou o gesto, a peça só volta.
  OnboardingCredentialRelease release({bool cancelled = false}) {
    if (!isDragging) return OnboardingCredentialRelease.none;
    final pulled = pull;
    _dragFrom = null;
    _release();
    _wake();
    if (cancelled) return OnboardingCredentialRelease.none;
    return switch (_stage) {
      OnboardingOpeningStage.welcome when pulled > startPull =>
        OnboardingCredentialRelease.start,
      OnboardingOpeningStage.welcome => OnboardingCredentialRelease.none,
      _ when pulled > backPull => OnboardingCredentialRelease.goBack,
      _ => OnboardingCredentialRelease.none,
    };
  }

  void _release() {
    for (final spring in [_pull, _pitch, _yaw, _swing]) {
      spring.target = 0;
    }
    _lightTargetX = 0;
    _lightTargetY = 0;
  }

  /// A entrada mais demorada da tela, com folga.
  static const double _busyMs = 1200;

  void _wake() {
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
      for (var i = 0; i < steps; i++) {
        _step(span / steps);
      }
    }
    _active = !_isQuiet;
  }

  bool get _isQuiet {
    if (still) return true;
    return _now >= math.max(_busyUntil, _wakeAt + _windMs + _windFadeMs);
  }

  /// O cordão chega e dá um tranco na peça.
  void _hook(double from) {
    final intro = _introAt;
    if (_hooked || still || intro == null || _now <= intro + _hookAfterMs) {
      return;
    }
    _hooked = true;
    _swing.velocity = 16;
    _yaw.velocity = -70;
  }

  void _step(double h) {
    final t = _now - _wakeAt;
    final wind = _wind;
    _travel.step(h, _travelTarget);
    _reveal.step(h, _revealTarget);
    if (!isDragging) _pull.step(h, _pull.target);
    _pitch.step(h, _pitch.target + wind * 1.1 * math.sin(t / 1700));
    _yaw.step(h, _yaw.target + wind * 3.2 * math.sin(t / 2300));
    _swing.step(h, _swing.target + wind * 0.55 * math.sin(t / 1300));
    _lightX += (_lightTargetX - _lightX) * h * 12;
    _lightY += (_lightTargetY - _lightY) * h * 12;
  }

  void _settle() {
    _travel.jumpTo(_travelTarget);
    _reveal.jumpTo(_revealTarget);
    if (!isDragging) _pull.jumpTo(_pull.target);
    _pitch.jumpTo(_pitch.target);
    _yaw.jumpTo(_yaw.target);
    _swing.jumpTo(0);
    _lightX = _lightTargetX;
    _lightY = _lightTargetY;
  }
}

class _Spring {
  _Spring({required this.stiffness, required this.damping});

  final double stiffness;
  final double damping;
  double value = 0;
  double velocity = 0;
  double target = 0;
  double _goal = 0;

  bool get isResting =>
      velocity.abs() < 0.02 && (_goal - value).abs() < 0.005;

  void step(double h, double goal) {
    _goal = goal;
    velocity += ((goal - value) * stiffness - velocity * damping) * h;
    value += velocity * h;
  }

  void jumpTo(double goal) {
    _goal = goal;
    value = goal;
    velocity = 0;
  }
}
