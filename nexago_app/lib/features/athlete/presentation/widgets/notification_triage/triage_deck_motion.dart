import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../domain/notification_triage/notification_triage.dart';
import '../home_pile/home_pile_geometry.dart';
import '../home_pile/home_pile_spring.dart';
import 'triage_deck_geometry.dart';

/// O que um cartão está fazendo além de ocupar o lugar dele no baralho.
enum TriageDeckFlight {
  none,

  /// Saindo para o lado por cima: ao passar da borda vai para trás.
  thrown,

  /// Puxado de baixo para o lado: ao passar da borda volta por cima.
  pulled,

  /// Fora do baralho: desce e apaga.
  leaving,
}

/// Onde desenhar um cartão agora. `blank` é quanto do que está escrito já se
/// apagou na cor do próprio cartão.
typedef TriageDeckPose = ({
  double dx,
  double dy,
  double scale,
  double tilt,
  double veil,
  double blank,
  double opacity,
});

/// O estado físico de um cartão. Continua vivo depois que ele sai do baralho,
/// até terminar de sumir.
class TriageDeckCardMotion {
  TriageDeckCardMotion(this.card, {required this.index})
    : depth = HomePileSpring(index.toDouble());

  TriageCard card;

  /// Lugar no baralho; -1 quando já não está nele.
  int index;

  final HomePileSpring depth;
  final HomePileSpring x = HomePileSpring.pixels(0);
  final HomePileSpring y = HomePileSpring.pixels(0);

  /// De 0 a 1 para quem chega; de volta a 0 para quem sai.
  final HomePileSpring presence = HomePileSpring(
    1,
    stiffness: 500,
    damping: 45,
    tolerance: 0.01,
  );

  TriageDeckFlight flight = TriageDeckFlight.none;
  double _flightLayer = 0;

  String get id => card.id;
  bool get isListed => index >= 0;

  /// Ordem de pintura; maior fica por cima.
  double get layer =>
      flight == TriageDeckFlight.none ? -index.toDouble() : _flightLayer;

  List<HomePileSpring> get springs => [depth, x, y, presence];

  /// O corpo só é montado para quem pode aparecer: o da frente, o próximo e
  /// quem está fora do lugar.
  bool get showsBody =>
      index == 0 ||
      index == 1 ||
      flight != TriageDeckFlight.none ||
      x.value != 0;

  void startFlight(TriageDeckFlight flight, {required double layer}) {
    this.flight = flight;
    _flightLayer = layer;
  }

  void land() => flight = TriageDeckFlight.none;

  TriageDeckPose get pose {
    final level = TriageDeckGeometry.levelAt(depth.value);
    return (
      dx: x.value,
      dy: y.value - level.rise - x.value.abs() * _liftPerPoint,
      scale: level.scale * (0.9 + 0.1 * _unit(presence.value)),
      tilt: TriageDeckGeometry.tiltFor(x.value),
      veil: level.veil.clamp(0.0, 1.0),
      blank: _unit((1 - presence.value) / (1 - _plateFade)),
      opacity: _opacity,
    );
  }

  static const double _liftPerPoint = 0.03;

  double get _opacity {
    final fromDepth = _unit((TriageDeckGeometry.hiddenDepth - depth.value) * 2);
    // Fora do lugar o cartão aparece mesmo que a profundidade dele não apareça.
    final outside = _unit(x.value.abs() / _visibleOffset);
    return math.max(fromDepth, outside) * _unit(presence.value / _plateFade);
  }

  /// Quem sai apaga primeiro o que está escrito (até aqui) e só depois a
  /// chapa: passando por cima do próximo, os dois textos nunca se misturam.
  static const double _plateFade = 0.55;

  static const double _visibleOffset = 160;
}

/// A física do baralho: recebe a lista, o dedo e o tempo, e diz onde cada
/// cartão está. Não conhece widget. É a da Pilha da Início sem o leque.
///
/// Nada aqui recomeça uma animação: mudança na lista ou no gesto só troca o
/// alvo das molas.
class TriageDeckMotion extends ChangeNotifier {
  TriageDeckMotion({required this.onWake});

  /// Há movimento a fazer: quem desenha liga o relógio.
  final VoidCallback onWake;

  /// Reduzir movimento: tudo vai direto ao fim.
  bool still = false;

  /// Largura do cartão.
  double width = 0;

  final Map<String, TriageDeckCardMotion> _motions = {};
  List<String> _order = const [];
  int _flights = 0;

  /// Ao abrir a tela os cartões já nascem no lugar.
  bool _hasDealt = false;

  String? _draggedId;
  bool _canDefer = false;
  double _finger = 0;

  bool get isDragging => _draggedId != null;

