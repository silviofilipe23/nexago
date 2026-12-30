import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../professor_mode/domain/professor_evaluations.dart';
import '../../../domain/evolution_pile.dart';
import 'evolution_card_edge.dart';
import 'evolution_card_front.dart';
import 'evolution_look.dart';
import 'evolution_metrics.dart';
import 'evolution_place.dart';

/// A pilha de cartas: a da frente inteira, as outras com o pé de fora. Jogar
/// a da frente para cima ou para os lados a manda para o fim; tocar num pé
/// traz a carta; tocar na da frente, ou puxá-la para baixo, abre.
class EvolutionDeck extends StatefulWidget {
  const EvolutionDeck({
    super.key,
    required this.cards,
    required this.order,
    required this.group,
    required this.evaluation,
    required this.metrics,
    required this.isOpen,
    required this.step,
    required this.dealFrom,
    required this.onOrder,
    required this.onToggle,
    required this.onStep,
  });

  final List<EvolutionCard> cards;

  /// Os ids, da carta da frente à do fim.
  final List<String> order;
  final EvolutionGroup group;
  final ProfessorEvaluation evaluation;
  final EvolutionPileMetrics metrics;
  final bool isOpen;
  final int? step;

  /// De que lado chegam as cartas de outro mês: 1 = direita, −1 = esquerda.
  final int dealFrom;
  final ValueChanged<List<String>> onOrder;
  final VoidCallback onToggle;
  final ValueChanged<int> onStep;

  @override
  State<EvolutionDeck> createState() => _EvolutionDeckState();
}

enum _Move { settle, fly, bring, deal }

