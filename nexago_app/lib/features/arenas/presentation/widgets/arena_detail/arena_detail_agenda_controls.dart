import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../domain/arena_detail_agenda_labels.dart';
import '../../../domain/arena_detail_agenda_logic.dart';

/// Faixa de dias da agenda: seis por tela, "Hoje" no dia de hoje, o dia
/// escolhido em laranja. Rola para os próximos dias.
class ArenaDetailAgendaDays extends StatefulWidget {
  const ArenaDetailAgendaDays({
    super.key,
    required this.startDay,
    required this.daysCount,
    required this.selectedDay,
    required this.today,
    required this.onSelect,
    this.horizontalPadding = 20,
  });

  static const double height = 64;
  static const double gap = 8;
  static const int visibleDays = 6;

  final DateTime startDay;
  final int daysCount;
  final DateTime selectedDay;
  final DateTime today;
  final ValueChanged<DateTime> onSelect;
  final double horizontalPadding;

  @override
  State<ArenaDetailAgendaDays> createState() => _ArenaDetailAgendaDaysState();
}

class _ArenaDetailAgendaDaysState extends State<ArenaDetailAgendaDays> {
  static final _a11yFmt = DateFormat("EEEE, d 'de' MMMM", 'pt_BR');

  final _scroll = ScrollController();
  double _chipWidth = 0;

  DateTime _dayAt(int i) => DateTime(
        widget.startDay.year,
        widget.startDay.month,
        widget.startDay.day + i,
      );

  int get _selectedIndex {
    for (var i = 0; i < widget.daysCount; i++) {
      final d = _dayAt(i);
      if (d.year == widget.selectedDay.year &&
          d.month == widget.selectedDay.month &&
          d.day == widget.selectedDay.day) {
        return i;
      }
    }
    return -1;
  }

  @override
  void didUpdateWidget(ArenaDetailAgendaDays old) {
    super.didUpdateWidget(old);
    if (old.selectedDay != widget.selectedDay) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _revealSelected());
    }
  }

  /// Traz o dia escolhido para a tela quando ele muda por fora (ex.: "Ver
  /// dom, 10"). Só rola a faixa, nunca a página.
  void _revealSelected() {
    final index = _selectedIndex;
    if (!mounted || index < 0 || !_scroll.hasClients || _chipWidth <= 0) {
      return;
    }
    final position = _scroll.position;
    final start = index * (_chipWidth + ArenaDetailAgendaDays.gap);
    final end = start + _chipWidth;
    final visibleStart = position.pixels;
    final visibleEnd = visibleStart +
        position.viewportDimension -
        widget.horizontalPadding * 2;
    double? target;
    if (start < visibleStart) target = start;
    if (end > visibleEnd) {
      target = end - position.viewportDimension + widget.horizontalPadding * 2;
    }
    if (target == null) return;
    _scroll.animateTo(
      target.clamp(0, position.maxScrollExtent),
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const gap = ArenaDetailAgendaDays.gap;
    const visible = ArenaDetailAgendaDays.visibleDays;
    return LayoutBuilder(
      builder: (context, constraints) {
        final inner = constraints.maxWidth - widget.horizontalPadding * 2;
        _chipWidth = (inner - gap * (visible - 1)) / visible;
        final selected = _selectedIndex;
        return SizedBox(
          height: ArenaDetailAgendaDays.height,
          child: ListView.separated(
            key: const Key('arena-agenda-days'),
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: widget.horizontalPadding),
            itemCount: widget.daysCount,
            separatorBuilder: (_, __) => const SizedBox(width: gap),
            itemBuilder: (context, i) {
              final day = _dayAt(i);
              return SizedBox(
                width: _chipWidth,
                child: _DayChip(
                  label: agendaDayChipLabel(day, widget.today),
                  number: agendaDayChipNumber(day),
                  semanticsLabel: _a11yFmt.format(day),
                  selected: i == selected,
                  onTap: () => widget.onSelect(day),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({
    required this.label,
    required this.number,
    required this.semanticsLabel,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String number;
  final String semanticsLabel;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final ink = selected ? AppColors.black : colors.onSurface;
    return Semantics(
      button: true,
      selected: selected,
      label: semanticsLabel,
      excludeSemantics: true,
      child: Material(
        color: selected ? AppColors.brand : colors.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: selected
              ? BorderSide.none
              : BorderSide(color: colors.outline.withValues(alpha: 0.4)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: selected ? ink : colors.onSurfaceMuted,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    number,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Esportes da agenda em pílulas; um só fica escolhido.
class ArenaDetailAgendaSportChips extends StatelessWidget {
  const ArenaDetailAgendaSportChips({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.horizontalPadding = 20,
  });

  final List<AgendaSportOption> options;
  final String? selected;
  final ValueChanged<String?> onSelected;
  final double horizontalPadding;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      key: const Key('arena-agenda-sports'),
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      child: Row(
        children: [
          for (final (i, o) in options.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            _SportChip(
              label: o.label,
              selected: o.value == selected,
              onTap: () => onSelected(o.value),
            ),
          ],
        ],
      ),
    );
  }
}

class _SportChip extends StatelessWidget {
  const _SportChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? AppColors.brand : colors.surfaceCard,
        shape: StadiumBorder(
          side: selected
              ? BorderSide.none
              : BorderSide(color: colors.outline.withValues(alpha: 0.4)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 36),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Center(
                widthFactor: 1,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: selected ? AppColors.black : colors.onSurface,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Horários livres" com o seletor de duração ao lado (1h · 1h30 · 2h). As
/// durações vêm das quadras; com uma só, fica só o título.
class ArenaDetailAgendaFreeHeader extends StatelessWidget {
  const ArenaDetailAgendaFreeHeader({
    super.key,
    required this.durations,
    required this.selectedMinutes,
    required this.onSelected,
  });

  final List<int> durations;
  final int selectedMinutes;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Row(
      children: [
        Expanded(
          child: Text(
            'Horários livres',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: colors.onSurface,
            ),
          ),
        ),
        if (durations.length > 1)
          _DurationSegments(
            durations: durations,
            selectedMinutes: selectedMinutes,
            onSelected: onSelected,
          ),
      ],
    );
  }
}

class _DurationSegments extends StatelessWidget {
  const _DurationSegments({
    required this.durations,
    required this.selectedMinutes,
    required this.onSelected,
  });

  final List<int> durations;
  final int selectedMinutes;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Container(
      key: const Key('arena-agenda-durations'),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.outline.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final minutes in durations)
            _Segment(
              label: agendaDurationLabel(minutes),
              selected: minutes == selectedMinutes,
              onTap: () => onSelected(minutes),
            ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? colors.surfaceRaised : Colors.transparent,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 30),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Center(
                widthFactor: 1,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    color: selected ? colors.onSurface : colors.onSurfaceMuted,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
