import 'package:flutter/widgets.dart';

import 'ranking_body_geometry.dart';

/// Rolagem que não deixa a folha parada no meio do caminho: ao soltar, ela
/// assenta em repouso ou presa. Fora desse trecho, é a rolagem do aparelho.
///
/// Recebe funções, e não valores: o `Scrollable` guarda a primeira física que
/// viu e só a troca quando muda o tipo (girar o aparelho deixaria a medida
/// velha valendo).
class RankingSheetPhysics extends ScrollPhysics {
  const RankingSheetPhysics({
    required this.geometry,
    required this.reduceMotion,
    super.parent,
  });

  /// Tempo em que qualquer rolagem solta já parou.
  static const double _atRest = 60;

  final ValueGetter<RankingBodyGeometry> geometry;
  final ValueGetter<bool> reduceMotion;

  @override
  RankingSheetPhysics applyTo(ScrollPhysics? ancestor) => RankingSheetPhysics(
    geometry: geometry,
    reduceMotion: reduceMotion,
    parent: buildParent(ancestor),
  );

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    final coast = super.createBallisticSimulation(position, velocity);
    final geometry = this.geometry();
    // Vindo da lista, a inércia corre até o fim; quem para a chama de novo.
    final insideRange = position.pixels > 0 && position.pixels < geometry.range;
    if (position.outOfRange || (!insideRange && coast != null)) return coast;

    final target = geometry.settleTarget(coast?.x(_atRest) ?? position.pixels);
    if (target == null) return coast;
    if (reduceMotion()) return _Arrived(target);
    return ScrollSpringSimulation(
      spring,
      position.pixels,
      target,
      velocity,
      tolerance: toleranceFor(position),
    );
  }
}

/// Já chegou: com movimento reduzido a folha não desliza.
class _Arrived extends Simulation {
  _Arrived(this.target);

  final double target;

  @override
  double x(double time) => target;

  @override
  double dx(double time) => 0;

  @override
  bool isDone(double time) => true;
}
