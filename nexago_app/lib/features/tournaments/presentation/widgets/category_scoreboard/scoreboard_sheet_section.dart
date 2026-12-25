import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_sheet_row.dart';

/// Um grupo da lista: o título gruda sob a cabeça da folha enquanto as linhas
/// dele passam, e sai empurrado pelo grupo seguinte.
class ScoreboardSliverSection extends StatelessWidget {
  const ScoreboardSliverSection({
    super.key,
    required this.section,
    required this.onOpenRow,
    required this.onToggleFollow,
  });

  final ScoreboardSection section;
  final ValueChanged<ScoreboardRow> onOpenRow;

  /// Id da partida.
  final ValueChanged<String> onToggleFollow;

  @override
  Widget build(BuildContext context) => SliverMainAxisGroup(
    slivers: [
      SliverPersistentHeader(
        pinned: true,
        delegate: _TitleDelegate(
          section: section,
          extent: _titleExtent(context),
        ),
      ),
      SliverList.builder(
        itemCount: section.rows.length,
        itemBuilder: (_, index) {
          final row = section.rows[index];
          return ScoreboardSheetRow(
            key: ValueKey(row.matchId),
            row: row,
            isFirst: index == 0,
            onTap: () => onOpenRow(row),
            onToggleFollow: () => onToggleFollow(row.matchId),
          );
        },
      ),
    ],
  );

  static double _titleExtent(BuildContext context) => math.max(
    ScoreboardMetrics.sectionHeaderHeight,
    ScoreboardSectionTitle.topPadding +
        MediaQuery.textScalerOf(context).scale(ScoreboardSectionTitle.size) *
            ScoreboardSectionTitle.lineFactor,
  );
}

class _TitleDelegate extends SliverPersistentHeaderDelegate {
  const _TitleDelegate({required this.section, required this.extent});

  final ScoreboardSection section;
  final double extent;

  @override
  double get maxExtent => extent;

  @override
  double get minExtent => extent;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) =>
      ScoreboardSectionTitle(section: section);

  @override
  bool shouldRebuild(_TitleDelegate old) =>
      old.section != section || old.extent != extent;
}

/// "A seguir  horário previsto            2".
class ScoreboardSectionTitle extends StatelessWidget {
  const ScoreboardSectionTitle({super.key, required this.section});

  static const topPadding = 8.0;
  static const size = 15.0;
  static const _lineHeight = 22.0;
  static const lineFactor = _lineHeight / size;

  final ScoreboardSection section;

  @override
  Widget build(BuildContext context) {
    final palette = ScoreboardPalette.of(context);
    return Semantics(
      container: true,
      header: true,
      label: [
        section.title,
        if (section.subtitle.isNotEmpty) section.subtitle,
        '${section.count}',
      ].join(', '),
      excludeSemantics: true,
      child: Container(
        color: palette.sheet,
        alignment: Alignment.topLeft,
        padding: const EdgeInsets.fromLTRB(20, topPadding, 20, 0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              section.title,
              style: ScoreboardPalette.text(
                size,
                FontWeight.w800,
                height: _lineHeight,
                letterSpacing: -0.4,
                color: palette.ink,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                section.subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ScoreboardPalette.text(
                  13,
                  FontWeight.w500,
                  height: 18,
                  color: palette.mutedInk,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${section.count}',
              style: ScoreboardPalette.mono(
                13,
                FontWeight.w600,
                height: 18,
                color: palette.mutedInk,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
