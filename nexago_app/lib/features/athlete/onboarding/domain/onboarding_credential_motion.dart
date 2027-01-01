import 'dart:math' as math;

import '../../../auth/domain/credential_hanging_motion.dart';
import '../../../auth/domain/credential_motion.dart';
import '../../../auth/domain/credential_spring.dart';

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

/// A credencial pendurada do cadastro: a física é a de [CredentialHangingMotion],
/// e aqui entram a subida para os passos, os campos, a foto e a saída.
///
/// Tamanhos em pontos da peça (312 × 376) e ângulos em graus.
class OnboardingCredentialMotion extends CredentialHangingMotion {
  OnboardingCredentialMotion({
    OnboardingOpeningStage stage = OnboardingOpeningStage.welcome,
    super.still,

    /// Espera [drop] para cair: outra credencial ainda está na tela.
    bool held = false,
  })  : _stage = stage,
        // Só as boas-vindas têm a queda: nos passos a peça já subiu.
        super(
          introAt: switch (stage) {
            OnboardingOpeningStage.welcome => held ? null : 0,
            _ => -_introDoneMs,
          },
        ) {
    _travel.value = _travelTarget;
    _reveal.value = _revealTarget;
  }

  /// Quanto puxar para começar, e de um passo quanto puxar para voltar.
  static const double startPull = 84;
  static const double backPull = 44;

  static const double maxPull = CredentialHangingMotion.maxPull;
  static const ({double x, double y, double z}) restTilt =
      CredentialHangingMotion.restTilt;

  double _stageAt = 0;
  OnboardingOpeningStage _stage;
  OnboardingOpeningStage? _previousStage;
  double _tuck = 0;

  final CredentialSpring _travel =
      CredentialSpring(stiffness: 120, damping: 20);
  final CredentialSpring _reveal =
      CredentialSpring(stiffness: 120, damping: 20);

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
      _tuck * (1 - credentialSpring(now, _leaveAt, _unfoldMs, still: still));
  set tuck(double value) => _tuck = credentialUnit(value);

  static const double _unfoldMs = 320;

  /// O puxão em relação ao que falta para começar; 1 é o ponto de soltar.
  double get pullRatio => travelUnit < 0.5
      ? (pull / startPull).clamp(0, maxPull / startPull).toDouble()
      : 0;

  bool get isArmed =>
      isDragging &&
      _stage == OnboardingOpeningStage.welcome &&
      pull > startPull;

  @override
  ({double x, double y, double z}) get tilt {
    final free = 1 - travelUnit;
    // Já como faixa no topo a peça quase não vira.
    final loose = credentialLerp(1, 0.35, travelUnit);
    return (
      x: restTilt.x * free + pitchSpring.value * loose,
      y: restTilt.y * free + yawSpring.value * loose,
      z: restTilt.z * free,
    );
  }

  double get swing => swingSpring.value * (1 - travelUnit);

  /// Queda, textos e a seta da dica, tudo já visto.
  static const double _introDoneMs = 8000;

  /// Entrada de um item da tela atual, [after] ms depois da troca.
  double entered(double after) => entrance(_stageAt, after);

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
        : 1 - credentialRamp(now, _stageAt, _stepOutMs, still: still);
  }

  static const double _stepOutMs = 160;

  /// De 0 a 1: a seta da dica desce e volta, três vezes.
  double get hintNudge {
    final since = sinceIntro;
    if (since == null || still) return 0;
    final x = (since - _nudgeAfterMs) / _nudgeMs;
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

  /// Quanto o furo do campo já foi cortado; `null` com o picote inteiro.
  double? cut(OnboardingCredentialField field) {
    final at = _cutAt[field];
    return at == null
        ? null
        : credentialSpring(now, at, _cutMs, still: still);
  }

  static const double _cutMs = 240;

  /// Quanto do esporte já foi escrito.
  double get written => writtenOf(OnboardingCredentialField.sport);

  /// Quanto do campo já foi escrito.
  double writtenOf(OnboardingCredentialField field) {
    final x = credentialRamp(
      now,
      _writtenAt[field],
      CredentialHangingMotion.entranceMs,
      still: still,
    );
    return x * x * (3 - 2 * x);
  }

  /// Quanto a foto do disco já chegou.
  double get photo => credentialSpring(now, _photoAt, _photoMs, still: still);

  static const double _photoMs = 360;

  /// Quanto a peça completa já subiu para fora da tela.
  double get exit {
    final x = credentialRamp(
      now,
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
    final x = (now - at) / _chadMs;
    return x >= 1 ? null : x;
  }

  static const double _chadMs = 800;

  /// De qual picote é o pedaço.
  OnboardingCredentialField? get chadField => _chadField;

  @override
  Map<CredentialSpring, double> get ownSprings =>
      {_travel: _travelTarget, _reveal: _revealTarget};

  void goTo(OnboardingOpeningStage stage) {
    if (_stage == stage) return;
    final isForward = stage.index > _stage.index;
    _previousStage = _stage;
    _stage = stage;
    _stageAt = now;
    // Quem começa antes de a queda acabar não a vê de novo na volta.
    skipIntro(_introDoneMs);
    letGo();
    if (stage == OnboardingOpeningStage.welcome) {
      swingSpring.velocity += 14;
    } else {
      yawSpring.velocity += isForward ? -70 : 70;
    }
    wake();
  }

  /// O campo já estava preenchido ao abrir a tela.
  void prefill(OnboardingCredentialField field) {
    _cutAt[field] = double.negativeInfinity;
    _writtenAt[field] = double.negativeInfinity;
  }

  void writeSport() => write(OnboardingCredentialField.sport);

  /// Escreve o campo; na primeira vez também fura o picote.
  void write(OnboardingCredentialField field) {
    _writtenAt[field] = now;
    if (!_cutAt.containsKey(field)) {
      _cutAt[field] = now;
      _chadAt = now;
      _chadField = field;
      yawSpring.velocity -= 110;
      pitchSpring.velocity += 60;
      pullSpring.velocity += 90;
    }
    wake();
  }

  void showPhoto() {
    _photoAt = now;
    wake();
  }

  /// Fura o último picote, mostra a peça completa e a leva embora.
  void leave() {
    write(OnboardingCredentialField.profile);
    _leaveAt = now;
  }

  /// [cancelled]: o sistema tomou o gesto, a peça só volta.
  OnboardingCredentialRelease release({bool cancelled = false}) {
    if (!isDragging) return OnboardingCredentialRelease.none;
    final pulled = pull;
    letGo();
    wake();
    if (cancelled) return OnboardingCredentialRelease.none;
    return switch (_stage) {
      OnboardingOpeningStage.welcome when pulled > startPull =>
        OnboardingCredentialRelease.start,
      OnboardingOpeningStage.welcome => OnboardingCredentialRelease.none,
      _ when pulled > backPull => OnboardingCredentialRelease.goBack,
      _ => OnboardingCredentialRelease.none,
    };
  }
}
