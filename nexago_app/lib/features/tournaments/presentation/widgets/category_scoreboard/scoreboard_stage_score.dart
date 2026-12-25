import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_colors.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_geometry.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_icons.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_text.dart';

/// Página de placar: dois números gigantes com a rede entre eles.
class ScoreboardStageScore extends StatelessWidget {
  const ScoreboardStageScore({
    super.key,
    required this.page,
    required this.colors,
    required this.geometry,
  });

  static const _netThickness = 2.0;

  final ScoreboardStagePage page;
  final ScoreboardStageColors colors;
  final ScoreboardStageGeometry geometry;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      _net(),
      for (final (side, place) in [
        (page.sideA, geometry.sideA),
        (page.sideB, geometry.sideB),
      ]) ...[
        if (side.score.isNotEmpty)
          _ScoreNumber(
            side: side,
            place: place,
            geometry: geometry,
            color: colors.score(side),
          ),
        _name(side, place),
        if (side.isServing) _serveMark(place),
        if (side.setsLabel.isNotEmpty) _sets(side, place),
      ],
      if (page.infoLine.isNotEmpty) _info(),
    ],
  );

  Widget _net() => Positioned(
    left: geometry.netCenterX - geometry.netLength / 2,
    top: geometry.netCenterY - _netThickness / 2,
    width: geometry.netLength,
    height: _netThickness,
    child: Opacity(
      opacity: geometry.textOpacity,
      child: Transform.rotate(
        angle: geometry.netTurns * 2 * math.pi,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.net,
            borderRadius: BorderRadius.circular(_netThickness),
          ),
        ),
      ),
    ),
  );

  Widget _name(ScoreboardStageSide side, ScoreboardSideGeometry place) =>
      Positioned(
        left: place.nameCenterX - geometry.nameWidth / 2,
        top: place.nameTop,
        width: geometry.nameWidth,
        child: Opacity(
          opacity: geometry.textOpacity,
          child: Center(
            heightFactor: 1,
            child: ScoreboardStageText(
              side.name,
              maxWidth: geometry.nameWidth,
              fitFontSize: geometry.isBig
                  ? ScoreboardStageGeometry.bigNameFont
                  : ScoreboardStageGeometry.midNameFont,
              maxLines: geometry.isBig ? 1 : 2,
              style: ScoreboardPalette.text(
                geometry.nameFontSize,
                FontWeight.w700,
                letterSpacing: -0.4,
                color: colors.name(side),
              ).copyWith(height: 1.3),
            ),
          ),
        ),
      );

  Widget _serveMark(ScoreboardSideGeometry place) => Positioned(
    left: place.serveLeft,
    top: place.tagTop,
    child: Opacity(
      opacity: geometry.textOpacity,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ScoreboardStageIcon(
            ScoreboardStageGlyph.ball,
            color: colors.ink,
            size: 16,
          ),
          const SizedBox(width: 5),
          Text(
            'saque',
            textScaler: TextScaler.noScaling,
            style: ScoreboardPalette.text(
              13,
              FontWeight.w700,
              height: 18,
              color: colors.ink,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _sets(ScoreboardStageSide side, ScoreboardSideGeometry place) =>
      Positioned(
        right: place.setsRight,
        top: place.tagTop,
        child: Opacity(
          opacity: geometry.setsOpacity,
          child: Text(
            side.setsLabel,
            textScaler: TextScaler.noScaling,
            style: ScoreboardPalette.text(
              15,
              FontWeight.w800,
              height: 18,
              color: colors.ink,
            ),
          ),
        ),
      );

  /// No placar grande o fundo do texto abre a rede ao meio.
  Widget _info() => Positioned(
    left: ScoreboardStageGeometry.sideMargin,
    right: ScoreboardStageGeometry.sideMargin,
    top: geometry.infoTop,
    child: Opacity(
      opacity: geometry.textOpacity,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: ColoredBox(
          color: colors.ground,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              page.infoLine,
              maxLines: 1,
              textScaler: TextScaler.noScaling,
              style: ScoreboardPalette.text(
                14,
                FontWeight.w600,
                height: 22,
                color: colors.infoInk,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// O número é desenhado no corpo do encaixe de baixo e reduzido por escala:
/// o caminho entre os encaixes não refaz o texto.
class _ScoreNumber extends StatelessWidget {
  const _ScoreNumber({
    required this.side,
    required this.place,
    required this.geometry,
    required this.color,
  });

  final ScoreboardStageSide side;
  final ScoreboardSideGeometry place;
  final ScoreboardStageGeometry geometry;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final font = geometry.scoreFontSize;
    final width = geometry.netCenterX * 2;
    return Positioned(
      left: place.scoreCenterX - width / 2,
      top: place.scoreCenterY - font / 2,
      width: width,
      height: font,
      child: Transform.scale(
        scale: geometry.scoreScale,
        child: Text(
          side.score,
          textAlign: TextAlign.center,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.visible,
          textScaler: TextScaler.noScaling,
          style: ScoreboardPalette.mono(
            font,
            FontWeight.w700,
            height: font,
            letterSpacing: font * ScoreboardStageGeometry.scoreTracking,
            color: color,
          ).copyWith(leadingDistribution: TextLeadingDistribution.even),
        ),
      ),
    );
  }
}
