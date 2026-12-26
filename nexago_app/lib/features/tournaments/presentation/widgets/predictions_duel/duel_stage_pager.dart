import 'dart:async';

import 'package:flutter/material.dart';

import '../../../domain/predictions/duel/prediction_duel_view.dart';
import 'duel_metrics.dart';
import 'duel_stage_rise.dart';
import 'duel_stage_page.dart';

/// As quadras lado a lado. Quem manda no jogo em cena é `view.currentIndex`:
/// o arrasto só pede ([onGoTo]) e a posição anima até o que a seção decidir.
class DuelStagePager extends StatefulWidget {
  const DuelStagePager({
    super.key,
    required this.view,
    required this.sport,
    required this.metrics,
    required this.onPick,
    required this.onGoTo,
    required this.onLockedTap,
  });

  final PredictionDuelView view;
  final String sport;
  final DuelStageMetrics metrics;
  final void Function(String matchId, PredictionDuelSide side) onPick;
  final ValueChanged<String> onGoTo;
  final VoidCallback onLockedTap;

  @override
  State<DuelStagePager> createState() => _DuelStagePagerState();
}

class _DuelStagePagerState extends State<DuelStagePager>
    with SingleTickerProviderStateMixin {
  static const Duration _travel = Duration(milliseconds: 320);
  static const Curve _curve = Cubic(0.2, 0.8, 0.2, 1);

  /// Quanto o dedo anda para virar o jogo, ou a velocidade que basta.
  static const double _turnDistance = 56;
  static const double _turnVelocity = 300;
  static const double _edgeResistance = 0.3;

  /// Posição em páginas: 1,5 é o meio do caminho entre o 2º e o 3º jogo.
  late final AnimationController _position;

  /// O jogo para onde a posição está indo.
  late int _target;
  late String _targetId;

  /// Num salto de mais de um jogo a página vizinha do destino mostra o jogo de
  /// onde se saiu: uma virada só, sem desfilar a fila.
  (int slot, PredictionDuelGame game)? _departure;

  bool _dragging = false;
  double _dragBase = 0;
  double _dragDistance = 0;

  /// Conta as filas inteiramente novas: cada uma entra com animação própria.
  int _arrivals = 0;

  List<PredictionDuelGame> get _games => widget.view.games;
  int get _current => widget.view.currentIndex.clamp(0, _games.length - 1);

  @override
  void initState() {
    super.initState();
    _target = _current;
    _targetId = _games[_target].matchId;
    _position = AnimationController.unbounded(
      vsync: this,
      value: _target.toDouble(),
    );
  }

  @override
  void didUpdateWidget(DuelStagePager oldWidget) {
    super.didUpdateWidget(oldWidget);
    final departing = _nearestGame(oldWidget.view.games);
    final moved = _games.indexWhere((game) => game.matchId == _targetId);
    if (moved < 0) {
      _jumpTo(_current);
      _arrivals++;
      return;
    }
    final shifted = moved != _target;
    if (shifted) _shiftBy(moved - _target);
    if (moved == _current) {
      if (shifted && !_dragging) _travelTo(_current, from: departing);
      return;
    }
    _dragging = false;
    _travelTo(_current, from: departing);
  }

  @override
  void dispose() {
    _position.dispose();
    super.dispose();
  }

  PredictionDuelGame _nearestGame(List<PredictionDuelGame> games) =>
      _departure?.$2 ??
      games[_position.value.round().clamp(0, games.length - 1)];

  /// A fila mudou antes do jogo em cena: a mesma quadra, em outro índice.
  void _shiftBy(int delta) {
    _departure = null;
    _target += delta;
    _dragBase += delta;
    _position.value += delta;
  }

  void _jumpTo(int index) {
    _dragging = false;
    _departure = null;
    _target = index;
    _targetId = _games[index].matchId;
    _position.value = index.toDouble();
  }

  void _travelTo(int index, {required PredictionDuelGame from}) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _jumpTo(index);
      WidgetsBinding.instance.addPostFrameCallback((_) => _obeyView());
      return;
    }
    _departure = null;
    _target = index;
    _targetId = _games[index].matchId;
    final distance = index - _position.value;
    if (distance.abs() > 1) {
      final slot = index - distance.sign.toInt();
      _departure = (slot, from);
      _position.value = slot.toDouble();
    }
    unawaited(_settle(index));
  }

  Future<void> _settle(int index) async {
    try {
      await _position
          .animateTo(index.toDouble(), duration: _travel, curve: _curve)
          .orCancel;
    } on TickerCanceled {
      return;
    }
    if (!mounted) return;
    _departure = null;
    _obeyView();
  }

  /// Quem pediu a troca pode não ter sido atendido: volta ao jogo em cena.
  void _obeyView() {
    if (!mounted || _dragging || _games.isEmpty || _target == _current) return;
    setState(() => _travelTo(_current, from: _games[_target]));
  }

  void _onDragStart(DragStartDetails _) {
    // No meio de um salto a página ao lado não é a vizinha de verdade.
    if (_departure != null) _jumpTo(_target);
    _position.stop();
    _dragging = true;
    _dragBase = _position.value;
    _dragDistance = 0;
  }

  void _onDragUpdate(DragUpdateDetails details, double width) {
    if (!_dragging) return;
    _dragDistance += details.primaryDelta ?? 0;
    final wanted = _dragBase - _dragDistance / width;
    final within = wanted.clamp(0.0, (_games.length - 1).toDouble());
    _position.value = within + (wanted - within) * _edgeResistance;
  }

  void _onDragEnd(double velocity) {
    if (!_dragging) return;
    _dragging = false;
    final origin = _target;
    final index = (origin + _stepFor(velocity)).clamp(0, _games.length - 1);
    setState(() => _travelTo(index, from: _games[origin]));
    if (index != origin) widget.onGoTo(_games[index].matchId);
  }

  int _stepFor(double velocity) {
    // Um gesto rápido no sentido contrário desiste da virada.
    if (velocity.abs() > _turnVelocity) {
      return velocity.sign == _dragDistance.sign ? -velocity.sign.toInt() : 0;
    }
    if (_dragDistance.abs() < _turnDistance) return 0;
    return -_dragDistance.sign.toInt();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      return GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragStart: _onDragStart,
        onHorizontalDragUpdate: (details) => _onDragUpdate(details, width),
        onHorizontalDragEnd: (details) =>
            _onDragEnd(details.primaryVelocity ?? 0),
        onHorizontalDragCancel: () => _onDragEnd(0),
        child: DuelRise(
          key: ValueKey(_arrivals),
          enabled: _arrivals > 0,
          child: _strip(width),
        ),
      );
    },
  );

  Widget _strip(double width) {
    // As páginas são as mesmas durante a virada: só a posição delas anda.
    final pages = <String, Widget>{};
    return AnimatedBuilder(
      animation: _position,
      builder: (context, _) => Stack(
        clipBehavior: Clip.none,
        children: [for (final slot in _slots()) _slotAt(slot, width, pages)],
      ),
    );
  }

  /// As páginas à vista e as vizinhas do destino, já montadas para a foto dos
  /// atletas não chegar depois da virada.
  Iterable<int> _slots() {
    final value = _position.value;
    return {
      value.floor(),
      value.ceil(),
      _target - 1,
      _target,
      _target + 1,
    }.where((slot) => slot >= 0 && slot < _games.length);
  }

  Widget _slotAt(int slot, double width, Map<String, Widget> pages) {
    final departure = _departure;
    final game = departure != null && departure.$1 == slot
        ? departure.$2
        : _games[slot];
    final offset = slot - _position.value;
    final isVisible = offset.abs() < 1;
    final isCurrent = game.matchId == _targetId;
    return Positioned(
      key: ValueKey(game.matchId),
      left: offset * width,
      width: width,
      top: 0,
      bottom: 0,
      child: Offstage(
        offstage: !isVisible,
        child: TickerMode(
          enabled: isVisible,
          child: ExcludeSemantics(
            excluding: !isCurrent,
            // Parado é que se palpita: o segundo toque de um toque duplo não
            // pode cair no jogo que está entrando.
            child: IgnorePointer(
              ignoring: !isCurrent || offset != 0,
              child: pages.putIfAbsent(
                game.matchId,
                () => _page(game, isCurrent: isCurrent),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _page(PredictionDuelGame game, {required bool isCurrent}) =>
      DuelStagePage(
        game: game,
        sport: widget.sport,
        metrics: widget.metrics,
        showHint: widget.view.showHint && isCurrent,
        onPick: (side) => widget.onPick(game.matchId, side),
        onLockedTap: widget.onLockedTap,
      );
}