  /// Soltar agora já adia.
  bool get isArmed =>
      isDragging &&
      _canDefer &&
      (front?.x.value.abs() ?? 0) > HomePileGeometry.swipeDistance;

  TriageDeckCardMotion? get front =>
      _order.isEmpty ? null : _motions[_order.first];

  /// Do fundo para a frente.
  List<TriageDeckCardMotion> get layers =>
      _motions.values.toList()..sort((a, b) => a.layer.compareTo(b.layer));

  /// "Depois" na etiqueta: 0 parado, 1 quando soltar já vale.
  double tagOf(TriageDeckCardMotion motion) {
    final follows =
        (motion.id == _draggedId && _canDefer) ||
        motion.flight == TriageDeckFlight.thrown;
    if (!follows) return 0;
    const start = HomePileGeometry.flickDistance;
    const reach = HomePileGeometry.swipeDistance - start;
    return _unit((motion.x.value.abs() - start) / reach);
  }

  // ── Lista ───────────────────────────────────────────────────────────────

  /// O baralho mudou. Chamado durante o build: não avisa ouvintes.
  void sync(List<TriageCard> cards) {
    final before = _order;
    final next = [for (final card in cards) card.id];
    for (final id in before) {
      if (!next.contains(id)) _removeFromList(_motions[id]!);
    }
    for (final (index, card) in cards.indexed) {
      _putInList(card, index, arrives: _hasDealt);
    }
    _hasDealt = true;
    _order = next;
    _crossFront(before);
    if (isDragging && _draggedId != next.firstOrNull) _dropDrag();
    _retarget();
    _wake(notify: false);
  }

  void _removeFromList(TriageDeckCardMotion motion) => motion
    ..index = -1
    ..startFlight(TriageDeckFlight.leaving, layer: 0.5)
    ..x.springTo(0)
    ..y.springTo(TriageDeckGeometry.settleDrop)
    ..presence.springTo(0);

  void _putInList(TriageCard card, int index, {required bool arrives}) {
    final motion = _motions[card.id];
    if (motion == null) {
      final created = TriageDeckCardMotion(card, index: index);
      _motions[card.id] = created;
      if (arrives) _arrive(created);
      return;
    }
    motion
      ..card = card
      ..index = index;
    if (motion.flight != TriageDeckFlight.leaving) return;
    // Voltou antes de terminar de sair ("Desfazer").
    motion
      ..land()
      ..y.springTo(0)
      ..presence.springTo(1);
  }

  /// O da frente sobe de onde os resolvidos descem; os outros surgem de trás.
  void _arrive(TriageDeckCardMotion motion) {
    motion.presence
      ..jumpTo(0)
      ..springTo(1);
    if (motion.index == 0) {
      motion.y
        ..jumpTo(TriageDeckGeometry.settleDrop)
        ..springTo(0);
      return;
    }
    motion.depth.jumpTo(TriageDeckGeometry.hiddenDepth);
  }

  /// Trocou quem está na frente e os dois continuam no baralho. Mudar a ordem
  /// de pintura no lugar seria um corte: o que ia por cima sai pelo lado e
  /// volta por trás, ou o de baixo sai pelo lado e volta por cima.
  void _crossFront(List<String> before) {
    if (before.isEmpty || _order.isEmpty || before.first == _order.first) {
      return;
    }
    final newFront = _motions[_order.first]!;
    final oldFront = _motions[before.first];
    final from = before.indexOf(newFront.id);
    if (from < 0 || newFront.flight != TriageDeckFlight.none) return;

    final sentBack =
        from == 1 && oldFront != null && oldFront.index == _order.length - 1;
    if (sentBack) {
      if (oldFront.flight == TriageDeckFlight.none) _throwAside(oldFront, 1);
      return;
    }
    final isCovered = before
        .take(from)
        .map((id) => _motions[id])
        .any((m) => m!.isListed && m.flight == TriageDeckFlight.none);
    if (!isCovered) return;
    newFront
      ..startFlight(TriageDeckFlight.pulled, layer: -from - 0.5)
      ..x.springTo(TriageDeckGeometry.throwDistance(width));
  }

  void _throwAside(
    TriageDeckCardMotion motion,
    double side, {
    double? velocity,
  }) => motion
    // O primeiro a sair passa por cima do seguinte.
    ..startFlight(TriageDeckFlight.thrown, layer: 1 + 1 / ++_flights)
    ..x.springTo(
      side * TriageDeckGeometry.throwDistance(width),
      velocity: velocity,
    );

  // ── Dedo ────────────────────────────────────────────────────────────────

  /// Pega o cartão da frente. [canDefer] falso só cede um pouco.
  void startDrag({required bool canDefer}) {
    final card = front;
    if (card == null || card.flight != TriageDeckFlight.none) return;
    _draggedId = card.id;
    _canDefer = canDefer;
    _finger = card.x.value;
  }

