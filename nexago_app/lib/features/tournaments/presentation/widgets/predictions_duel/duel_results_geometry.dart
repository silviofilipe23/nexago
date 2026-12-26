import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Medidas da folha "Resultados" que o texto ampliado faz crescer.
abstract final class DuelResultsMetrics {
  static const double maxTextScale = 1.3;

  static const double titleLine = 26;
  static const double subtitleLine = 18;

  /// Da borda da folha até embaixo da alça.
  static const double handleArea = 14;
  static const double headerBottomGap = 6;
  static const double _minControls = 52;

  static const double peekNameLine = 20;
  static const double peekScoreLine = 28;
  static const double _peekBottomGap = 12;

  /// Cabeçalho preso: alça, título, subtítulo e a pílula do ranking.
  static double headerHeight(BuildContext context) {
    final lines = _scaler(context).scale(titleLine + subtitleLine);
    return handleArea + math.max(_minControls, lines) + headerBottomGap;
  }

  /// O resumo sob o cabeçalho, com a folha fechada.
  static double peekBodyHeight(BuildContext context) =>
      _scaler(context).scale(peekNameLine + peekScoreLine) + _peekBottomGap;

  static TextScaler _scaler(BuildContext context) =>
      MediaQuery.textScalerOf(context).clamp(maxScaleFactor: maxTextScale);
}

/// Contas da folha "Resultados": onde ela está para cada rolagem e para onde
/// assenta. A rolagem de zero a [range] sobe a folha; daí em diante, a lista.
@immutable
class DuelResultsGeometry {
  const DuelResultsGeometry({
    required this.height,
    required this.topInset,
    required this.peek,
  });

  static const double _settledWithin = 2;

  /// Quanto a folha precisa andar para mudar de lado ao ser solta.
  static const double _raiseAfter = 60;
  static const double _lowerAfter = 90;

  final double height;
  final double topInset;

  /// Quanto da folha aparece fechada, já com a folga de baixo.
  final double peek;

  double get restTop => math.max(topInset, height - peek);
  double get range => restTop - topInset;

  double sheetTopAt(double offset) => restTop - offset.clamp(0.0, range);

  /// 0 fechada, 1 aberta.
  double progressAt(double offset) =>
      range <= 0 ? 1 : (offset / range).clamp(0.0, 1.0);

  bool isAtTop(double offset) => offset >= range - _settledWithin;
  bool isAtRest(double offset) => offset <= _settledWithin;

  /// Para onde a folha vai se for solta e a inércia a levar a [landing].
  double settleTarget(double landing, {required bool fromTop}) {
    final raises = fromTop
        ? landing > range - _lowerAfter
        : landing > math.min(_raiseAfter, range / 2);
    return raises ? range : 0;
  }
}

/// Rolagem que assenta a folha aberta ou fechada. A inércia da lista para com
/// a folha aberta: só o dedo a fecha.
///
/// Recebe funções, e não valores: o `Scrollable` guarda a primeira física que
/// viu e só a troca quando muda o tipo.
class DuelResultsPhysics extends ScrollPhysics {
  const DuelResultsPhysics({
    required this.geometry,
    required this.startedAtTop,
    required this.reduceMotion,
    super.parent,
  });

  /// Tempo em que qualquer rolagem solta já parou.
  static const double _atRest = 60;

  final ValueGetter<DuelResultsGeometry> geometry;

  /// De onde a folha saiu da última vez que assentou.
  final ValueGetter<bool> startedAtTop;
  final ValueGetter<bool> reduceMotion;

  @override
  DuelResultsPhysics applyTo(ScrollPhysics? ancestor) => DuelResultsPhysics(
    geometry: geometry,
    startedAtTop: startedAtTop,
    reduceMotion: reduceMotion,
    parent: buildParent(ancestor),
  );

  /// Fechada, a folha não desce mais: abriria uma fresta sob ela.
  @override
  double applyBoundaryConditions(ScrollMetrics position, double value) {
    final min = position.minScrollExtent;
    if (value < min) return value - min;
    return super.applyBoundaryConditions(position, value);
  }

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    final coast = super.createBallisticSimulation(position, velocity);
    final range = geometry().range;
    final pixels = position.pixels;
    if (position.outOfRange) return coast;
    if (pixels >= range) {
      final reachesSheet = coast != null && coast.x(_atRest) < range;
      return reachesSheet ? _StopAt(coast, from: pixels, end: range) : coast;
    }

    final target = geometry().settleTarget(
      coast?.x(_atRest) ?? pixels,
      fromTop: startedAtTop(),
    );
    if (pixels == target) return null;
    return _StopAt(
      reduceMotion()
          ? null
          : ScrollSpringSimulation(
              spring,
              pixels,
              target,
              velocity,
              tolerance: toleranceFor(position),
            ),
      from: pixels,
      end: target,
    );
  }
}

/// Segue [motion] até [end] e para ali, sem passar. Sem [motion], já chegou.
class _StopAt extends Simulation {
  _StopAt(this.motion, {required this.from, required this.end});

  final Simulation? motion;
  final double from;
  final double end;

  bool _arrivedAt(double value) => from > end ? value <= end : value >= end;

  @override
  double x(double time) {
    final value = motion?.x(time) ?? end;
    return isDone(time) || _arrivedAt(value) ? end : value;
  }

  @override
  double dx(double time) => isDone(time) ? 0 : motion?.dx(time) ?? 0;

  @override
  bool isDone(double time) {
    final motion = this.motion;
    return motion == null || motion.isDone(time) || _arrivedAt(motion.x(time));
  }
}
