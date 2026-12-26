import 'package:flutter/material.dart';

import '../../../../organizer/domain/tournament_create/tournament_create_draft.dart';
import 'duel_ball_painter.dart';

/// O desenho da bola, conforme o esporte do torneio.
enum DuelBallKind {
  volleyball,
  tennis,
  football,
  neutral;

  /// [sport] é o `tournaments/{id}.sport`. Vazio é torneio antigo, de vôlei de
  /// praia; esporte que esta versão não conhece leva a bola neutra.
  static DuelBallKind of(String sport) {
    final parsed = parseTournamentSport(sport);
    if (parsed.raw != null) return neutral;
    return switch (parsed.sport) {
      TournamentSport.beachVolleyball ||
      TournamentSport.indoorVolleyball => volleyball,
      TournamentSport.beachTennis ||
      TournamentSport.tennis ||
      TournamentSport.padel => tennis,
      TournamentSport.footvolley => football,
    };
  }
}

/// A bola do Duelo. Decorativa: quem fala é o lado da quadra.
class DuelBall extends StatelessWidget {
  const DuelBall({super.key, required this.sport, required this.size});

  static const List<BoxShadow> _shadow = [
    BoxShadow(color: Color(0x80020203), offset: Offset(0, 8), blurRadius: 16),
  ];

  final String sport;
  final double size;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: _shadow,
        ),
        child: CustomPaint(
          size: Size.square(size),
          painter: DuelBallPainter(DuelBallKind.of(sport)),
        ),
      ),
    );
  }
}
