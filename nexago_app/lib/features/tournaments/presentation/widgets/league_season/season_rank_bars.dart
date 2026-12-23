import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/league_season/league_season_view.dart';
import '../tournament_poster/poster_atoms.dart';

/// As barrinhas de uma linha do ranking, uma por etapa: cheia quando conta,
/// vazada quando descartada, um traço quando não pontuou ou ainda não foi jogada.
class SeasonRankBars extends StatelessWidget {
  const SeasonRankBars({super.key, required this.bars, this.isViewer = false});

  static const double height = 28;
  static const double _barWidth = 7;
  static const double _gap = 3;

  /// Largura de 8 etapas; temporada mais longa estreita as barras.
  static const double _maxWidth = 8 * (_barWidth + _gap) - _gap;

  final List<LeagueSeasonBar> bars;
  final bool isViewer;

  @override
  Widget build(BuildContext context) {
    if (bars.isEmpty) return const SizedBox.shrink();
    final natural = bars.length * (_barWidth + _gap) - _gap;
    final scale = math.min(1.0, _maxWidth / natural);
    return ExcludeSemantics(
      child: SizedBox(
        height: height,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < bars.length; i++) ...[
              if (i > 0) SizedBox(width: _gap * scale),
              SeasonRankBar(
                bar: bars[i],
                width: _barWidth * scale,
                isViewer: isViewer,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Uma barrinha.
class SeasonRankBar extends StatelessWidget {
  const SeasonRankBar({
    super.key,
    required this.bar,
    required this.width,
    required this.isViewer,
  });

  static const double _minHeight = 5;
  static const double _dashHeight = 3;

  final LeagueSeasonBar bar;
  final double width;
  final bool isViewer;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final height = math.max(_minHeight, bar.fraction * SeasonRankBars.height);
    final (Color? fill, Border? border, double barHeight) = switch (bar.kind) {
      LeagueSeasonResultKind.counted => (
        isViewer ? colors.onSurface : posterSecondary(context),
        null,
        height,
      ),
      LeagueSeasonResultKind.discarded => (
        null,
        Border.all(color: colors.onSurfaceMuted),
        height,
      ),
      LeagueSeasonResultKind.missed => (
        colors.onSurface.withValues(alpha: 0.32),
        null,
        _dashHeight,
      ),
      LeagueSeasonResultKind.pending => (
        colors.onSurface.withValues(alpha: 0.18),
        null,
        _dashHeight,
      ),
    };
    return Container(
      width: width,
      height: barHeight,
      decoration: BoxDecoration(
        color: fill,
        border: border,
        borderRadius: const BorderRadius.all(Radius.circular(2)),
      ),
    );
  }
}
