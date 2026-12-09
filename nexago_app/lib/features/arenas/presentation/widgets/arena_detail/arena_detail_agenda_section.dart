import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';

import '../../../../../core/formatting/app_currency_format.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../domain/arena_detail_agenda_logic.dart';
import 'arena_detail_agenda_controls.dart';
import 'arena_detail_agenda_time_alert.dart';

/// Agenda da aba Reservar, no desenho do canvas: dias, esportes, "Horários
/// livres" com a duração e a grade de horários. Tocar num horário livre o
/// escolhe (a barra de baixo passa a reservá-lo); tocar num lotado mostra o
/// "Avise-me se abrir vaga às HH:MM" sob a grade; tocar de novo desfaz.
class ArenaDetailAgendaSection extends StatelessWidget {
  const ArenaDetailAgendaSection({
    super.key,
    required this.view,
    required this.stripStart,
    required this.stripDays,
    required this.selectedDay,
    required this.today,
    required this.selectedStart,
    required this.onDaySelected,
    required this.onSportSelected,
    required this.onDurationSelected,
    required this.onTimeTapped,
    this.nextOpenDay,
    this.notifyActive = false,
    this.notifyLoading = false,
    this.onNotifyToggle,
    this.watchedStart,
    this.alertedStarts = const {},
    this.timeNotifyLoading = false,
    this.onTimeNotifyToggle,
    this.horizontalPadding = 20,
  });

  /// `null` enquanto os horários carregam.
  final AgendaView? view;
  final DateTime stripStart;
  final int stripDays;
  final DateTime selectedDay;
  final DateTime today;
  final String? selectedStart;
  final ValueChanged<DateTime> onDaySelected;
  final ValueChanged<String?> onSportSelected;
  final ValueChanged<int> onDurationSelected;
  final ValueChanged<AgendaTime> onTimeTapped;

  /// Próximo dia com vaga (dia lotado ou sem horário).
  final DateTime? nextOpenDay;
  final bool notifyActive;
  final bool notifyLoading;

  /// `null` esconde o "Avise-me" (dia sem horário, por exemplo).
  final VoidCallback? onNotifyToggle;

  /// Horário lotado que o atleta tocou (o do link "Avise-me … às HH:MM").
  final String? watchedStart;

  /// Horários lotados com aviso por horário ligado.
  final Set<String> alertedStarts;
  final bool timeNotifyLoading;

  /// `null` esconde o link do horário.
  final VoidCallback? onTimeNotifyToggle;
  final double horizontalPadding;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final view = this.view;
    final side = EdgeInsets.symmetric(horizontal: horizontalPadding);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ArenaDetailAgendaDays(
          startDay: stripStart,
          daysCount: stripDays,
          selectedDay: selectedDay,
          today: today,
          onSelect: onDaySelected,
          horizontalPadding: horizontalPadding,
        ),
        if (view != null && view.sportOptions.isNotEmpty) ...[
          const SizedBox(height: 12),
          ArenaDetailAgendaSportChips(
            options: view.sportOptions,
            selected: view.sport,
            onSelected: onSportSelected,
            horizontalPadding: horizontalPadding,
          ),
        ],
        const SizedBox(height: 14),
        Padding(
          padding: side,
          child: ArenaDetailAgendaFreeHeader(
            durations: view?.durations ?? const [],
            selectedMinutes: view?.durationMinutes ?? 0,
            onSelected: onDurationSelected,
          ),
        ),
        if (view?.isCapacity ?? false)
          Padding(
            padding: side.copyWith(top: 4),
            child: Text(
              'Você reserva o horário; a arena define a quadra.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceMuted,
                  ),
            ),
          ),
        const SizedBox(height: 12),
        Padding(padding: side, child: _body(context, view)),
      ],
    );
  }

  Widget _body(BuildContext context, AgendaView? view) {
    if (view == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: CircularProgressIndicator(
            color: AppColors.brand,
            strokeWidth: 2,
          ),
        ),
      );
    }
    final next = nextOpenDay;
    final goNext = next == null ? null : () => onDaySelected(next);
    switch (view.dayState) {
      case AgendaDayState.noSchedule:
        return _DayNotice(
          icon: Icons.event_busy_outlined,
          title: 'Sem horários neste dia',
          subtitle: 'A arena não abriu horários para reserva neste dia.',
          nextDay: next,
          onNextDay: goNext,
        );
      case AgendaDayState.full:
        return _DayNotice(
          icon: Icons.hourglass_empty_rounded,
          title: 'Este dia lotou',
          subtitle: 'Se alguém cancelar, avisamos você por notificação.',
          nextDay: next,
          onNextDay: goNext,
          notifyActive: notifyActive,
          notifyLoading: notifyLoading,
          onNotifyToggle: onNotifyToggle,
        );
      case AgendaDayState.open:
        final grid = _TimesGrid(
          times: view.times,
          selectedStart: selectedStart,
          watchedStart: watchedStart,
          alertedStarts: alertedStarts,
          onTimeTapped: onTimeTapped,
        );
        final watched = watchedStart;
        final toggle = onTimeNotifyToggle;
        if (watched == null || toggle == null) return grid;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            grid,
            const SizedBox(height: 8),
            ArenaDetailAgendaTimeAlertLink(
              startTime: watched,
              active: alertedStarts.contains(watched),
              loading: timeNotifyLoading,
              onTap: toggle,
            ),
          ],
        );
    }
  }
}

