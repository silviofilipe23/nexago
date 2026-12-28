import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../domain/home_pile/home_pile_card.dart';
import 'home_pile_card_motion.dart';
import 'home_pile_fan_motion.dart';
import 'home_pile_geometry.dart';
import 'home_pile_spring.dart';
import 'home_pile_swipe.dart';

/// A física da pilha: recebe a lista de cartões, o dedo e o tempo, e diz onde
/// cada cartão está. Não conhece widget.
///
/// Nada aqui recomeça uma animação: mudança na lista ou no gesto só troca o
/// alvo das molas, que seguem de onde estão com a velocidade que tinham.
class HomePileMotion extends ChangeNotifier {
  HomePileMotion({required this.onWake});

  /// Há movimento a fazer: quem desenha liga o relógio.
  final VoidCallback onWake;

  /// Reduzir movimento: tudo vai direto ao fim.
  bool still = false;

  final Map<String, HomePileCardMotion> _motions = {};
  List<String> _order = const [];
  HomePileGeometry? _geometry;
  int _flights = 0;

  final HomePileFanMotion fan = HomePileFanMotion();
  final HomePileSwipe swipe = HomePileSwipe();

  int get count => _order.length;

  /// Nada na tela, nem cartão terminando de sair.
  bool get isEmpty => _motions.isEmpty;

  HomePileCardMotion? get front =>
      _order.isEmpty ? null : _motions[_order.first];

  /// Do fundo para a frente.
  List<HomePileCardMotion> get layers =>
      _motions.values.toList()..sort((a, b) => a.layer.compareTo(b.layer));

  HomePilePose poseOf(HomePileCardMotion motion) =>
      motion.poseIn(_geometry!, fan.pose);

  /// Chamado na montagem, com a área que a pilha recebeu.
  void layout(HomePileGeometry geometry) {
    if (_geometry == geometry) return;
    _geometry = geometry;
    fan.layout(geometry, count);
    _aimFlights(geometry);
  }

  /// A área mudou no meio de um voo (girou a tela): o alvo também muda.
  void _aimFlights(HomePileGeometry geometry) {
    for (final motion in _motions.values) {
      switch (motion.flight) {
        case HomePileFlight.none:
          continue;
        case HomePileFlight.leaving:
          motion.y.springTo(-geometry.leaveTarget);
        case HomePileFlight.thrown || HomePileFlight.pulled:
          motion.x.springTo(motion.x.target.sign * geometry.throwDistance);
      }
      onWake();
    }
  }

  // ── Lista ───────────────────────────────────────────────────────────────

  /// A lista mudou. Quem saiu sobe e some, quem chegou entra, quem ficou anda
  /// até o lugar novo. Chamado durante o build: não avisa ouvintes.
  void sync(List<HomePileCard> cards) {
    final before = _order;
    final next = [for (final card in cards) card.id];
    if (_geometry == null || _motions.isEmpty) return _place(cards);

    for (final id in before) {
      if (!next.contains(id)) _removeFromList(_motions[id]!);
    }
    for (final (index, card) in cards.indexed) {
      _putInList(card, index, count: cards.length);
    }
    _order = next;
    _crossFront(before);
    if (swipe.isDragging && swipe.cardId != next.firstOrNull) _dropDrag();
    fan.countChanged(_geometry!, count);
    _retarget();
    _wake(notify: false);
  }

  /// Sem nada na tela não há de onde animar: cada um já nasce no lugar.
  void _place(List<HomePileCard> cards) {
    _motions.clear();
    for (final (index, card) in cards.indexed) {
      _motions[card.id] = HomePileCardMotion(
        card,
        index: index,
        count: cards.length,
      );
    }
    _order = [for (final card in cards) card.id];
  }

  void _removeFromList(HomePileCardMotion motion) {
    final index = motion.index;
    motion.index = -1;
    // Já está saindo pelo lado: segue por ali.
    if (motion.flight == HomePileFlight.thrown) return;
    motion
      ..startFlight(HomePileFlight.leaving, layer: 0.5 - index)
      ..x.springTo(0)
      ..y.springTo(-(_geometry!.leaveTarget));
  }