  void dragBy(double dx) {
    final motion = _motions[_draggedId];
    if (motion == null) return;
    _finger += dx;
    motion.x.hold(_canDefer ? _finger : TriageDeckGeometry.resisted(_finger));
    _retarget();
    _wake();
  }

  /// Solta o cartão. `true` quando o gesto valeu: ele sai pelo lado.
  bool endDrag(double velocity) {
    final motion = _motions[_draggedId];
    _draggedId = null;
    if (motion == null) return false;
    final commits = _canDefer && _commits(motion.x.value, velocity);
    final carried = _canDefer
        ? velocity.clamp(-_maxVelocity, _maxVelocity)
        : 0.0;
    if (commits) {
      _throwAside(motion, motion.x.value.sign, velocity: carried);
    } else {
      motion.x.springTo(0, velocity: carried);
    }
    _retarget();
    _wake();
    return commits;
  }

  static const double _maxVelocity = 5000;

  /// Vale por distância ou por peteleco. Peteleco de volta desiste.
  static bool _commits(double x, double velocity) {
    if (velocity.abs() > HomePileGeometry.flickVelocity) {
      return velocity.sign == x.sign &&
          x.abs() > HomePileGeometry.flickDistance;
    }
    return x.abs() > HomePileGeometry.swipeDistance;
  }

  void cancelDrag() {
    if (!isDragging) return;
    _dropDrag();
    _retarget();
    _wake();
  }

  void _dropDrag() {
    final motion = _motions[_draggedId];
    _draggedId = null;
    if (motion?.flight == TriageDeckFlight.none) motion?.x.springTo(0);
  }

  /// A dica de arrasto: o cartão cede para o lado e, com [ends], volta.
  void hint({required bool ends}) {
    final card = front;
    if (card == null || isDragging || card.flight != TriageDeckFlight.none) {
      return;
    }
    card.x.springTo(ends ? 0 : TriageDeckGeometry.hintDistance);
    _wake();
  }

  // ── Tempo ───────────────────────────────────────────────────────────────

  Iterable<HomePileSpring> get _springs => [
    for (final motion in _motions.values) ...motion.springs,
  ];

  /// Avança o relógio. Devolve `false` quando tudo parou.
  bool tick(double seconds) {
    var isMoving = false;
    for (final spring in _springs) {
      isMoving = spring.advance(seconds) || isMoving;
    }
    isMoving = _passMilestones() || isMoving;
    notifyListeners();
    return isMoving;
  }

  void _wake({bool notify = true}) {
    if (still) _settle();
    if (notify) notifyListeners();
    if (!still) onWake();
  }

  /// Cada marco pode dar um alvo novo; no pior caso (sai pelo lado e volta por
  /// trás) são dois.
  void _settle() {
    var isMoving = true;
    while (isMoving) {
      for (final spring in _springs) {
        spring.settle();
      }
      isMoving = _passMilestones();
    }
  }

  /// O cartão que passou da borda troca de lugar no baralho; o que terminou de
  /// sair deixa de existir.
  bool _passMilestones() {
    var hasChanged = false;
    for (final motion in _motions.values.toList()) {
      final isAside =
          motion.x.value.abs() >= TriageDeckGeometry.turnDistance(width);
      switch (motion.flight) {
        case TriageDeckFlight.leaving when motion.presence.value <= 0.01:
          _motions.remove(motion.id);
          hasChanged = true;
        case TriageDeckFlight.thrown || TriageDeckFlight.pulled when isAside:
          _turn(motion);
          hasChanged = true;
        case _:
          break;
      }
    }
    if (hasChanged) _retarget();
    return hasChanged;
  }

  void _turn(TriageDeckCardMotion motion) {
    if (motion.flight == TriageDeckFlight.thrown) {
      motion.depth.jumpTo(
        math.min(motion.index.toDouble(), TriageDeckGeometry.hiddenDepth),
      );
    }
    motion
      ..land()
      ..x.springTo(0, velocity: motion.x.velocity * _turnMomentum);
  }

  static const double _turnMomentum = 0.3;

  /// Cada um para o seu lugar. Enquanto o dedo leva o da frente, os de trás
  /// sobem junto.
  void _retarget() {
    final dragged = _motions[_draggedId];
    final rise = dragged == null || !_canDefer
        ? 0.0
        : _unit(dragged.x.value.abs() / HomePileGeometry.riseDistance);
    var place = 0;
    for (final id in _order) {
      final motion = _motions[id]!;
      if (motion.flight == TriageDeckFlight.thrown) continue;
      motion.depth.springTo(
        place == 0 ? 0 : math.min(place - rise, TriageDeckGeometry.hiddenDepth),
      );
      place++;
    }
  }
}

double _unit(double value) => value.clamp(0.0, 1.0);
