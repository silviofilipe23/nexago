import 'package:flutter/widgets.dart';

import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_colors.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_geometry.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_text.dart';

/// Página de relógio: a hora prevista gigante de um jogo que não começou.
class ScoreboardStageClock extends StatelessWidget {
  const ScoreboardStageClock({
    super.key,
    required this.page,
    required this.colors,
    required this.geometry,
  });

  static const _tracking = -0.08;
  static const _namesHeight = 48.0;
  static const _versusWidth = 28.0;
  static const _nameSize = 18.0;

  final ScoreboardStagePage page;
  final ScoreboardStageColors colors;
  final ScoreboardStageGeometry geometry;

  @override
  Widget build(BuildContext context) {
    final chance = page.chance;
    return Stack(
      children: [
        _row(geometry.clockCaptionTop, _caption()),
        Positioned(
          left: 0,
          right: 0,
          top: geometry.clockTop,
          height: geometry.clockFontSize,
          child: _time(),
        ),
        _row(geometry.clockNamesTop, _names()),
        if (chance != null)
          _row(
            geometry.chanceTop,
            _ChanceBar(chance: chance, page: page, colors: colors),
          ),
      ],
    );
  }

  Widget _row(double top, Widget child) => Positioned(
    left: ScoreboardStageGeometry.sideMargin,
    right: ScoreboardStageGeometry.sideMargin,
    top: top,
    child: child,
  );

  Widget _caption() => Text(
    page.clockCaption,
    textAlign: TextAlign.center,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    textScaler: TextScaler.noScaling,
    style: ScoreboardPalette.text(
      14,
      FontWeight.w600,
      height: 20,
      color: colors.softInk,
    ),
  );

  Widget _time() {
    final font = geometry.clockFontSize;
    final isFirm = page.state == ScoreboardMatchState.scheduled;
    return Text(
      page.clockTime,
      textAlign: TextAlign.center,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.visible,
      textScaler: TextScaler.noScaling,
      style: ScoreboardPalette.mono(
        font,
        FontWeight.w700,
        height: font,
        letterSpacing: font * _tracking,
        color: isFirm ? colors.ink : colors.softInk,
      ).copyWith(leadingDistribution: TextLeadingDistribution.even),
    );
  }

  Widget _names() => SizedBox(
    height: _namesHeight,
    child: Row(
      children: [
        Expanded(child: _name(page.sideA)),
        SizedBox(
          width: _versusWidth,
          child: Text(
            'x',
            textAlign: TextAlign.center,
            textScaler: TextScaler.noScaling,
            style: ScoreboardPalette.text(
              14,
              FontWeight.w600,
              color: colors.softInk,
            ),
          ),
        ),
        Expanded(child: _name(page.sideB)),
      ],
    ),
  );

  Widget _name(ScoreboardStageSide side) => LayoutBuilder(
    builder: (_, constraints) => Center(
      child: ScoreboardStageText(
        side.name,
        maxWidth: constraints.maxWidth,
        fitFontSize: _nameSize,
        maxLines: 2,
        style: ScoreboardPalette.text(
          _nameSize,
          FontWeight.w700,
          height: 23,
          letterSpacing: -0.5,
          color: colors.name(side),
        ),
      ),
    ),
  );
}

/// "54% chance de vitória antes do jogo 46%", com a barra embaixo.
class _ChanceBar extends StatelessWidget {
  const _ChanceBar({
    required this.chance,
    required this.page,
    required this.colors,
  });

  static const _height = 5.0;
  static const _gap = 3.0;

  final ScoreboardChance chance;
  final ScoreboardStagePage page;
  final ScoreboardStageColors colors;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Row(
        children: [
          _percent(chance.percentA, page.sideA),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'chance de vitória antes do jogo',
                textScaler: TextScaler.noScaling,
                style: ScoreboardPalette.text(
                  13,
                  FontWeight.w600,
                  height: 20,
                  color: colors.softInk,
                ),
              ),
            ),
          ),
          _percent(chance.percentB, page.sideB),
        ],
      ),
      const SizedBox(height: 4),
      _bar(),
    ],
  );

  Widget _percent(int value, ScoreboardStageSide side) => Text(
    '$value%',
    textScaler: TextScaler.noScaling,
    style: ScoreboardPalette.mono(
      15,
      FontWeight.w700,
      height: 20,
      letterSpacing: 0,
      color: colors.name(side),
    ),
  );

  Widget _bar() => SizedBox(
    height: _height,
    child: Row(
      children: [
        _part(chance.percentA, page.sideA.isMine, isLeading: true),
        if (chance.percentA > 0 && chance.percentB > 0)
          const SizedBox(width: _gap),
        _part(chance.percentB, page.sideB.isMine, isLeading: false),
      ],
    ),
  );

  Widget _part(int percent, bool isMine, {required bool isLeading}) => Expanded(
    flex: percent,
    child: percent == 0
        ? const SizedBox.shrink()
        : DecoratedBox(
            decoration: BoxDecoration(
              color: colors.chanceBar(isMine: isMine, isLeading: isLeading),
              borderRadius: BorderRadius.circular(_height),
            ),
            child: const SizedBox.expand(),
          ),
  );
}
