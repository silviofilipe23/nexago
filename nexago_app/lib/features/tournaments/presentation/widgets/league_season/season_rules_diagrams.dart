import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/dashed_rrect_painter.dart';
import '../../../domain/league_season/league_season_view.dart';
import '../tournament_poster/poster_atoms.dart';
import 'season_rank_dashes.dart';
import 'season_rank_text.dart';

const _boxRadius = Radius.circular(8);
const double _outlineWidth = 2;

/// As barras do exemplo: verde o que conta, vazada a descartada, tracejada a
/// etapa sem resultado.
class SeasonRulesBars extends StatelessWidget {
  const SeasonRulesBars({super.key, required this.bars});

  static const double _gap = 8;

  /// Abaixo disso o número não cabe: a temporada longa rola para o lado.
  static const double _minWidth = 40;

  final List<LeagueSeasonRuleBar> bars;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final gaps = _gap * (bars.length - 1);
      final width = math.max(
        _minWidth,
        (constraints.maxWidth - gaps) / bars.length,
      );
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final (index, bar) in bars.indexed)
              Padding(
                padding: EdgeInsets.only(left: index == 0 ? 0 : _gap),
                child: SizedBox(
                  width: width,
                  child: SeasonRulesBar(bar: bar),
                ),
              ),
          ],
        ),
      );
    },
  );
}

class SeasonRulesBar extends StatelessWidget {
  const SeasonRulesBar({super.key, required this.bar});

  static const double _maxHeight = 72;
  static const double _minHeight = 14;
  static const double _emptyHeight = 8;

  final LeagueSeasonRuleBar bar;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final counts = bar.kind == LeagueSeasonResultKind.counted;
    final ink = counts ? colors.onSurface : colors.onSurfaceMuted;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            bar.pointsLabel,
            maxLines: 1,
            style: seasonRankText(13, 20, FontWeight.w700, ink).copyWith(
              decoration: bar.kind == LeagueSeasonResultKind.discarded
                  ? TextDecoration.lineThrough
                  : null,
              decorationColor: ink,
            ),
          ),
        ),
        const SizedBox(height: 4),
        _shape(context),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            bar.caption,
            maxLines: 1,
            style: seasonRankText(
              11,
              16,
              FontWeight.w400,
              posterSecondary(context),
            ),
          ),
        ),
      ],
    );
  }

  Widget _shape(BuildContext context) {
    final colors = context.themeColors;
    final outline = colors.onSurface.withValues(alpha: 0.32);
    final height = math.max(_minHeight, bar.fraction * _maxHeight);
    return switch (bar.kind) {
      LeagueSeasonResultKind.counted => Container(
        height: height,
        decoration: BoxDecoration(
          color: colors.win,
          borderRadius: const BorderRadius.all(_boxRadius),
        ),
      ),
      LeagueSeasonResultKind.discarded => Container(
        height: height,
        decoration: BoxDecoration(
          border: Border.all(color: outline, width: _outlineWidth),
          borderRadius: const BorderRadius.all(_boxRadius),
        ),
      ),
      LeagueSeasonResultKind.missed ||
      LeagueSeasonResultKind.pending => SizedBox(
        width: double.infinity,
        height: _emptyHeight,
        child: CustomPaint(
          painter: DashedRRectPainter(
            color: outline,
            radius: _boxRadius.x,
            strokeWidth: _outlineWidth,
          ),
        ),
      ),
    };
  }
}

/// As vagas da Grande Final em verde, o corte e a primeira de fora.
class SeasonRulesSpots extends StatelessWidget {
  const SeasonRulesSpots({
    super.key,
    required this.spots,
    required this.semanticLabel,
  });

  static const int maxBoxes = 12;
  static const double _height = 28;
  static const double _gap = 4;
  static const double _minBoxWidth = 22;
  static const double _outWidth = 48;

  final int spots;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final scale = math.max(
      1.0,
      MediaQuery.textScalerOf(context).scale(12) / 12,
    );
    return Semantics(
      label: semanticLabel,
      image: true,
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final boxWidth =
              (constraints.maxWidth - _gap * (spots + 1)) / (spots + 1);
          final fits = boxWidth >= _minBoxWidth * scale;
          return SizedBox(
            height: _height * scale,
            child: spots <= maxBoxes && fits
                ? _boxes(context)
                : _continuous(context, scale),
          );
        },
      ),
    );
  }

  Widget _boxes(BuildContext context) => Row(
    children: [
      for (var place = 1; place <= spots; place++) ...[
        Expanded(child: _inside(context, [_place(context, place)])),
        const SizedBox(width: _gap),
      ],
      const _CutLine(),
      const SizedBox(width: _gap),
      Expanded(child: _outside(context)),
    ],
  );

  Widget _continuous(BuildContext context, double scale) => Row(
    children: [
      Expanded(
        child: _inside(context, [
          _place(context, 1),
          Text('…', style: _insideStyle(context)),
          _place(context, spots),
        ]),
      ),
      const SizedBox(width: _gap),
      const _CutLine(),
      const SizedBox(width: _gap),
      SizedBox(width: _outWidth * scale, child: _outside(context)),
    ],
  );

  TextStyle _insideStyle(BuildContext context) =>
      seasonRankText(12, 16, FontWeight.w700, context.themeColors.canvas);

  Widget _place(BuildContext context, int place) =>
      Text('$placeº', maxLines: 1, style: _insideStyle(context));

  Widget _inside(BuildContext context, List<Widget> labels) => Container(
    height: double.infinity,
    alignment: Alignment.center,
    padding: EdgeInsets.symmetric(horizontal: labels.length > 1 ? 12 : 0),
    decoration: BoxDecoration(
      color: context.themeColors.win,
      borderRadius: const BorderRadius.all(_boxRadius),
    ),
    child: labels.length == 1
        ? labels.single
        : Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: labels,
          ),
  );

  Widget _outside(BuildContext context) => Container(
    height: double.infinity,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      border: Border.all(
        color: context.themeColors.onSurface.withValues(alpha: 0.20),
        width: _outlineWidth,
      ),
      borderRadius: const BorderRadius.all(_boxRadius),
    ),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        '${spots + 1}º',
        maxLines: 1,
        style: seasonRankText(
          12,
          16,
          FontWeight.w700,
          posterSecondary(context),
        ),
      ),
    ),
  );
}

class _CutLine extends StatelessWidget {
  const _CutLine();

  @override
  Widget build(BuildContext context) => SeasonDashedLine(
    color: context.themeColors.pending,
    axis: Axis.vertical,
    dash: 3,
    gap: 2,
  );
}
