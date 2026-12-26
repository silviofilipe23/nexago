import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../domain/predictions/duel/prediction_duel_view.dart';
import 'duel_athlete_disc.dart';
import 'duel_athlete_names.dart';
import 'duel_court_ball.dart';
import 'duel_court_geometry.dart';
import 'duel_court_look.dart';

/// Um lado da quadra baixa demais para nomes sob os discos: os discos juntos,
/// o nome da equipe ao lado e, no canto, o placar ou o lugar da bola.
class DuelCourtCompactSide extends StatelessWidget {
  const DuelCourtCompactSide({
    super.key,
    required this.team,
    required this.side,
    required this.isLive,
    required this.geometry,
    required this.look,
  });

  /// Disco, no desenho de 390 de largura. É ele que pede altura aqui.
  static const double disc = 56;
  static const double _maxDisc = 34;

  /// Ao vivo o placar toma a largura de um disco.
  static const int _maxDiscs = 3;
  static const int _maxDiscsLive = 2;

  /// Quanto um disco avança depois do anterior, sem cobrir as iniciais dele.
  static const double _discStep = 0.86;
  static const double _gap = 8;
  static const double _margin = 18;

  final PredictionDuelTeam team;
  final PredictionDuelSide side;
  final bool isLive;
  final DuelCourtGeometry geometry;
  final DuelSideLook look;

  /// Onde a bola pousa: no canto direito do lado.
  static Offset ballRest(DuelCourtGeometry geometry, PredictionDuelSide side) {
    final y = geometry.centerOf(side);
    return Offset(
      geometry.size.width - _insetAt(geometry, y) - _ballRadius(geometry),
      y,
    );
  }

  static double _ballRadius(DuelCourtGeometry geometry) =>
      DuelCourtBall.radius(geometry.scale);

  static double _insetAt(DuelCourtGeometry geometry, double y) =>
      geometry.edgeAt(y) + _margin * geometry.widthScale;

  @override
  Widget build(BuildContext context) {
    final center = geometry.centerOf(side);
    final inset = _insetAt(geometry, center);
    final discSize = math.min(_maxDisc, disc * geometry.scale);
    final rowHeight = math.max(discSize, geometry.tightestRoom);
    return Stack(
      children: [
        Positioned(
          left: inset,
          right: inset,
          top: center - rowHeight / 2,
          height: rowHeight,
          child: Row(
            children: [
              _discs(discSize),
              const SizedBox(width: _gap),
              Expanded(
                child: _TeamName(
                  name: team.name,
                  color: look.ink,
                  maxHeight: geometry.tightestRoom,
                ),
              ),
              const SizedBox(width: _gap),
              if (isLive)
                _CompactScore(team: team, color: look.ink, size: discSize)
              else
                SizedBox(width: _ballRadius(geometry) * 2),
            ],
          ),
        ),
      ],
    );
  }

  Widget _discs(double size) {
    final athletes = duelAthletesOf(
      team,
    ).take(isLive ? _maxDiscsLive : _maxDiscs).toList();
    // Disco e aro da mesma cor virariam uma mancha só: o aro leva a da areia.
    final ring = look.ring == look.disc ? look.ground : look.ring;
    final step = size * _discStep;
    return SizedBox(
      width: size + step * (athletes.length - 1),
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (final (index, athlete) in athletes.indexed)
            Positioned(
              left: step * index,
              child: DuelAthleteDisc(
                athlete: athlete,
                size: size,
                color: look.disc,
                ring: ring,
              ),
            ),
        ],
      ),
    );
  }
}

/// O nome da equipe, numa linha se couber legível, senão em duas.
class _TeamName extends StatelessWidget {
  const _TeamName({
    required this.name,
    required this.color,
    required this.maxHeight,
  });

  static const double _size = 15;
  static const double _smallest = 11;

  /// Letra menor que isto em uma linha: melhor quebrar em duas.
  static const double _smallestOneLine = 13;
  static const double _lineHeight = 1.15;

  final String name;
  final Color color;
  final double maxHeight;

  @override
  Widget build(BuildContext context) {
    final textScaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, box) {
        DuelNameStyle fit(int lines, double smallest) => DuelNameStyle.fit(
          names: [name],
          size: math.min(
            _size,
            maxHeight / (lines * _lineHeight * textScaler.scale(1)),
          ),
          maxWidth: box.maxWidth,
          maxLines: lines,
          textScaler: textScaler,
          smallest: smallest,
        );
        final single = fit(1, _smallestOneLine);
        final names = single.fits ? single : fit(2, _smallest);
        return Text(
          name,
          maxLines: names.maxLines,
          overflow: TextOverflow.ellipsis,
          style: names.style.copyWith(color: color, height: _lineHeight),
        );
      },
    );
  }
}

/// O placar deitado: pontos e, ao lado, os sets.
class _CompactScore extends StatelessWidget {
  const _CompactScore({
    required this.team,
    required this.color,
    required this.size,
  });

  static const double _setsSize = 11;
  static const double _maxSetsScale = 1.15;
  static const double _tracking = -0.05;
  static const double _gap = 5;

  final PredictionDuelTeam team;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        if (team.points.isNotEmpty)
          Text(
            team.points,
            maxLines: 1,
            textScaler: TextScaler.noScaling,
            style: AppTypography.mono(
              fontSize: size,
              color: color,
              height: 1,
              letterSpacing: size * _tracking,
            ),
          ),
        if (team.setsLabel.isNotEmpty) ...[
          const SizedBox(width: _gap),
          Text(
            team.setsLabel,
            maxLines: 1,
            textScaler: MediaQuery.textScalerOf(
              context,
            ).clamp(maxScaleFactor: _maxSetsScale),
            style: AppTypography.soraRegular(fontSize: _setsSize, color: color),
          ),
        ],
      ],
    );
  }
}
