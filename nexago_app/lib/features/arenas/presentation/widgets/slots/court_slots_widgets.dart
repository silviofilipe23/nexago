import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../domain/court_slots_logic.dart';
import '../dashed_rrect_painter.dart';
import 'capacity_slots_widgets.dart';

/// Peças da tela "Reservar horário" com escolha de quadra, no desenho do
/// canvas Q2: a grade de horários (quantas quadras livres em cada um) e a
/// linha de cada quadra no horário escolhido.

/// Horários do dia em quatro colunas: "2 quadras", "1 quadra" (em destaque),
/// "mín. 2h" (horário de pico) ou "Lotado". Qualquer um pode ficar em foco:
/// o livre para reservar, o lotado para entrar na fila de uma quadra.
class CourtTimesGrid extends StatelessWidget {
  const CourtTimesGrid({
    super.key,
    required this.times,
    required this.selectedStart,
    required this.onTimeTapped,
  });

  final List<CourtTime> times;
  final String? selectedStart;
  final ValueChanged<CourtTime> onTimeTapped;

  @override
  Widget build(BuildContext context) {
    const columns = CapacityTimesGrid.columns;
    const gap = CapacityTimesGrid.gap;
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
                child: SlotTimeChip(
                  key: Key('court-time-${t.startTime}'),
                  startTime: t.startTime,
                  subtitle: courtTimeChipSubtitle(t),
                  full: t.isFull,
                  selected: t.startTime == selectedStart,
                  highlighted: t.isLastCourt || t.peakMinMinutes != null,
                  onTap: () => onTimeTapped(t),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Uma quadra no horário escolhido.
///
/// Livre: cartão com o seletor, "livre até HH:MM" e o preço; toca para
/// escolher. Horário de pico: o mínimo e o atalho para a duração que libera.
/// Ocupada: tracejada, com "Lista de espera" (ou "Você está na fila").
class CourtSlotRow extends StatelessWidget {
  const CourtSlotRow({
    super.key,
    required this.row,
    required this.subtitle,
    this.selected = false,
    this.priceLabel,
    this.onSelect,
    this.minimumActionLabel,
    this.onSeeMinimum,
    this.onWaitlist = false,
    this.joiningWaitlist = false,
    this.onJoinWaitlist,
  });

  static const double minHeight = 64;
  static const double radius = 14;

  final CourtTimeRow row;
  final String subtitle;

  /// Quadra escolhida (só entre as livres).
  final bool selected;
  final String? priceLabel;
  final VoidCallback? onSelect;

  /// Atalho do horário de pico: "Ver 2h".
  final String? minimumActionLabel;
  final VoidCallback? onSeeMinimum;

  /// O atleta já está na fila deste horário nesta quadra.
  final bool onWaitlist;
  final bool joiningWaitlist;
  final VoidCallback? onJoinWaitlist;

  @override
  Widget build(BuildContext context) {
    return switch (row.state) {
      CourtTimeState.free => _free(context),
      CourtTimeState.peakMinimum => _peak(context),
      CourtTimeState.occupied => _occupied(context),
    };
  }

  Widget _free(BuildContext context) {
    final colors = context.themeColors;
    final price = priceLabel;
    return Semantics(
      button: true,
      selected: selected,
      label: [row.court.name, subtitle, if (price != null) price].join(', '),
      excludeSemantics: true,
      child: Material(
        color: colors.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: selected
              ? const BorderSide(color: AppColors.brand, width: 1.5)
              : BorderSide(color: colors.outline.withValues(alpha: 0.4)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onSelect,
          child: _RowBody(
            leading: Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 22,
              color: selected ? colors.brandText : colors.onSurfaceMuted,
            ),
            name: row.court.name,
            nameColor: colors.onSurface,
            subtitle: subtitle,
            subtitleColor: colors.onSurfaceMuted,
            trailing: price == null
                ? null
                : Text(
                    price,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: colors.onSurface,
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _peak(BuildContext context) {
    final colors = context.themeColors;
    final action = minimumActionLabel;
    return Material(
      color: colors.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: BorderSide(color: colors.outline.withValues(alpha: 0.4)),
      ),
      child: _RowBody(
        name: row.court.name,
        nameColor: colors.onSurface,
        subtitle: subtitle,
        subtitleColor: colors.pending,
        trailing: action == null || onSeeMinimum == null
            ? null
            : _RowAction(label: action, onPressed: onSeeMinimum),
      ),
    );
  }

  Widget _occupied(BuildContext context) {
    final colors = context.themeColors;
    return CustomPaint(
      painter: DashedRRectPainter(
        color: colors.outline.withValues(alpha: 0.6),
        radius: radius,
      ),
      child: _RowBody(
        name: row.court.name,
        nameColor: colors.onSurfaceMuted,
        subtitle: subtitle,
        subtitleColor: colors.onSurfaceMuted,
        trailing: _waitlistTrailing(context),
      ),
    );
  }

  Widget? _waitlistTrailing(BuildContext context) {
    final colors = context.themeColors;
    if (onWaitlist) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.check_circle_rounded, size: 16, color: colors.win),
          const SizedBox(width: 4),
          Text(
            'Você está na fila',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: colors.win,
            ),
          ),
        ],
      );
    }
    if (!row.canJoinWaitlist || onJoinWaitlist == null) return null;
    if (joiningWaitlist) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 12),
        child: SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    return _RowAction(label: 'Lista de espera', onPressed: onJoinWaitlist);
  }
}

class _RowBody extends StatelessWidget {
  const _RowBody({
    required this.name,
    required this.nameColor,
    required this.subtitle,
    required this.subtitleColor,
    this.leading,
    this.trailing,
  });

  final Widget? leading;
  final String name;
  final Color nameColor;
  final String subtitle;
  final Color subtitleColor;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final leading = this.leading;
    final trailing = this.trailing;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: CourtSlotRow.minHeight),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            if (leading != null) ...[leading, const SizedBox(width: 12)],
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: nameColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.3,
                      color: subtitleColor,
                    ),
                  ),
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 8), trailing],
          ],
        ),
      ),
    );
  }
}

/// Ação de texto no fim da linha, com área de toque de 44.
class _RowAction extends StatelessWidget {
  const _RowAction({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: context.themeColors.brandText,
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
      ),
      child: Text(label),
    );
  }
}
