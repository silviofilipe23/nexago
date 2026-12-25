import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// Onde os atletas de um lado pisam, de 1 a 5, e onde ficam a bola pousada e o
/// placar. `dx` é fração da largura da quadra naquela altura; `dy` são pontos
/// do desenho de 390 de largura, a partir do centro do lado.
@immutable
class DuelSpots {
  const DuelSpots({
    required this.disc,
    required this.nameSize,
    required this.gap,
    required this.nameWidth,
    required this.places,
    this.ball = Offset.zero,
    this.showsPickLabel = false,
    this.isStacked = false,
    this.score = const Offset(0, -4),
    this.scoreSize = _scoreSize,
  });

  factory DuelSpots.of(int athletes, {required bool isLive}) {
    final count = athletes.clamp(1, maxAthletes);
    return (isLive ? _live[count] : null) ?? _open[count]!;
  }

  static const int maxAthletes = 5;
  static const double _scoreSize = 56;

  /// Altura da linha dos nomes e a folga entre disco e nome usada para
  /// centralizar o conjunto.
  static const double nameLineHeight = 1.2;
  static const double _nominalGap = 4;
  static const double _rowGap = 2;

  final double disc;
  final double nameSize;
  final double gap;

  /// Largura que um nome pode ocupar sem encostar na linha ou no vizinho.
  final double nameWidth;
  final List<Offset> places;

  /// Onde a bola pousa quando este é o lado do palpite.
  final Offset ball;

  /// Cabe "Seu palpite" sob a bola (no trio e no quinteto há um atleta ali).
  final bool showsPickLabel;

  /// Há um atleta logo abaixo do outro.
  final bool isStacked;
  final Offset score;
  final double scoreSize;

  /// Fileiras uma sobre a outra se afastam quando a letra cresce, para o nome
  /// de cima não encostar no disco de baixo.
  double _spread(double nameHeight) {
    if (!isStacked) return 1;
    final pitch = 2 * places.first.dy.abs();
    return math.max(1, (disc + gap + nameHeight + _rowGap) / pitch);
  }

  /// Onde pisa o atleta [index], com o nome medindo [nameHeight].
  Offset placeOf(int index, double nameHeight) =>
      places[index].scale(1, _spread(nameHeight));

  /// Altura do conjunto disco e nome, com o nome medindo [nameHeight].
  double blockHeight(double nameHeight) => disc + _nominalGap + nameHeight;

  /// Altura ocupada por todos os atletas, em volta do centro do lado.
  double contentHeight(double nameHeight) {
    final reach = places.map((p) => p.dy.abs()).reduce(math.max);
    return 2 * reach * _spread(nameHeight) + blockHeight(nameHeight);
  }

  static const Map<int, DuelSpots> _open = {
    1: DuelSpots(
      disc: 76,
      nameSize: 24,
      gap: 6,
      nameWidth: 120,
      places: [Offset.zero],
      ball: Offset(0.285, -10),
      showsPickLabel: true,
    ),
    2: DuelSpots(
      disc: 70,
      nameSize: 23,
      gap: 6,
      nameWidth: 114,
      places: [Offset(-0.285, 0), Offset(0.285, 0)],
      ball: Offset(0, -10),
      showsPickLabel: true,
    ),
    3: DuelSpots(
      disc: 46,
      nameSize: 15,
      gap: 3,
      nameWidth: 116,
      places: [Offset(-0.31, -30), Offset(0.31, -30), Offset(0, 30)],
      ball: Offset(0, -38),
    ),
    4: DuelSpots(
      disc: 40,
      nameSize: 15,
      gap: 3,
      isStacked: true,
      nameWidth: 116,
      places: [
        Offset(-0.31, -32),
        Offset(0.31, -32),
        Offset(-0.31, 32),
        Offset(0.31, 32),
      ],
      ball: Offset(0, -10),
      showsPickLabel: true,
    ),
    5: DuelSpots(
      disc: 38,
      nameSize: 14,
      gap: 3,
      isStacked: true,
      nameWidth: 88,
      places: [
        Offset(-0.3, -32),
        Offset(0.3, -32),
        Offset(-0.3, 32),
        Offset(0.3, 32),
        Offset(0, 32),
      ],
      ball: Offset(0, -34),
    ),
  };

  /// Ao vivo o placar ocupa o centro: quem pisaria ali abre espaço.
  static const Map<int, DuelSpots> _live = {
    1: DuelSpots(
      disc: 76,
      nameSize: 24,
      gap: 6,
      nameWidth: 120,
      places: [Offset(-0.2, 0)],
      score: Offset(0.2, -4),
    ),
    3: DuelSpots(
      disc: 40,
      nameSize: 15,
      gap: 3,
      nameWidth: 92,
      places: [Offset(-0.31, 30), Offset(0, 30), Offset(0.31, 30)],
      score: Offset(0, -32),
      scoreSize: 42,
    ),
    5: DuelSpots(
      disc: 34,
      nameSize: 13,
      gap: 3,
      nameWidth: 56,
      places: [
        Offset(-0.38, 30),
        Offset(-0.19, 30),
        Offset(0, 30),
        Offset(0.19, 30),
        Offset(0.38, 30),
      ],
      score: Offset(0, -32),
      scoreSize: 42,
    ),
  };
}