/// Horários do dia numa grade de 4 colunas, na ordem do dia.
class _TimesGrid extends StatelessWidget {
  const _TimesGrid({
    required this.times,
    required this.selectedStart,
    required this.watchedStart,
    required this.alertedStarts,
    required this.onTimeTapped,
  });

  static const int columns = 4;
  static const double gap = 8;

  final List<AgendaTime> times;
  final String? selectedStart;
  final String? watchedStart;
  final Set<String> alertedStarts;
  final ValueChanged<AgendaTime> onTimeTapped;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final t in times)
              SizedBox(
                width: width,
                child: _TimeChip(
                  time: t,
                  selected:
                      t.startTime == (t.isFull ? watchedStart : selectedStart),
                  alerted: t.isFull && alertedStarts.contains(t.startTime),
                  onTap: () => onTimeTapped(t),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Um horário da grade. Livre: cartão com o preço (laranja quando
/// escolhido). Lotado: borda tracejada (laranja quando tocado) e um sino
/// quando já tem aviso.
class _TimeChip extends StatelessWidget {
  const _TimeChip({
    required this.time,
    required this.selected,
    required this.alerted,
    required this.onTap,
  });

  static const double height = 56;
  static const double radius = 14;

  static const double bellSize = 11;

  final AgendaTime time;

  /// Livre: o escolhido para reservar. Lotado: o do link de aviso.
  final bool selected;
  final bool alerted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final full = time.isFull;
    final price = time.priceReais;
    final subtitle =
        full ? 'Lotado' : (price == null ? 'Livre' : formatBRLWhole(price));
    final ink = full
        ? colors.onSurfaceMuted
        : (selected ? AppColors.black : colors.onSurface);
    final subtitleText = Text(
      subtitle,
      maxLines: 1,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: ink,
      ),
    );

    final content = SizedBox(
      height: height,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                time.startTime,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: ink,
                  decoration: full ? TextDecoration.lineThrough : null,
                  decorationColor: ink,
                ),
              ),
              const SizedBox(height: 2),
              Opacity(
                opacity: full ? 1 : 0.85,
                child: alerted
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.notifications_active_rounded,
                            size: bellSize,
                            color: colors.brandText,
                          ),
                          const SizedBox(width: 3),
                          subtitleText,
                        ],
                      )
                    : subtitleText,
              ),
            ],
          ),
        ),
      ),
    );

    return Semantics(
      button: true,
      selected: selected,
      label: [
        time.startTime,
        subtitle,
        if (alerted) 'aviso ativado',
      ].join(', '),
      excludeSemantics: true,
      child: full
          ? CustomPaint(
              painter: _DashedRRectPainter(
                color: selected
                    ? AppColors.brand
                    : colors.outline.withValues(alpha: 0.6),
                radius: radius,
                strokeWidth: selected ? 1.5 : 1,
              ),
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onTap: onTap,
                  borderRadius: BorderRadius.circular(radius),
                  child: content,
                ),
              ),
            )
          : Material(
              color: selected ? AppColors.brand : colors.surfaceCard,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(radius),
                side: selected
                    ? BorderSide.none
                    : BorderSide(color: colors.outline.withValues(alpha: 0.4)),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(onTap: onTap, child: content),
            ),
    );
  }
}

/// Borda tracejada do horário lotado.
class _DashedRRectPainter extends CustomPainter {
  const _DashedRRectPainter({
    required this.color,
    required this.radius,
    this.strokeWidth = 1,
  });

  static const double dash = 4;
  static const double space = 3;

  final Color color;
  final double radius;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    final rect = (Offset.zero & size).deflate(strokeWidth / 2);
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = (distance + dash).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance += dash + space;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRRectPainter old) =>
      old.color != color ||
      old.radius != radius ||
      old.strokeWidth != strokeWidth;
}

/// Dia lotado ou sem horário: explica, oferece o próximo dia com vaga e, no
/// lotado, o "Avise-me".
class _DayNotice extends StatelessWidget {
  const _DayNotice({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.nextDay,
    this.onNextDay,
    this.notifyActive = false,
    this.notifyLoading = false,
    this.onNotifyToggle,
  });

  static final _dayFmt = DateFormat('EEE, d', 'pt_BR');

  final IconData icon;
  final String title;
  final String subtitle;
  final DateTime? nextDay;
  final VoidCallback? onNextDay;
  final bool notifyActive;
  final bool notifyLoading;
  final VoidCallback? onNotifyToggle;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final theme = Theme.of(context);
    final next = nextDay;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.outline.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 20, color: colors.onSurfaceMuted),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceMuted,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (onNotifyToggle != null || next != null) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (onNotifyToggle != null)
                  FilledButton.tonalIcon(
                    onPressed: notifyLoading ? null : onNotifyToggle,
                    icon: notifyLoading
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            notifyActive
                                ? Icons.notifications_active_rounded
                                : Icons.notifications_none_rounded,
                            size: 18,
                          ),
                    label: Text(
                      notifyActive ? 'Aviso ativado' : 'Avise-me se abrir vaga',
                    ),
                  ),
                if (next != null && onNextDay != null)
                  OutlinedButton(
                    onPressed: onNextDay,
                    child: Text(
                      'Ver ${_dayFmt.format(next).replaceAll('.', '')}',
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
