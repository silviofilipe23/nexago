import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../domain/predictions/duel/prediction_duel_view.dart';
import 'duel_athlete_spots.dart';

/// Os atletas que o lado desenha: no máximo cinco, e sempre pelo menos um.
List<PredictionDuelAthlete> duelAthletesOf(PredictionDuelTeam team) {
  if (team.athletes.isNotEmpty) {
    return team.athletes.take(DuelSpots.maxAthletes).toList(growable: false);
  }
  final name = team.name.trim();
  return [
    PredictionDuelAthlete(
      label: '',
      initials: name.isEmpty ? '' : name.characters.first.toUpperCase(),
    ),
  ];
}

/// Sem nome de atleta, o disco único leva o nome da equipe, em até duas linhas.
bool duelUsesTeamName(PredictionDuelTeam team) {
  final athletes = duelAthletesOf(team);
  return athletes.length == 1 && athletes.first.label.trim().isEmpty;
}

/// O corpo dos nomes de um lado: um só para todos, para um nome comprido não
/// deixar o parceiro com letra maior.
@immutable
class DuelNameStyle {
  const DuelNameStyle._(this.style, this.maxLines, {required this.fits});

  /// Maior corpo em que todos os [names] cabem em [maxWidth].
  factory DuelNameStyle.fit({
    required Iterable<String> names,
    required double size,
    required double maxWidth,
    required int maxLines,
    required TextScaler textScaler,
    double smallest = _smallest,
  }) {
    bool fits(double candidate) => names.every(
      (name) => _fits(name, candidate, maxWidth, maxLines, textScaler),
    );
    var candidate = size;
    while (textScaler.scale(candidate) > smallest && !fits(candidate)) {
      candidate -= _step;
    }
    return DuelNameStyle._(
      _styleOf(candidate),
      maxLines,
      fits: fits(candidate),
    );
  }

  /// Menor letra na tela, já com a ampliação do sistema. Abaixo disto, "…".
  static const double _smallest = 8;
  static const double _step = 0.5;
  static const double _letterSpacingFactor = -0.026;

  final TextStyle style;
  final int maxLines;

  /// Todos os nomes couberam; senão, a sobra vira "…".
  final bool fits;

  static TextStyle _styleOf(double size) => AppTypography.soraRegular(
    fontSize: size,
    fontWeight: FontWeight.w800,
    letterSpacing: size * _letterSpacingFactor,
    height: DuelSpots.nameLineHeight,
  );

  static bool _fits(
    String name,
    double size,
    double maxWidth,
    int maxLines,
    TextScaler textScaler,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: name, style: _styleOf(size)),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
      maxLines: maxLines,
    )..layout(maxWidth: maxWidth);
    // Em duas linhas, a palavra mais longa também tem de caber inteira.
    final fits =
        !painter.didExceedMaxLines &&
        (maxLines == 1
                ? painter.maxIntrinsicWidth
                : painter.minIntrinsicWidth) <=
            maxWidth;
    painter.dispose();
    return fits;
  }
}
