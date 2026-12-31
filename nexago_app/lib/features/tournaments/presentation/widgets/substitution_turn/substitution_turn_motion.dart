import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'substitution_turn_look.dart';

enum _Phase { rest, previewing, dragging, turning }

/// O giro da peça: a prévia, o dedo, o aceite e a recusa.
///
/// Nada daqui decide a troca. Quem chama [accept] e [dismiss] é a tela, quando
/// o convite muda.
class SubstitutionTurnMotion extends ChangeNotifier {
  SubstitutionTurnMotion({
    required TickerProvider vsync,
    required bool isDone,
    required bool isEnded,
  }) : _angle = AnimationController.unbounded(
         vsync: vsync,
         value: isDone ? _full : 0,
       ),
       _leave = AnimationController(
         vsync: vsync,
         duration: SubstitutionTurnLook.turn,
         value: isDone ? 1 : 0,
       ),
       _away = AnimationController(
         vsync: vsync,
         duration: SubstitutionTurnLook.away,
         value: isEnded ? 1 : 0,
       );

  final AnimationController _angle;
  final AnimationController _leave;
  final AnimationController _away;
  _Phase _phase = _Phase.rest;
  Timer? _hold;

  /// "Reduzir movimento": tudo troca direto.
  bool isStill = false;

  static const double _full = 180;
  static const double _turned = 120;

  /// Passou do fim: a peça resiste em vez de seguir o dedo.
  static const double _give = 0.25;
  static const double _under = -10;
  static const double _over = 188;

  /// Quem sai só se solta da peça depois que ela começou a girar.
  static const double _loose = 0.35;

  /// Muda a cada quadro do giro.
  late final Listenable frames = Listenable.merge([_angle, _leave, _away]);

  double get angle => _angle.value;

  /// Quanto quem sai já se afastou, no aceite.
  double get leaving => SubstitutionTurnLook.turnCurve.transform(
    ((_leave.value - _loose) / (1 - _loose)).clamp(0.0, 1.0),
  );

  /// Quanto quem não vai entrar já se afastou.
  double get away => SubstitutionTurnLook.turnCurve.transform(_away.value);

  /// O aceite está girando a peça.
  bool get isTurning => _phase == _Phase.turning;
  bool get isPreviewing =>
      _phase == _Phase.previewing || _phase == _Phase.dragging;
  bool get isTurned => angle > _turned;

  void _enter(_Phase phase) {
    _hold?.cancel();
    if (_phase == phase) return;
    _phase = phase;
    notifyListeners();
  }

  Future<void> _go(double to, Duration duration) async {
    if (isStill) {
      _angle.value = to;
      return;
    }
    await _angle.animateTo(
      to,
      duration: duration,
      curve: SubstitutionTurnLook.turnCurve,
    );
  }

  /// O eixo: mostra como fica e volta sozinho; tocar de novo volta antes.
  void togglePreview() {
    if (isTurning) return;
    if (isPreviewing) {
      release();
      return;
    }
    _enter(_Phase.previewing);
    unawaited(_preview());
  }

  Future<void> _preview() async {
    await _go(_full, SubstitutionTurnLook.preview);
    if (_phase != _Phase.previewing) return;
    _hold?.cancel();
    _hold = Timer(SubstitutionTurnLook.hold, release);
  }

  void grab() {
    if (isTurning) return;
    _enter(_Phase.dragging);
    _angle.stop();
    _pull = angle;
  }

  /// Onde o dedo levou a peça, sem a resistência.
  double _pull = 0;

  void drag(double degrees) {
    if (_phase != _Phase.dragging) return;
    _pull += degrees;
    _angle.value = switch (_pull) {
      < 0 => math.max(_under, _pull * _give),
      > _full => math.min(_over, _full + (_pull - _full) * _give),
      _ => _pull,
    };
  }

  /// O arraste foi interrompido, ou nem começou: a prévia do eixo segue.
  void endDrag() {
    if (_phase == _Phase.dragging) release();
  }

  /// Soltar sempre volta: nada foi confirmado.
  void release() {
    if (!isPreviewing) return;
    _enter(_Phase.rest);
    unawaited(_go(0, SubstitutionTurnLook.back));
  }

  /// A tela viu o aceite: a peça segue de onde está até o fim.
  Future<void> accept() async {
    _enter(_Phase.turning);
    if (isStill) {
      settle(isDone: true, isEnded: false);
      return;
    }
    unawaited(_leave.forward(from: 0));
    await _go(_full, SubstitutionTurnLook.turn);
    if (_phase == _Phase.turning) _enter(_Phase.rest);
  }

  /// Acabou sem troca: quem ia entrar se afasta.
  Future<void> dismiss() async {
    _enter(_Phase.rest);
    if (isStill) {
      settle(isDone: false, isEnded: true);
      return;
    }
    if (angle > 0) await _go(0, SubstitutionTurnLook.undo);
    await _away.forward(from: 0);
  }

  /// Direto para o lugar final.
  void settle({required bool isDone, required bool isEnded}) {
    _angle.value = isDone ? _full : 0;
    _leave.value = isDone ? 1 : 0;
    _away.value = isEnded ? 1 : 0;
    _enter(_Phase.rest);
  }

  @override
  void dispose() {
    _hold?.cancel();
    _angle.dispose();
    _leave.dispose();
    _away.dispose();
    super.dispose();
  }
}
