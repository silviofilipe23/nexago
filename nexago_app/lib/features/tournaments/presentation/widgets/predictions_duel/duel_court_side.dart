import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../domain/predictions/duel/prediction_duel_view.dart';
import 'duel_athlete_disc.dart';
import 'duel_athlete_names.dart';
import 'duel_athlete_spots.dart';
import 'duel_court_geometry.dart';
import 'duel_court_look.dart';

/// Quem pisa num lado da quadra: os atletas e, ao vivo, o placar. Preenche a
/// quadra inteira e não recebe toque.
class DuelCourtSide extends StatelessWidget {
  const DuelCourtSide({
    super.key,
    required this.team,
    required this.side,
    required this.isLive,
    required this.geometry,
    required this.look,
  });

  /// Nome com mais letras que isto baixa o corpo de todos do lado.
  static const int _longName = 9;
  static const double _longNameSize = 19;

  final PredictionDuelTeam team;
  final PredictionDuelSide side;
  final bool isLive;
  final DuelCourtGeometry geometry;
  final DuelSideLook look;

  /// Altura que os atletas de [team] pedem, no desenho de 390 de largura.
  static double contentHeight(
    PredictionDuelTeam team, {
    required bool isLive,
    required TextScaler textScaler,
  }) {
    final spots = DuelSpots.of(duelAthletesOf(team).length, isLive: isLive);
    final lines = duelUsesTeamName(team) ? 2 : 1;
    final line = textScaler.scale(spots.nameSize) * DuelSpots.nameLineHeight;
    return spots.contentHeight(line * lines);
  }

  /// Corpo dos nomes de [team] no desenho de 390 de largura.
  static double nameSize(PredictionDuelTeam team, {required bool isLive}) =>
      _nameSizeOf(
        _labelsOf(team),
        DuelSpots.of(duelAthletesOf(team).length, isLive: isLive),
      );

  static List<String> _labelsOf(PredictionDuelTeam team) =>
      duelUsesTeamName(team)
      ? [team.name]
      : [for (final athlete in duelAthletesOf(team)) athlete.label];

  static double _nameSizeOf(List<String> labels, DuelSpots spots) {
    final isLong = labels.any((label) => label.length > _longName);
    return isLong ? math.min(_longNameSize, spots.nameSize) : spots.nameSize;
  }

  @override
  Widget build(BuildContext context) {
    final athletes = duelAthletesOf(team);
    final spots = DuelSpots.of(athletes.length, isLive: isLive);
    final usesTeamName = duelUsesTeamName(team);
    final labels = _labelsOf(team);
    final textScaler = MediaQuery.textScalerOf(context);
    final nameHeight =
        textScaler.scale(spots.nameSize) * DuelSpots.nameLineHeight;
    final names = DuelNameStyle.fit(
      names: labels,
      size: _nameSizeOf(labels, spots) * geometry.scale,
      maxWidth: spots.nameWidth * geometry.widthScale,
      maxLines: usesTeamName ? 2 : 1,
      textScaler: textScaler,
    );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (final (index, athlete) in athletes.indexed)
          _centeredAt(
            geometry.place(side, spots.placeOf(index, nameHeight)),
            _athlete(athlete, labels[index], names, spots),
          ),
        if (isLive)
          _centeredAt(
            geometry.place(side, spots.score),
            _DuelScore(
              team: team,
              color: look.ink,
              size: spots.scoreSize * geometry.scale,
            ),
          ),
      ],
    );
  }

  Widget _athlete(
    PredictionDuelAthlete athlete,
    String label,
    DuelNameStyle names,
    DuelSpots spots,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DuelAthleteDisc(
          athlete: athlete,
          size: spots.disc * geometry.scale,
          color: look.disc,
          ring: look.ring,
        ),
        SizedBox(height: spots.gap * geometry.scale),
        SizedBox(
          width: spots.nameWidth * geometry.widthScale,
          child: Text(
            label,
            maxLines: names.maxLines,
            softWrap: names.maxLines > 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: names.style.copyWith(color: look.ink),
          ),
        ),
      ],
    );
  }

  static Widget _centeredAt(Offset center, Widget child) => Positioned(
    left: center.dx,
    top: center.dy,
    child: FractionalTranslation(
      translation: const Offset(-0.5, -0.5),
      child: child,
    ),
  );
}

/// Pontos do set em curso e os sets de um lado.
class _DuelScore extends StatelessWidget {
  const _DuelScore({
    required this.team,
    required this.color,
    required this.size,
  });

  static const double _lineHeight = 54 / 56;
  static const double _tracking = -4 / 56;
  static const double _setsFactor = 13 / 56;
  static const double _smallestSets = 10;

  /// Teto da altura: em quadra baixa o bloco encolhe em vez de encostar nos
  /// atletas.
  static const double _heightFactor = 76 / 56;

  /// Entre o placar e os atletas do trio e do quinteto não cabe mais que isto.
  static const double _maxSetsScale = 1.15;

  final PredictionDuelTeam team;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final setsSize = size * _setsFactor;
    return SizedBox(
      height: size * _heightFactor,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (team.points.isNotEmpty)
              Transform.translate(
                // O espaço negativo também sobra depois do último número.
                offset: Offset(-size * _tracking / 2, 0),
                child: Text(
                  team.points,
                  maxLines: 1,
                  textScaler: TextScaler.noScaling,
                  style: AppTypography.mono(
                    fontSize: size,
                    color: color,
                    height: _lineHeight,
                    letterSpacing: size * _tracking,
                  ),
                ),
              ),
            if (team.setsLabel.isNotEmpty)
              Text(
                team.setsLabel,
                maxLines: 1,
                textScaler: MediaQuery.textScalerOf(
                  context,
                ).clamp(maxScaleFactor: _maxSetsScale),
                style: AppTypography.soraRegular(
                  fontSize: setsSize < _smallestSets ? _smallestSets : setsSize,
                  color: color,
                  height: 18 / 13,
                  letterSpacing: -0.2,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
