import 'package:flutter/widgets.dart';

/// Rolagem da lista dentro da folha: no topo, puxar para baixo move a folha
/// em vez da lista, até o dedo soltar.
class SeasonRankPullController extends ScrollController {
  SeasonRankPullController({
    required this.onPullStart,
    required this.onPull,
    required this.onPullEnd,
  });

  final VoidCallback onPullStart;

  /// Quanto o dedo andou, em pixels (positivo para baixo). Devolve falso
  /// quando a folha já está toda em cima: daí em diante a lista rola.
  final bool Function(double delta) onPull;

  /// Velocidade do dedo ao soltar, em pixels por segundo (positiva para
  /// baixo).
  final ValueChanged<double> onPullEnd;

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => _PullPosition(
    owner: this,
    physics: physics,
    context: context,
    oldPosition: oldPosition,
  );
}

class _PullPosition extends ScrollPositionWithSingleContext {
  _PullPosition({
    required this.owner,
    required super.physics,
    required super.context,
    super.oldPosition,
  });

  final SeasonRankPullController owner;
  bool _isPulling = false;

  @override
  void applyUserOffset(double delta) {
    if (!_isPulling && delta > 0 && pixels <= minScrollExtent) {
      _isPulling = true;
      owner.onPullStart();
    }
    if (_isPulling) {
      if (owner.onPull(delta)) return;
      _endPull(0);
    }
    super.applyUserOffset(delta);
  }

  @override
  void goBallistic(double velocity) {
    if (!_isPulling) return super.goBallistic(velocity);
    _endPull(-velocity);
    super.goBallistic(0);
  }

  void _endPull(double fingerVelocity) {
    _isPulling = false;
    owner.onPullEnd(fingerVelocity);
  }
}