  void _putInList(HomePileCard card, int index, {required int count}) {
    final motion = _motions[card.id];
    if (motion == null) {
      _motions[card.id] = _arrival(card, index, count);
      return;
    }
    motion
      ..card = card
      ..index = index
      ..count = count;
    if (motion.flight != HomePileFlight.leaving) return;
    // Voltou antes de terminar de sair ("Desfazer").
    motion
      ..land()
      ..y.springTo(0);
  }

  /// O da frente desce por cima; os outros surgem de trás.
  HomePileCardMotion _arrival(HomePileCard card, int index, int count) {
    final motion = HomePileCardMotion(card, index: index, count: count);
    if (index == 0) {
      motion.y
        ..jumpTo(-(_geometry!.leaveDistance))
        ..springTo(0);
      return motion;
    }
    motion.depth.jumpTo(HomePileGeometry.hiddenDepth.toDouble());
    motion.presence
      ..jumpTo(0)
      ..springTo(1);
    return motion;
  }

  /// Trocou quem está na frente e os dois continuam na pilha. Mudar a ordem de
  /// pintura no lugar seria um corte: o que ia por cima sai pelo lado e volta
  /// por trás, ou o de baixo sai pelo lado e volta por cima.
  void _crossFront(List<String> before) {
    if (before.isEmpty || _order.isEmpty || before.first == _order.first) {
      return;
    }
    final newFront = _motions[_order.first]!;
    final oldFront = _motions[before.first];
    final from = before.indexOf(newFront.id);
    if (from < 0 || newFront.flight != HomePileFlight.none) return;

    final sentBack =
        from == 1 && oldFront != null && oldFront.index == _order.length - 1;
    if (sentBack) {
      if (oldFront.flight == HomePileFlight.none) _throwAside(oldFront, -1);
      return;
    }
    final covered = before
        .take(from)
        .map((id) => _motions[id])
        .any((m) => m!.isListed && m.flight == HomePileFlight.none);
    if (covered) _pullOut(newFront, from);
  }

  void _throwAside(HomePileCardMotion motion, double side, {double? velocity}) {
    motion
      // O primeiro a sair passa por cima do seguinte.
      ..startFlight(HomePileFlight.thrown, layer: 1 + 1 / ++_flights)
      ..x.springTo(side * _geometry!.throwDistance, velocity: velocity)
      ..y.springTo(0);
  }

  void _pullOut(HomePileCardMotion motion, int from) {
    motion
      ..startFlight(HomePileFlight.pulled, layer: -from - 0.5)
      ..x.springTo(_geometry!.throwDistance);
  }

  // ── Dedo ────────────────────────────────────────────────────────────────

  /// Pega o cartão da frente. [canSwipe] falso só cede um pouco.
  bool startDrag({required bool canSwipe, required bool acknowledges}) {
    final card = front;
    if (card == null ||
        fan.isOpen ||
        card.flight != HomePileFlight.none ||
        card.y.value.abs() > _settledLift) {
      return false;
    }
    swipe.start(
      card,
      geometry: _geometry!,
      canSwipe: canSwipe,
      acknowledges: acknowledges,
    );
    return true;
  }

  /// Um cartão ainda chegando de cima não se pega.
  static const _settledLift = 40;

  void dragBy(double dx, double dy) {
    if (!swipe.isDragging) return;
    swipe.moveBy(_motions[swipe.cardId]!, _geometry!, dx, dy);
    _retarget();
    _wake();
  }

  /// Solta o cartão. `true` quando o gesto valeu: ele sai pelo lado.
  bool endDrag(double velocity) {
    if (!swipe.isDragging) return false;
    final motion = _motions[swipe.cardId]!;
    final commits = swipe.commits(motion, velocity);
    final carried = swipe.canSwipe
        ? velocity.clamp(-_maxVelocity, _maxVelocity)
        : 0.0;
    swipe.end();
    motion.y.springTo(0);
    if (commits) {
      _throwAside(motion, motion.x.value.sign, velocity: carried);
    } else {
      motion.x.springTo(0, velocity: carried);
    }
    _retarget();
    _wake();
    return commits;
  }