class _EvolutionDeckState extends State<EvolutionDeck>
    with SingleTickerProviderStateMixin {
  /// Arrastar isto joga a carta; puxar isto para baixo abre, e empurrar isto
  /// para cima recolhe.
  static const double _throwAt = 80;
  static const double _pullAt = 60;
  static const double _pushAt = 50;

  /// Soltar nesta velocidade também joga.
  static const double _flingAt = 900;

  /// O arrasto que mostra por inteiro a carta de baixo.
  static const double _reveal = 190;

  static final Duration _flight = EvolutionLook.fly + EvolutionLook.land;

  late final AnimationController _turn = AnimationController(
    vsync: this,
    value: 1,
  );
  _Move _move = _Move.settle;

  /// De onde cada carta saiu, por id.
  Map<String, EvolutionPlace> _from = const {};
  String? _flying;
  Offset? _drag;

  @override
  void didUpdateWidget(EvolutionDeck old) {
    super.didUpdateWidget(old);
    final order = widget.order;
    if (old.evaluation.id != widget.evaluation.id) {
      _start(_Move.deal, {
        for (final (i, id) in order.indexed) id: _offTable(i),
      });
    } else if (old.order.firstOrNull != order.firstOrNull) {
      _reorder(old);
    } else if (old.isOpen != widget.isOpen) {
      _start(_Move.settle, _places(old));
    }
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  void _reorder(EvolutionDeck old) {
    final from = _places(old);
    final gone = old.order.first;
    if (widget.order.last == gone) {
      _start(_Move.fly, from, flying: gone);
      return;
    }
    final front = widget.order.first;
    final m = widget.metrics;
    _start(_Move.bring, {
      ...from,
      // Só o pé aparecia: a carta cresce a partir dele.
      if (from[front] case final place?)
        front: place.copyWith(veil: math.max(0, place.height - m.edge)),
    });
  }

  void _start(_Move move, Map<String, EvolutionPlace> from, {String? flying}) {
    _move = move;
    _from = from;
    _flying = flying;
    _drag = null;
    if (MediaQuery.disableAnimationsOf(context)) {
      _turn.value = 1;
      return;
    }
    _turn.duration = switch (move) {
      _Move.settle => EvolutionLook.settle,
      _Move.fly => _flight,
      _Move.bring => EvolutionLook.bring,
      _Move.deal =>
        EvolutionLook.deal + EvolutionLook.dealStep * widget.order.length,
    };
    unawaited(_turn.forward(from: 0));
  }

  // ── onde está cada carta ──

  EvolutionPlace _rest(EvolutionDeck w, int depth) {
    final m = w.metrics;
    return EvolutionPlace(
      y: depth * (w.isOpen ? EvolutionPileMetrics.openEdge : m.edge),
      inset: math.min(24, depth * (w.isOpen ? 2 : 2.5)),
      height: w.isOpen ? m.openCard : m.card,
      face: depth == 0 ? 1 : 0,
      openness: depth == 0 && w.isOpen ? 1 : 0,
    );
  }

  /// Fora da mesa, de onde as cartas são dadas.
  EvolutionPlace _offTable(int depth) => _rest(widget, depth).copyWith(
    x: widget.dealFrom * (widget.metrics.width + 62),
    y: depth * widget.metrics.edge - 30,
    turn: widget.dealFrom * 0.157,
  );

  /// Para onde a carta jogada sai, seguindo o dedo.
  EvolutionPlace _offScreen(EvolutionPlace place) {
    final isSideways = place.x.abs() >= place.y.abs();
    final way = place.x < 0 ? -1 : 1;
    return isSideways
        ? place.copyWith(
            x: way * (widget.metrics.width + 82),
            turn: way * 0.244,
          )
        : place.copyWith(y: -640);
  }

  EvolutionPlace _place(EvolutionDeck w, int depth) {
    final id = w.order[depth];
    final rest = _rest(w, depth);
    if (_drag != null) return _dragged(rest, depth);
    final t = _turn.value;
    final from = _from[id];
    if (t >= 1 || from == null) return rest;
    if (_move == _Move.fly && id == _flying) return _flown(from, rest, t);
    final share = _move == _Move.deal ? _dealt(t, depth) : t;
    final curve = _move == _Move.bring
        ? EvolutionLook.spring
        : EvolutionLook.curve;
    return EvolutionPlace.lerp(from, rest, curve.transform(share));
  }

  double _dealt(double t, int depth) {
    final now = t * (_turn.duration ?? EvolutionLook.deal).inMilliseconds;
    final since = now - depth * EvolutionLook.dealStep.inMilliseconds;
    return (since / EvolutionLook.deal.inMilliseconds).clamp(0.0, 1.0);
  }

  static final double _split =
      EvolutionLook.fly.inMilliseconds / _flight.inMilliseconds;

  /// Sai da tela e volta por baixo da pilha.
  EvolutionPlace _flown(EvolutionPlace from, EvolutionPlace rest, double t) =>
      t < _split
      ? EvolutionPlace.lerp(
          from,
          _offScreen(from),
          Curves.easeIn.transform(t / _split),
        )
      : EvolutionPlace.lerp(
          rest.copyWith(y: rest.y - widget.metrics.edge),
          rest,
          EvolutionLook.curve.transform((t - _split) / (1 - _split)),
        );

  EvolutionPlace _dragged(EvolutionPlace rest, int depth) {
    final drag = _drag ?? Offset.zero;
    if (depth == 0) {
      return rest.copyWith(
        x: drag.dx,
        y: drag.dy,
        turn: (drag.dx * 0.05).clamp(-12, 12) * math.pi / 180,
      );
    }
    if (widget.isOpen) return rest;
    final share = math.min(1.0, drag.distance / _reveal);
    return rest.copyWith(
      y: rest.y - share * widget.metrics.edge * 0.4,
      face: depth == 1 ? math.min(1, share * 1.4) : 0,
    );
  }

  Map<String, EvolutionPlace> _places(EvolutionDeck w) => {
    for (final (i, id) in w.order.indexed) id: _place(w, i),
  };

  // ── gestos ──

  Offset _raw = Offset.zero;

  void _dragStart(DragStartDetails _) {
    _raw = Offset.zero;
    // Pegar a carta no meio do caminho a põe no lugar.
    _turn.value = 1;
  }

  void _dragUpdate(DragUpdateDetails details) {
    _raw += details.delta;
    final (x, y) = (_raw.dx, _raw.dy);
    setState(
      () => _drag = widget.isOpen
          // Aberta, só cede um pouco: o gesto é recolher.
          ? Offset(x * 0.15, math.min(0, y) * 0.3)
          : Offset(x, y > 0 ? y * 0.4 : y),
    );
  }

  void _dragEnd(DragEndDetails details) {
    final (x, y) = (_raw.dx, _raw.dy);
    if (widget.isOpen) {
      y < -_pushAt ? widget.onToggle() : _letGo();
      return;
    }
    final isFling = details.velocity.pixelsPerSecond.distance > _flingAt;
    if (y > 0 && y > x.abs()) {
      // Para baixo nunca joga: abre ou volta para o lugar.
      _letGo();
      if (isFling || y > _pullAt) widget.onToggle();
      return;
    }
    final isFar = _raw.distance > (isFling ? _throwAt / 3 : _throwAt);
    isFar && y < _pullAt && widget.order.length > 1 ? _next() : _letGo();
  }

  void _letGo() {
    if (_drag == null) return;
    final from = _places(widget);
    setState(() => _start(_Move.settle, from));
  }

  void _next() {
    unawaited(HapticFeedback.selectionClick());
    widget.onOrder([...widget.order.skip(1), widget.order.first]);
  }

  void _bring(String id) {
    unawaited(HapticFeedback.selectionClick());
    widget.onOrder([
      id,
      for (final other in widget.order)
        if (other != id) other,
    ]);
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: widget.metrics.height,
    child: AnimatedBuilder(
      animation: _turn,
      builder: (context, _) {
        final onTop = _move == _Move.fly && _turn.value < _split
            ? _flying
            : null;
        final depths = [
          for (var i = widget.order.length - 1; i >= 0; i--)
            if (widget.order[i] != onTop) i,
          if (onTop != null) widget.order.indexOf(onTop),
        ];
        return Stack(
          clipBehavior: Clip.none,
          children: [for (final i in depths) _card(i)],
        );
      },
    ),
  );

  Widget _card(int depth) {
    final id = widget.order[depth];
    final card = widget.cards.firstWhere((c) => c.id == id);
    final place = _place(widget, depth);
    final isFront = depth == 0;
    return Positioned(
      key: ValueKey(id),
      left: place.inset,
      right: place.inset,
      top: 0,
      height: place.height,
      child: Transform(
        transform: Matrix4.translationValues(place.x, place.y, 0)
          ..rotateZ(place.turn),
        alignment: Alignment.center,
        child: EvolutionCardGround(
          material: EvolutionMaterial.of(card.tone),
          veil: place.veil,
          child: Stack(
            children: [
              if (depth <= 1 || place.face > 0) _front(card, place, isFront),
              if (place.face < 1)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: widget.metrics.edge + EvolutionCardEdge.tuck,
                  child: IgnorePointer(
                    ignoring: isFront,
                    child: Opacity(
                      opacity: (1 - place.face).clamp(0, 1),
                      child: EvolutionCardEdge(
                        card: card,
                        height: widget.metrics.edge,
                        onTap: isFront || widget.isOpen
                            ? null
                            : () => _bring(id),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _front(EvolutionCard card, EvolutionPlace place, bool isFront) {
    final m = widget.metrics;
    final front = Positioned(
      left: -place.inset,
      top: 0,
      bottom: 0,
      width: m.width,
      child: EvolutionCardFront(
        card: card,
        group: widget.group,
        evaluation: widget.evaluation,
        metrics: m,
        isFront: isFront,
        openness: place.openness.clamp(0, 1),
        isOpen: isFront && widget.isOpen,
        step: isFront ? widget.step : null,
        onToggle: widget.onToggle,
        onStep: widget.onStep,
        onNext: widget.order.length > 1 ? _next : null,
      ),
    );
    if (!isFront) {
      return Positioned.fill(
        child: ExcludeSemantics(
          child: IgnorePointer(child: Stack(children: [front])),
        ),
      );
    }
    final sideways = m.scrolls;
    return Positioned.fill(
      child: GestureDetector(
        key: const Key('evolution-front'),
        behavior: HitTestBehavior.opaque,
        // O leitor de tela tem os botões da carta.
        excludeFromSemantics: true,
        onTap: widget.onToggle,
        // Quando a tela rola, o dedo na vertical é dela.
        onPanStart: sideways ? null : _dragStart,
        onPanUpdate: sideways ? null : _dragUpdate,
        onPanEnd: sideways ? null : _dragEnd,
        onPanCancel: sideways ? null : _letGo,
        onHorizontalDragStart: sideways ? _dragStart : null,
        onHorizontalDragUpdate: sideways ? _dragUpdate : null,
        onHorizontalDragEnd: sideways ? _dragEnd : null,
        onHorizontalDragCancel: sideways ? _letGo : null,
        child: Stack(children: [front]),
      ),
    );
  }
}
