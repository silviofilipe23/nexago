import 'package:flutter/widgets.dart';

/// Para onde a rolagem vai quando é solta em [pixels], sabendo onde ela
/// pararia sozinha ([projected]). Nulo = segue livre.
typedef ScoreboardReleaseTarget =
    double? Function(double pixels, double projected);

/// Solta entre dois encaixes, a folha segue direto para o encaixe, com a
/// velocidade do dedo: sem parar no caminho para depois assentar.
class ScoreboardSheetPhysics extends ScrollPhysics {
  const ScoreboardSheetPhysics({required this.releaseTarget, super.parent});

  /// Lê o estado de quem a criou: o `Scrollable` guarda a primeira instância
  /// da física, então medidas passadas por valor ficariam velhas.
  final ScoreboardReleaseTarget releaseTarget;

  /// Tempo em que qualquer inércia já parou. Não pode ser infinito: a mola do
  /// iOS devolveria "não é número".
  static const _settledSeconds = 20.0;

  static final _spring = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 260,
  );

  @override
  ScoreboardSheetPhysics applyTo(ScrollPhysics? ancestor) =>
      ScoreboardSheetPhysics(
        releaseTarget: releaseTarget,
        parent: buildParent(ancestor),
      );

  @override
  bool shouldAcceptUserOffset(ScrollMetrics position) => true;

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    final natural = super.createBallisticSimulation(position, velocity);
    final pixels = position.pixels;
    final target = releaseTarget(pixels, natural?.x(_settledSeconds) ?? pixels);
    if (target == null) return natural;
    final tolerance = toleranceFor(position);
    if ((target - pixels).abs() < tolerance.distance) return null;
    return ScrollSpringSimulation(
      _spring,
      pixels,
      target,
      velocity,
      tolerance: tolerance,
    );
  }
}
