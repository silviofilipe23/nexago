import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../professor_links/presentation/widgets/professor_links_ui.dart';
import '../../domain/athlete_training.dart';
import '../../domain/training_agenda_month.dart';
import 'training_agenda_atoms.dart';
import 'training_origin_widgets.dart';

/// Metade de cima da Agenda "Mês vivo": cabeçalho com os meses, filtro por
/// origem, grade do mês (ou a linha da semana) e o resumo do período.

/// Letra que cresce só até [max]: cabeçalho e grade têm altura fixa.
Widget _clampText(double max, Widget child) =>
    MediaQuery.withClampedTextScaling(maxScaleFactor: max, child: child);

// ── cabeçalho ────────────────────────────────────────────────────────────

/// Voltar · nome do mês com os meses da janela · "Hoje" · Mês | Semana.
class TrainingAgendaHeader extends StatelessWidget {
  const TrainingAgendaHeader({
    super.key,
    required this.selectedDay,
    required this.months,
    required this.weekMode,
    required this.showToday,
    required this.onBack,
    required this.onMonth,
    required this.onToday,
    required this.onWeekMode,
  });

  final String selectedDay;
  final List<String> months;
  final bool weekMode;
  final bool showToday;
  final VoidCallback onBack;
  final ValueChanged<String> onMonth;
  final VoidCallback onToday;
  final ValueChanged<bool> onWeekMode;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final month = agendaMonthOf(selectedDay);
    return _clampText(
      1.1,
      Row(
        children: [
          AgendaTap(
            key: const Key('training-agenda-back'),
            label: 'Voltar',
            onTap: onBack,
            child: SizedBox.square(
              dimension: 44,
              child: Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 20,
                color: colors.onSurface,
              ),
            ),
          ),
          Expanded(
            child: SizedBox(
              height: 46,
              child: Stack(
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: 27,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Semantics(
                        header: true,
                        child: Text(
                          agendaMonthName(month),
                          key: const Key('training-agenda-title'),
                          style: ProfessorLinksStyle.display(
                            22,
                            color: colors.onSurface,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (weekMode)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: 16,
                      child: Text(
                        trainingWeekLabel(selectedDay),
                        key: const Key('training-agenda-week-label'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ProfessorLinksStyle.mono(
                          11,
                          color: colors.onSurfaceMuted,
                        ).copyWith(letterSpacing: 0.2, height: 1.4),
                      ),
                    )
                  else
                    Positioned.fill(
                      top: 2,
                      child: _MonthLabels(
                        months: months,
                        current: month,
                        onMonth: onMonth,
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (showToday)
            AgendaTap(
              key: const Key('training-agenda-today'),
              label: 'Voltar para hoje',
              onTap: onToday,
              child: Container(
                height: 44,
                constraints: const BoxConstraints(minWidth: 44),
                padding: const EdgeInsets.symmetric(horizontal: 6),
                alignment: Alignment.center,
                child: Container(
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.brand,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    'Hoje',
                    style: AppTypography.ui(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: ProfessorLinksStyle.onBrand,
                    ),
                  ),
                ),
              ),
            ),
          _ModeSwitch(weekMode: weekMode, onChanged: onWeekMode),
        ],
      ),
    );
  }
}

/// "DEZ · JAN · FEV": alvos de 44 com o texto no pé, sob o nome do mês. Rola
/// para o lado quando a janela toca quatro meses.
class _MonthLabels extends StatelessWidget {
  const _MonthLabels({
    required this.months,
    required this.current,
    required this.onMonth,
  });

  final List<String> months;
  final String current;
  final ValueChanged<String> onMonth;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (i, m) in months.indexed)
            AgendaTap(
              key: Key('training-agenda-month-$m'),
              label: agendaMonthName(m),
              selected: m == current,
              onTap: () => onMonth(m),
              child: SizedBox(
                width: 44,
                height: 44,
                child: Stack(
                  children: [
                    Positioned(
                      left: 0,
                      bottom: 0,
                      child: Text(
                        agendaMonthShort(m),
                        style: ProfessorLinksStyle.mono(
                          11,
                          color: m == current
                              ? colors.onSurface
                              : colors.onSurfaceMuted,
                        ).copyWith(letterSpacing: 0.4, height: 1.4),
                      ),
                    ),
                    if (i < months.length - 1)
                      Positioned(
                        left: 32,
                        bottom: 6,
                        child: Container(
                          width: 3,
                          height: 3,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: colors.onSurface.withValues(alpha: 0.35),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Controle segmentado Mês | Semana.
class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({required this.weekMode, required this.onChanged});

  final bool weekMode;
  final ValueChanged<bool> onChanged;

  static const _month = 46.0;
  static const _week = 66.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    Widget option(String label, bool week, double width) {
      final on = weekMode == week;
      return AgendaTap(
        key: Key('training-agenda-mode-${week ? 'week' : 'month'}'),
        label: 'Ver $label',
        selected: on,
        onTap: () => onChanged(week),
        child: SizedBox(
          width: width,
          height: 44,
          child: Center(
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              style: AppTypography.ui(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: on ? colors.onSurface : agendaMute(colors),
              ),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      width: _month + _week,
      height: 44,
      child: Stack(
        children: [
          Positioned.fill(
            top: 4,
            bottom: 4,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.surfaceSheet,
                borderRadius: BorderRadius.circular(18),
              ),
            ),
          ),
          AnimatedPositioned(
            duration: agendaMotion(context),
            curve: Curves.easeOutCubic,
            top: 6,
            bottom: 6,
            left: weekMode ? _month : 2,
            width: weekMode ? _week - 2 : _month - 2,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.isDark
                    ? const Color(0xFF3A3A41)
                    : colors.surfaceCard,
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
          Row(
            children: [
              option('Mês', false, _month),
              option('Semana', true, _week),
            ],
          ),
        ],
      ),
    );
  }
}

// ── filtro ───────────────────────────────────────────────────────────────

/// "Todos · Particular · Arena · Centro", cada um com a forma da grade.
class TrainingAgendaFilter extends StatelessWidget {
  const TrainingAgendaFilter({
    super.key,
    required this.origins,
    required this.selected,
    required this.onChanged,
    this.inset = 0,
  });

  final List<TrainingOrigin> origins;
  final TrainingOrigin? selected;
  final ValueChanged<TrainingOrigin?> onChanged;

  /// Folga lateral da coluna de leitura (tablet).
  final double inset;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    Widget chip(TrainingOrigin? o) {
      final on = selected == o;
      final fg = on
          ? (o == null ? colors.canvas : ProfessorLinksStyle.onBrand)
          : colors.onSurface.withValues(alpha: 0.8);
      return AgendaTap(
        key: Key('training-origin-${o?.name ?? 'all'}'),
        label: o == null
            ? 'Todas as origens'
            : 'Só ${trainingOriginLabel(o).toLowerCase()}',
        selected: on,
        onTap: () => onChanged(on ? null : o),
        child: SizedBox(
          height: 44,
          child: Center(
            child: AnimatedContainer(
              duration: agendaMotion(context),
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: !on
                    ? colors.surfaceSheet
                    : o == null
                    ? colors.onSurface
                    : trainingOriginColor(o),
                borderRadius: BorderRadius.circular(17),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (o != null) ...[
                    AgendaGlyph(
                      agendaOriginShape(o),
                      size: 11,
                      color: on
                          ? ProfessorLinksStyle.onBrand
                          : agendaOriginTone(o, colors),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    o == null ? 'Todos' : trainingOriginLabel(o),
                    style: AppTypography.ui(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: fg,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return _clampText(
      1.3,
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: 20 + inset),
        child: Row(
          children: [
            chip(null),
            for (final o in origins) ...[const SizedBox(width: 6), chip(o)],
          ],
        ),
      ),
    );
  }
}

// ── grade ────────────────────────────────────────────────────────────────

/// Grade do mês do dia escolhido; em [weekMode] recolhe para a semana dele.
class TrainingAgendaGrid extends StatelessWidget {
  const TrainingAgendaGrid({
    super.key,
    required this.selectedDay,
    required this.todayKey,
    required this.window,
    required this.weekMode,
    required this.trainings,
    required this.origin,
    required this.onDay,
  });

  static const rowHeight = 48.0;

  final String selectedDay;
  final String todayKey;
  final TrainingAgendaWindow window;
  final bool weekMode;

  /// Tudo que a agenda mostra, sem o filtro (as outras origens só apagam).
  final List<TrainingSession> trainings;
  final TrainingOrigin? origin;
  final ValueChanged<String> onDay;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final month = agendaMonthOf(selectedDay);
    final weeks = trainingMonthGrid(month);
    final current = weeks.indexWhere((w) => w.contains(selectedDay));
    final selectedColumn = agendaWeekdayIndex(selectedDay);
    final byDay = <String, List<TrainingSession>>{};
    for (final t in trainings) {
      (byDay[t.dateKey] ??= []).add(t);
    }
    final duration = agendaMotion(context, 240);
    const curve = Curves.easeOutCubic;

    return _clampText(
      1.25,
      Column(
        children: [
          ExcludeSemantics(
            child: Row(
              children: [
                for (final (i, letter) in 'STQQSSD'.split('').indexed)
                  Expanded(
                    child: Text(
                      letter,
                      textAlign: TextAlign.center,
                      style: ProfessorLinksStyle.mono(
                        11,
                        color: i == selectedColumn
                            ? colors.onSurface
                            : colors.onSurfaceMuted,
                      ).copyWith(height: 1.45),
                    ),
                  ),
              ],
            ),
          ),
          ClipRect(
            child: AnimatedContainer(
              duration: duration,
              curve: curve,
              height: rowHeight * (weekMode ? 1 : weeks.length),
              child: OverflowBox(
                alignment: Alignment.topCenter,
                minHeight: 0,
                maxHeight: double.infinity,
                child: AnimatedContainer(
                  duration: duration,
                  curve: curve,
                  transform: Matrix4.translationValues(
                    0,
                    weekMode ? -rowHeight * current : 0,
                    0,
                  ),
                  child: Column(
                    children: [
                      for (final (i, week) in weeks.indexed)
                        _WeekRow(
                          visible: !weekMode || i == current,
                          children: [
                            for (final d in week)
                              Expanded(
                                child: _cell(
                                  d,
                                  byDay[d] ?? const [],
                                  enabled:
                                      window.contains(d) &&
                                      (weekMode || agendaMonthOf(d) == month),
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cell(
    String day,
    List<TrainingSession> list, {
    required bool enabled,
  }) => _DayCell(
    key: enabled ? Key('training-agenda-day-$day') : null,
    day: day,
    todayKey: todayKey,
    trainings: enabled ? list : const [],
    origin: origin,
    selected: day == selectedDay,
    onTap: enabled ? () => onDay(day) : null,
  );
}

/// Linha da grade; escondida (modo Semana) não recebe toque nem é lida.
class _WeekRow extends StatelessWidget {
  const _WeekRow({required this.visible, required this.children});

  final bool visible;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: !visible,
    child: ExcludeSemantics(
      excluding: !visible,
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: agendaMotion(context),
        child: SizedBox(
          height: TrainingAgendaGrid.rowHeight,
          child: Row(children: children),
        ),
      ),
    ),
  );
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    super.key,
    required this.day,
    required this.todayKey,
    required this.trainings,
    required this.origin,
    required this.selected,
    required this.onTap,
  });

  /// Marcas que cabem sob o número; mais que isso vira "+N".
  static const _maxMarks = 3;

  final String day;
  final String todayKey;
  final List<TrainingSession> trainings;
  final TrainingOrigin? origin;
  final bool selected;

  /// `null`: outro mês ou fora da janela — só o número, bem apagado.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final number = '${int.parse(day.substring(8))}';
    if (onTap == null) {
      return ExcludeSemantics(
        child: _content(
          colors,
          number,
          fill: null,
          color: colors.onSurface.withValues(alpha: 0.34),
        ),
      );
    }
    final matching = [
      for (final t in trainings)
        if (trainingMatchesOrigin(t, origin)) t,
    ];
    final isToday = day == todayKey;
    final tinted = origin != null && matching.isNotEmpty;
    final Color? fill = selected
        ? colors.onSurface
        : tinted
        ? agendaOriginDayFill(origin!, colors)
        : null;
    final Color color = selected
        ? colors.canvas
        : isToday && !tinted
        ? colors.brandText
        : matching.isNotEmpty
        ? colors.onSurface
        : colors.onSurfaceMuted;
    return AgendaTap(
      label: trainingDaySpoken(day, todayKey, matching),
      selected: selected,
      onTap: onTap,
      child: _content(
        colors,
        number,
        fill: fill,
        color: color,
        bold: selected || isToday || matching.isNotEmpty,
        isToday: isToday,
        marks: _marks(colors, matching),
      ),
    );
  }

  Widget _content(
    AppThemeColors colors,
    String number, {
    required Color? fill,
    required Color color,
    bool bold = false,
    bool isToday = false,
    List<Widget> marks = const [],
  }) {
    return SizedBox(
      height: TrainingAgendaGrid.rowHeight,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          Positioned(
            top: 4,
            child: Container(
              width: 29,
              height: 29,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                // A sombra do anel é um disco cheio: o vão precisa de fundo.
                color: fill ?? (isToday ? colors.canvas : null),
                boxShadow: [
                  if (isToday)
                    BoxShadow(
                      color: AppColors.brand,
                      spreadRadius: selected ? 3.5 : 2,
                    ),
                  if (isToday && selected)
                    BoxShadow(color: colors.canvas, spreadRadius: 1.5),
                ],
              ),
              child: Text(
                number,
                style: ProfessorLinksStyle.display(
                  15.5,
                  weight: bold ? FontWeight.w700 : FontWeight.w400,
                  color: color,
                ),
              ),
            ),
          ),
          Positioned(
            top: isToday
                ? 36
                : fill != null
                ? 34.5
                : 32.5,
            height: 11,
            child: Row(children: marks),
          ),
        ],
      ),
    );
  }

  List<Widget> _marks(AppThemeColors colors, List<TrainingSession> matching) {
    // Sem lugar para todas, as do filtro vêm primeiro.
    final overflow = trainings.length > _maxMarks;
    final ordered = overflow
        ? [
            ...matching,
            for (final t in trainings)
              if (!matching.contains(t)) t,
          ]
        : trainings;
    final shown = overflow ? ordered.take(_maxMarks - 1) : ordered;
    return [
      for (final (i, t) in shown.indexed) ...[
        if (i > 0) const SizedBox(width: 2),
        Builder(
          builder: (context) {
            final (shape, color) = agendaMarkOf(
              t,
              colors,
              filtered: origin != null,
            );
            return AnimatedOpacity(
              opacity: matching.contains(t) ? 1 : 0.2,
              duration: agendaMotion(context),
              child: AgendaGlyph(shape, color: color),
            );
          },
        ),
      ],
      if (overflow) ...[
        const SizedBox(width: 2),
        Text(
          '+${trainings.length - shown.length}',
          style: ProfessorLinksStyle.mono(
            9,
            color: colors.onSurfaceMuted,
          ).copyWith(height: 1.1),
        ),
      ],
    ];
  }
}

// ── resumo ───────────────────────────────────────────────────────────────

/// "8 feitos · 1 falta · 1 avisada · 11 pela frente": as mesmas marcas da
/// grade, contadas.
class TrainingAgendaSummaryLine extends StatelessWidget {
  const TrainingAgendaSummaryLine({
    super.key,
    required this.summary,
    required this.origin,
    required this.weekMode,
  });

  final TrainingAgendaSummary summary;
  final TrainingOrigin? origin;
  final bool weekMode;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final o = origin;
    final tone = o == null ? null : agendaOriginTone(o, colors);
    final s = summary;
    final parts = [
      (
        s.done,
        s.done == 1 ? 'feito' : 'feitos',
        AgendaGlyphShape.check,
        tone ?? colors.win,
      ),
      (
        s.absent,
        s.absent == 1 ? 'falta' : 'faltas',
        AgendaGlyphShape.cross,
        colors.live,
      ),
      (
        s.excused,
        s.excused == 1 ? 'avisada' : 'avisadas',
        AgendaGlyphShape.ring,
        colors.pending,
      ),
      (
        s.ahead,
        'pela frente',
        o == null ? AgendaGlyphShape.circle : agendaOriginShape(o),
        tone ?? colors.onSurface,
      ),
    ].where((p) => p.$1 > 0).toList();
    final style = AppTypography.ui(fontSize: 13, color: agendaMute(colors));
    final spoken = parts.isEmpty
        ? 'nenhum treino'
        : parts.map((p) => '${p.$1} ${p.$2}').join(', ');
    return Semantics(
      container: true,
      label: 'Resumo ${weekMode ? 'da semana' : 'do mês'}: $spoken',
      excludeSemantics: true,
      child: SizedBox(
        height: 22,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: parts.isEmpty
              ? Text(
                  weekMode
                      ? 'Nenhum treino nesta semana'
                      : 'Nenhum treino neste mês',
                  style: style,
                )
              : Row(
                  children: [
                    for (final (i, (n, label, shape, color))
                        in parts.indexed) ...[
                      if (i > 0) const SizedBox(width: 14),
                      AgendaGlyph(shape, size: 11, color: color),
                      const SizedBox(width: 5),
                      Text.rich(
                        TextSpan(
                          text: '$n',
                          style: style.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colors.onSurface,
                          ),
                          children: [TextSpan(text: ' $label', style: style)],
                        ),
                      ),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}