  static const _maxVelocity = 5000.0;

  /// O mesmo caminho do arrasto, sem dedo (leitor de tela).
  void throwFront() {
    final card = front;
    if (card == null || card.flight != HomePileFlight.none) return;
    _throwAside(card, -1);
    _retarget();
    _wake();
  }

  void cancelDrag() {
    if (!swipe.isDragging) return;
    _dropDrag();
    _retarget();
    _wake();
  }

  void _dropDrag() {
    final motion = _motions[swipe.cardId];
    swipe.end();
    motion?.x.springTo(0);
    if (motion != null && motion.isListed) motion.y.springTo(0);
  }

  // ── Leque ───────────────────────────────────────────────────────────────

  bool openFan() {
    if (count < 2 || fan.isOpen || swipe.isDragging) return false;
    fan.open(_geometry!, count);
    _wake();
    return true;
  }

  bool closeFan() {
    if (!fan.isOpen) return false;
    fan.close();
    _wake();
    return true;
  }

  void scrollFanBy(double dy) {
    fan.scrollBy(_geometry!, count, dy);
    _wake();
  }

  void endFanScroll(double velocity) {
    fan.endScroll(_geometry!, count, velocity);
    _wake();
  }

  // ── Tempo ───────────────────────────────────────────────────────────────

  Iterable<HomePileSpring> get _springs => [
    ...fan.springs,
    swipe.tag,
    for (final motion in _motions.values) ...motion.springs,
  ];

  /// Avança o relógio. Devolve `false` quando tudo parou.
  bool tick(double seconds) {
    var moving = false;
    for (final spring in _springs) {
      moving = spring.advance(seconds) || moving;
    }
    moving = _passMilestones() || moving;
    notifyListeners();
    return moving;
  }

  void _wake({bool notify = true}) {
    if (still) {
      _settle();
      if (notify) notifyListeners();
      return;
    }
    if (notify) notifyListeners();
    onWake();
  }

  /// Cada marco pode dar um alvo novo; no pior caso (sai pelo lado e volta por
  /// trás) são dois.
  void _settle() {
    var moving = true;
    while (moving) {
      for (final spring in _springs) {
        spring.settle();
      }
      moving = _passMilestones();
    }
  }

  /// O que acontece no meio do voo: o cartão que passou da borda troca de
  /// lugar na pilha, o que terminou de sair deixa de existir.
  bool _passMilestones() {
    final geometry = _geometry;
    if (geometry == null) return false;
    var changed = false;
    for (final motion in _motions.values.toList()) {
      final aside = motion.x.value.abs() >= geometry.turnDistance;
      switch (motion.flight) {
        case HomePileFlight.none:
          break;
        case HomePileFlight.leaving:
          if (motion.y.value <= -geometry.leaveDistance) {
            _motions.remove(motion.id);
            changed = true;
          }
        case HomePileFlight.thrown || HomePileFlight.pulled:
          if (!aside) break;
          changed = true;
          _turn(motion);
      }
    }
    if (changed) _retarget();
    return changed;
  }

  void _turn(HomePileCardMotion motion) {
    if (!motion.isListed) {
      _motions.remove(motion.id);
      return;
    }
    if (motion.flight == HomePileFlight.thrown) {
      motion.depth.jumpTo(motion.index.toDouble());
    }
    motion
      ..land()
      ..x.springTo(0, velocity: motion.x.velocity * _turnMomentum);
  }

  static const _turnMomentum = 0.3;

  /// Cada um para o seu lugar. Enquanto o dedo leva o da frente, os de trás
  /// sobem junto.
  void _retarget() {
    final dragged = swipe.isDragging ? _motions[swipe.cardId] : null;
    final rise = dragged == null
        ? 0.0
        : math.min(1.0, dragged.x.value.abs() / HomePileGeometry.riseDistance);
    var place = 0;
    for (final id in _order) {
      final motion = _motions[id]!;
      if (motion.flight == HomePileFlight.thrown) continue;
      motion.depth.springTo(place == 0 ? 0 : place - rise);
      place++;
    }
  }
}
