import 'dart:math' as math;

import 'credential_hanging_motion.dart';
import 'credential_motion.dart';
import 'credential_spring.dart';

/// O que soltar a credencial do login pede para a tela fazer.
enum LoginCredentialRelease { none, openForm, signUp, submit }

/// A credencial do login: pendurada na capa, de frente com os campos abertos e
/// virada do avesso para quem vai criar conta. A física do cordão é a de
/// [CredentialHangingMotion].
class LoginCredentialMotion extends CredentialHangingMotion {
  LoginCredentialMotion({super.still}) : super(introAt: 0);

  /// Quanto puxar para baixo e quanto virar de lado para soltar valer.
  static const double armPull = 62;
  static const double armTurn = 46;

  /// Daqui em diante quem olha já vê o verso de frente.
  static const double turnedOver = 150;

  /// A senha "enche" o picote com este tanto de letras. É só desenho: a
  /// validação continua sendo a do login.
  static const int _fullPassword = 6;

  static const double _degreesPerPoint = 0.46;

  final CredentialSpring _open = CredentialSpring(stiffness: 150, damping: 19);
  final CredentialSpring _turn =
      CredentialSpring(stiffness: 74, damping: 12.5);
  final CredentialSpring _shake = CredentialSpring(stiffness: 820, damping: 13);
  final CredentialSpring _mail = CredentialSpring(stiffness: 260, damping: 22);
  final CredentialSpring _seal = CredentialSpring(stiffness: 260, damping: 26);

  bool _isOpen = false;
  bool _isTossed = false;
  double? _sendingAt;

  /// Quando cada furo da senha foi feito.
  List<double> _punchedAt = const [];

  @override
  Map<CredentialSpring, double> get ownSprings => {
        _open: _isOpen ? 1 : 0,
        // Na mão, quem vira a peça é o dedo.
        if (!isDragging || _isOpen) _turn: _turn.target,
        _shake: 0,
        _mail: _mail.target,
        _seal: _seal.target,
      };

  @override
  bool get isBusy => isSending;

  /// Os campos estão abertos.
  bool get isOpen => _isOpen;

  /// Da capa (0) aos campos (1). Passa um pouco do alvo.
  double get open => _open.value;
  double get openUnit => credentialUnit(open);

  /// Quanto a peça já virou para o verso, em graus.
  double get turn => _turn.value;
  bool get isTossed => _isTossed;

  /// O balanço de "não" de quando o login é recusado.
  double get shake => _shake.value;

  double get swing => swingSpring.value * (1 - openUnit);

  /// Com os campos abertos a peça fica de frente e parada: ninguém escreve
  /// numa linha que balança.
  @override
  ({double x, double y, double z}) get tilt {
    final free = 1 - openUnit;
    const rest = CredentialHangingMotion.restTilt;
    return (
      x: (rest.x + pitchSpring.value) * free,
      y: (rest.y + yawSpring.value) * free + turn,
      z: rest.z * free,
    );
  }

  /// O que soltar agora pediria, se já tiver passado do ponto.
  LoginCredentialRelease get aim {
    if (_isOpen) return LoginCredentialRelease.submit;
    return turn.abs() / armTurn > pull / armPull
        ? LoginCredentialRelease.signUp
        : LoginCredentialRelease.openForm;
  }

  /// Quanto falta para [aim] valer; 1 é o ponto de soltar.
  double get aimRatio {
    if (!isDragging) return 0;
    final down = math.max(0.0, pull) / armPull;
    return _isOpen ? down : math.max(down, turn.abs() / armTurn);
  }

  bool get isArmed => aimRatio >= 1;

  bool get isMailValid => _mail.target == 1;

  /// O picote do e-mail já cortado (1) ou inteiro (0).
  double get mailCut => credentialUnit(_mail.value);

  /// Quanto o picote da senha já encheu.
  double get seal => credentialUnit(_seal.value);

  int get holes => _punchedAt.length;

  /// Tamanho do furo [index] da senha. A chapa é furada, não escrita.
  double hole(int index) =>
      credentialSpring(now, _punchedAt[index], _holeMs, still: still);

  /// O disquinho que o furo [index] soltou, de 0 a 1; `null` se já caiu.
  double? chad(int index) {
    if (still) return null;
    final x = (now - _punchedAt[index]) / _chadMs;
    return x < 0 || x >= 1 ? null : x;
  }

  static const double _holeMs = 200;
  static const double _chadMs = 560;

  /// Entre um furo e o seguinte quando a senha chega inteira de uma vez.
  static const double _holeGapMs = 24;

  bool get isSending => _sendingAt != null;

  /// A luz que passa por trás dos furos enquanto o login não volta, em voltas
  /// de 0 a 1; `null` quando não há nada sendo enviado.
  double? get sweep {
    final at = _sendingAt;
    if (at == null || still) return null;
    return (now - at) / _sweepMs % 1;
  }

  static const double _sweepMs = 1100;

  /// Queda e textos da capa já vistos.
  static const double _introDoneMs = 2000;

  void openForm() {
    if (_isOpen) return;
    _isOpen = true;
    _isTossed = false;
    _turn.target = 0;
    skipIntro(_introDoneMs);
    letGo();
    wake();
  }

  void closeForm() {
    if (!_isOpen) return;
    _isOpen = false;
    letGo();
    swingSpring.velocity += 14;
    wake();
  }

  /// Vira a peça do avesso: quem vai criar conta ainda não tem a dela.
  void toss() {
    _isTossed = true;
    _turn.target = turn < 0 ? -180 : 180;
    letGo();
    wake();
  }

  void setMail({required bool isValid}) {
    _mail.target = isValid ? 1 : 0;
    wake();
  }

  /// A senha tem [length] letras: fura as novas e fecha as apagadas.
  void punch(int length) {
    if (length == holes) return;
    final gap = still ? 0 : _holeGapMs;
    _punchedAt = [
      ..._punchedAt.take(length),
      for (var i = holes; i < length; i++) now + (i - holes) * gap,
    ];
    _seal.target = math.min(1, length / _fullPassword);
    wake();
  }

  void startSending() {
    _sendingAt = now;
    wake();
  }

  void stopSending() {
    _sendingAt = null;
    wake();
  }

  /// A credencial balança que não.
  void refuse() {
    if (!still) _shake.velocity = 430;
    wake();
  }

  @override
  void drag(double dx, double dy, {double lightX = 0, double lightY = 0}) {
    if (!isDragging) return;
    super.drag(
      _isOpen ? 0 : dx,
      dy,
      lightX: lightX,
      lightY: lightY,
    );
    if (_isOpen) return;
    // De lado é o giro inteiro, não o balanço do cordão.
    yawSpring.target = 0;
    _turn.value = (dx * _degreesPerPoint).clamp(-170, 170).toDouble();
    // Quem joga de lado também desce um pouco a mão: não é um puxão.
    if (dx.abs() > dy.abs()) pullSpring.value *= dy.abs() / dx.abs();
  }

  /// [cancelled]: o sistema tomou o gesto, a peça só volta.
  LoginCredentialRelease release({bool cancelled = false}) {
    if (!isDragging) return LoginCredentialRelease.none;
    final asked =
        isArmed && !cancelled ? aim : LoginCredentialRelease.none;
    letGo();
    wake();
    return asked;
  }

  @override
  void advance(double ms) {
    super.advance(ms);
    // No lugar é no lugar exato: um resto de mola borraria a letra dos campos.
    if (_open.isResting) _open.jumpTo(_isOpen ? 1 : 0);
  }
}
