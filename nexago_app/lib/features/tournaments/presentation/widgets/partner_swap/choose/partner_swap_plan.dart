import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// O momento do palco antes do convite.
enum PartnerSwapMoment {
  /// A equipe inteira, para apontar quem sai.
  point,

  /// O lugar aceso, esperando alguém.
  open,

  /// Alguém no lugar.
  chosen,

  /// Recolhido em cima da busca.
  search,
}

typedef PartnerSwapSpot = ({Offset center, double size, double turn});

/// Onde cada peça fica, no desenho de 390 de largura. A origem é logo abaixo
/// do cabeçalho.
abstract final class PartnerSwapPlan {
  PartnerSwapPlan._();

  static const double _tilt = 8 / 360;

  static const PartnerSwapSpot staying = (
    center: Offset(98, 186),
    size: 148,
    turn: 0,
  );
  static const PartnerSwapSpot seat = (
    center: Offset(248, 186),
    size: 148,
    turn: 0,
  );
  static const PartnerSwapSpot _raised = (
    center: Offset(320, 88),
    size: 104,
    turn: _tilt,
  );
  static const PartnerSwapSpot _bench = (
    center: Offset(336, 68),
    size: 68,
    turn: 0,
  );

  static const PartnerSwapSpot _smallStaying = (
    center: Offset(60, 72),
    size: 84,
    turn: 0,
  );
  static const PartnerSwapSpot _smallSeat = (
    center: Offset(148, 72),
    size: 84,
    turn: 0,
  );
  static const PartnerSwapSpot _smallRaised = (
    center: Offset(202, 28),
    size: 52,
    turn: _tilt,
  );
  static const PartnerSwapSpot _smallBench = (
    center: Offset(202, 28),
    size: 44,
    turn: 0,
  );

  static bool _isSmall(PartnerSwapMoment moment) =>
      moment == PartnerSwapMoment.search;

  static PartnerSwapSpot stayingAt(PartnerSwapMoment moment) =>
      _isSmall(moment) ? _smallStaying : staying;

  static PartnerSwapSpot seatAt(PartnerSwapMoment moment) =>
      _isSmall(moment) ? _smallSeat : seat;

  /// Quem sai: encostado no lugar que ainda é dele, ou já no banco.
  static PartnerSwapSpot leavingAt(
    PartnerSwapMoment moment, {
    required bool hasEntering,
  }) => switch ((_isSmall(moment), hasEntering)) {
    (true, true) => _smallBench,
    (true, false) => _smallRaised,
    (false, true) => _bench,
    (false, false) => _raised,
  };

  /// O encaixe da dupla.
  static Rect groove(PartnerSwapMoment moment) => _isSmall(moment)
      ? const Rect.fromLTWH(12, 24, 184, 96)
      : const Rect.fromLTWH(14, 102, 318, 168);

  static double benchBed(PartnerSwapMoment moment) =>
      _isSmall(moment) ? 56 : 82;
  static double neckWidth(PartnerSwapMoment moment) =>
      _isSmall(moment) ? 24 : 40;

  /// A área que desfaz: o banco e a plaquinha dele.
  static const Rect undo = Rect.fromLTRB(250, 28, 378, 112);

  static const Rect channel = Rect.fromLTWH(222, 264, 52, 142);

  static const double _openHeight = 396;
  static const double _chosenHeight = 334;
  static const double _searchHeight = 140;

  static double height(PartnerSwapMoment moment, {required int members}) =>
      switch (moment) {
        PartnerSwapMoment.point => PartnerSwapGrid.of(members).height,
        PartnerSwapMoment.open => _openHeight,
        PartnerSwapMoment.chosen => _chosenHeight,
        PartnerSwapMoment.search => _searchHeight,
      };

  static Offset glow(PartnerSwapMoment moment) =>
      moment == PartnerSwapMoment.point
      ? const Offset(195, 270)
      : seatAt(moment).center;
}

/// A equipe inteira dentro de um encaixe só.
@immutable
class PartnerSwapGrid {
  const PartnerSwapGrid._({
    required this.centers,
    required this.size,
    required this.groove,
  });

  /// Até quatro pessoas em duas colunas; daí em diante, em três.
  factory PartnerSwapGrid.of(int count) {
    final isWide = count > 4;
    final columns = isWide ? _threeColumns : _twoColumns;
    final size = isWide ? 92.0 : 124.0;
    final pitch = isWide ? 146.0 : 176.0;
    final rows = math.max(1, (count / columns.length).ceil());
    final firstRow = _top + size / 2 + 20;
    return PartnerSwapGrid._(
      centers: [
        for (var i = 0; i < count; i++)
          Offset(
            _x(i, count, columns),
            firstRow + pitch * (i ~/ columns.length),
          ),
      ],
      size: size,
      groove: Rect.fromLTWH(24, _top, 342, rows * pitch),
    );
  }

  final List<Offset> centers;
  final double size;
  final Rect groove;

  static const double _top = 96;
  static const double _middle = 195;
  static const _twoColumns = [113.0, 277.0];
  static const _threeColumns = [83.0, _middle, 307.0];

  /// A última linha fica no meio quando não enche.
  static double _x(int index, int count, List<double> columns) {
    final inRow = math.min(
      columns.length,
      count - index ~/ columns.length * columns.length,
    );
    final column = index % columns.length;
    if (inRow == columns.length) return columns[column];
    final step = columns[1] - columns[0];
    return _middle + (column - (inRow - 1) / 2) * step;
  }

  double get height => groove.bottom + 18;
}

/// Onde cada peça fica com a dupla travada: ninguém sai nem entra.
abstract final class PartnerSwapPairPlan {
  PartnerSwapPairPlan._();

  static const Rect groove = Rect.fromLTWH(36, 142, 318, 168);
  static const Rect bar = Rect.fromLTWH(120, 200, 150, 52);
  static const Offset seal = Offset(195, 308);
  static const double sealSize = 48;
  static const Offset left = Offset(120, 226);
  static const Offset right = Offset(270, 226);
  static const double disc = 140;
}
