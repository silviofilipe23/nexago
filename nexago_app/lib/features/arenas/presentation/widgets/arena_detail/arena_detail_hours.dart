import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';

import '../../../domain/arena_detail_hours_logic.dart';

/// "Aberta agora · até 23:00" no topo do perfil, com bolinha verde quando
/// está aberta.
class ArenaDetailOpenStatusLine extends StatelessWidget {
  const ArenaDetailOpenStatusLine({super.key, required this.status});

  final ArenaOpenStatus status;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final color = status.isOpen ? colors.win : colors.onSurfaceMuted;
    return Row(
      children: [
        SizedBox(
          width: 18,
          child: Center(
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            status.label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ),
      ],
    );
  }
}

/// Horários da semana em cartão, na aba Sobre. A linha de hoje vem em
/// destaque quando [todayWeekday] é informado (`DateTime.weekday`).
class ArenaDetailWeekHours extends StatelessWidget {
  const ArenaDetailWeekHours({
    super.key,
    required this.rows,
    this.todayWeekday,
  });

  final List<ArenaWeekHoursRow> rows;
  final int? todayWeekday;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return const SizedBox.shrink();
    final colors = context.themeColors;
    final theme = Theme.of(context);
    final today = todayWeekday;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.outline.withValues(alpha: 0.35)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final row in rows)
              _WeekHoursLine(
                row: row,
                isToday: today != null && row.includesWeekday(today),
                theme: theme,
              ),
          ],
        ),
      ),
    );
  }
}

class _WeekHoursLine extends StatelessWidget {
  const _WeekHoursLine({
    required this.row,
    required this.isToday,
    required this.theme,
  });

  final ArenaWeekHoursRow row;
  final bool isToday;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final closed = row.hoursLabel == 'Fechado';
    final color = isToday ? colors.onSurface : colors.onSurfaceMuted;
    final weight = isToday ? FontWeight.w800 : FontWeight.w600;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              isToday ? '${row.daysLabel} · hoje' : row.daysLabel,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: color,
                fontWeight: weight,
              ),
            ),
          ),
          Text(
            row.hoursLabel,
            style: AppTypography.mono(
              fontSize: 13,
              fontWeight: isToday ? FontWeight.w800 : FontWeight.w700,
              color: closed && !isToday ? colors.onSurfaceMuted : color,
            ),
          ),
        ],
      ),
    );
  }
}
