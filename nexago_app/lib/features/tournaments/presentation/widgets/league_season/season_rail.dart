import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/league_season/league_season_view.dart';
import '../tournament_poster/poster_atoms.dart';
import 'season_rail_disc.dart';
import 'season_style.dart';

/// Trilho da temporada: um disco por página, ligados por uma linha (cheia até
/// a última etapa encerrada, tracejada dali em diante), e a legenda embaixo.
///
/// Até [maxFixed] pontos dividem a largura; acima disso o trilho rola e o ponto
/// da página atual fica à vista.
class SeasonRail extends StatefulWidget {
  const SeasonRail({
    super.key,
    required this.marks,
    required this.currentIndex,
    required this.onSelect,
  });

  static const int maxFixed = 7;
  static const double _margin = 20;
  static const double _scrollCell = 52;

  /// Num tablet os discos não se espalham pela tela toda.
  static const double _maxWidth = 560;

  final List<LeagueSeasonMark> marks;
  final int currentIndex;
  final ValueChanged<int> onSelect;

  @override
  State<SeasonRail> createState() => _SeasonRailState();
}

class _SeasonRailState extends State<SeasonRail> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _revealAfterLayout(animate: false);
  }

  @override
  void didUpdateWidget(SeasonRail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex ||
        oldWidget.marks.length != widget.marks.length) {
      _revealAfterLayout(animate: true);
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _revealAfterLayout({required bool animate}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final position = _scroll.position;
      final center =
          SeasonRail._margin +
          (widget.currentIndex + 0.5) * SeasonRail._scrollCell;
      final target = (center - position.viewportDimension / 2).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      );
      if (!animate || MediaQuery.disableAnimationsOf(context)) {
        _scroll.jumpTo(target);
        return;
      }
      _scroll.animateTo(
        target,
        duration: AppMotion.base,
        curve: AppMotion.curve,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.marks.length;
    if (count == 0) return const SizedBox.shrink();
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'Trilho da temporada',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = math.min(
            constraints.maxWidth - SeasonRail._margin * 2,
            SeasonRail._maxWidth,
          );
          final cell = width / math.max(count, 1);
          if (count <= SeasonRail.maxFixed && cell >= SeasonStyle.minTap) {
            return Center(heightFactor: 1, child: _track(cell));
          }
          // Temporada longa que cabe inteira num tablet: centralizada.
          final scrollWidth =
              count * SeasonRail._scrollCell + SeasonRail._margin * 2;
          if (scrollWidth <= constraints.maxWidth) {
            return Center(
              heightFactor: 1,
              child: _track(SeasonRail._scrollCell),
            );
          }
          return SingleChildScrollView(
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: SeasonRail._margin),
            child: _track(SeasonRail._scrollCell),
          );
        },
      ),
    );
  }

  Widget _track(double cell) {
    return Builder(
      builder: (context) => CustomPaint(
        painter: _RailLinePainter(
          count: widget.marks.length,
          lastDone: widget.marks.lastIndexWhere((mark) => mark.kind.isDone),
          cell: cell,
          color: context.themeColors.onSurface.withValues(alpha: 0.28),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (index, mark) in widget.marks.indexed)
              SizedBox(width: cell, child: _stop(context, index, mark)),
          ],
        ),
      ),
    );
  }

  Widget _stop(BuildContext context, int index, LeagueSeasonMark mark) {
    final colors = context.themeColors;
    final isCurrent = index == widget.currentIndex;
    return PosterPressable(
      onTap: () => widget.onSelect(index),
      semanticLabel: mark.semanticLabel,
      selected: isCurrent,
      child: Column(
        children: [
          const SizedBox(height: SeasonRailDisc.topGap),
          SeasonRailDisc(mark: mark, isCurrent: isCurrent),
          const SizedBox(height: 6),
          Text(
            mark.caption,
            maxLines: 1,
            textAlign: TextAlign.center,
            style: SeasonStyle.text(
              11,
              16,
              weight: isCurrent ? FontWeight.w700 : FontWeight.w500,
              color: isCurrent ? colors.onSurface : colors.onSurfaceMuted,
            ),
          ),
        ],
      ),
    );
  }
}

/// Os traços entre os discos.
class _RailLinePainter extends CustomPainter {
  const _RailLinePainter({
    required this.count,
    required this.lastDone,
    required this.cell,
    required this.color,
  });

  static const double _stroke = 2;

  /// Do centro do disco ao começo do traço.
  static const double _clearance = SeasonRailDisc.size / 2 + 3;
  static const double _dash = 6;
  static const double _dashGap = 4;

  final int count;
  final int lastDone;
  final double cell;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = _stroke;
    const y = SeasonRailDisc.topGap + SeasonRailDisc.size / 2;
    for (var i = 0; i < count - 1; i++) {
      final from = (i + 0.5) * cell + _clearance;
      final to = (i + 1.5) * cell - _clearance;
      if (i < lastDone) {
        canvas.drawLine(Offset(from, y), Offset(to, y), paint);
        continue;
      }
      for (var x = from; x < to; x += _dash + _dashGap) {
        canvas.drawLine(
          Offset(x, y),
          Offset(math.min(x + _dash, to), y),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_RailLinePainter oldDelegate) =>
      oldDelegate.count != count ||
      oldDelegate.lastDone != lastDone ||
      oldDelegate.cell != cell ||
      oldDelegate.color != color;
}
