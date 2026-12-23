import 'package:flutter/material.dart';

import '../../../../../core/theme/app_borders.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/tournament_poster_category_schedule.dart';
import '../../../domain/tournament_poster_models.dart';
import 'poster_atoms.dart';
import 'poster_category_group.dart';
import 'poster_category_header.dart';
import 'poster_schedule_tile.dart';

/// Categorias durante e depois do evento: a do atleta em destaque e as outras
/// em linhas abertas, por horário.
class PosterCategoryList extends StatelessWidget {
  const PosterCategoryList({
    super.key,
    required this.schedule,
    required this.count,
    required this.onOpen,
    required this.onOpenAll,
  });

  final PosterCategorySchedule schedule;

  /// Quantas categorias o torneio tem.
  final int count;
  final ValueChanged<PosterCategory> onOpen;

  /// Abre a folha "Ver todas" (a pílula e a linha de resumo).
  final VoidCallback onOpenAll;

  @override
  Widget build(BuildContext context) {
    if (count == 0) return const SizedBox.shrink();
    final mine = schedule.mine;
    // A do atleta em quadra entra sob o título, com as outras ao vivo embaixo.
    final isMineLive = mine.isNotEmpty && mine.every((row) => row.isLive);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        PosterCategoryHeader(count: count, onOpenAll: onOpenAll),
        if (isMineLive) const PosterCategoryGroupTitle(posterLiveGroupTitle),
        if (mine.isNotEmpty) ...[
          const SizedBox(height: 4),
          _MineSurface(rows: mine, onOpen: onOpen),
          const SizedBox(height: 4),
        ],
        for (final group in schedule.groups)
          if (group.summary case final summary?)
            _SummaryRow(summary: summary, onTap: onOpenAll)
          else
            PosterCategoryGroup(
              title: isMineLive && group.slot == PosterScheduleSlot.live
                  ? null
                  : group.title,
              rows: [
                for (final row in group.rows)
                  PosterScheduleTile(
                    row: row,
                    onTap: () => onOpen(row.category),
                  ),
              ],
            ),
      ],
    );
  }
}

/// A única superfície da seção.
class _MineSurface extends StatelessWidget {
  const _MineSurface({required this.rows, required this.onOpen});

  final List<PosterScheduleRow> rows;
  final ValueChanged<PosterCategory> onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceRaised,
          borderRadius: AppRadii.xlAll,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (index, row) in rows.indexed) ...[
              if (index > 0)
                Divider(
                  height: 1,
                  thickness: 1,
                  indent: 16,
                  endIndent: 16,
                  color: AppBorders.baseSide(colors).color,
                ),
              PosterMyScheduleTile(row: row, onTap: () => onOpen(row.category)),
            ],
          ],
        ),
      ),
    );
  }
}

/// "Amanhã, a partir das 09:00", os nomes e quantas são.
class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.summary, required this.onTap});

  final PosterScheduleSummary summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenH,
        8,
        AppSpacing.screenH,
        0,
      ),
      child: PosterPressable(
        onTap: onTap,
        semanticLabel:
            '${summary.title}, ${summary.names}. Ver todas as categorias',
        child: Container(
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            border: Border(top: AppBorders.baseSide(colors)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      summary.title,
                      style: AppTypography.soraRegular(
                        fontSize: 14,
                        color: colors.onSurface,
                        height: 20 / 14,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      summary.names,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.soraRegular(
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                        color: colors.onSurfaceMuted,
                        height: 16 / 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '${summary.count}',
                style: AppTypography.mono(
                  fontSize: 13,
                  color: posterSecondary(context),
                  height: 20 / 13,
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 24,
                child: Icon(
                  Icons.keyboard_arrow_up_rounded,
                  size: 22,
                  color: colors.onSurfaceMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
