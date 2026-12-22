import 'package:flutter/material.dart';

import 'package:nexago_app/core/theme/app_borders.dart';
import 'package:nexago_app/core/theme/app_radii.dart';
import 'package:nexago_app/core/theme/app_spacing.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/core/ui/nexa_card.dart';
import 'package:nexago_app/features/arenas/domain/my_booking_item.dart';

import '../../../domain/athlete_home_now_logic.dart';

const _cardPadding = EdgeInsets.fromLTRB(14, 14, 12, 14);
const double _leadingWidth = 54;
const double _leadingMinHeight = 60;
const double _leadingGap = 14;

/// Próxima reserva do atleta; sem [booking], o convite para reservar.
class AthleteProfileNextBookingCard extends StatelessWidget {
  const AthleteProfileNextBookingCard({
    super.key,
    required this.booking,
    required this.readOnly,
    required this.onTap,
  });

  final MyBookingItem? booking;
  final bool readOnly;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final booking = this.booking;
    if (booking != null) {
      return _CardShell(
        onTap: onTap,
        leading: _DateContent(date: _DateBlock.parse(booking.dateRaw)),
        body: _BookingBody(booking: booking),
      );
    }
    // Em leitura o vazio é só informativo: sem convite e sem toque.
    return _CardShell(
      onTap: readOnly ? null : onTap,
      leading: Icon(
        Icons.calendar_today_outlined,
        size: 22,
        color: context.themeColors.onSurface,
      ),
      body: _EmptyBody(showAction: !readOnly),
    );
  }
}

class _CardShell extends StatelessWidget {
  const _CardShell({
    required this.leading,
    required this.body,
    required this.onTap,
  });

  final Widget leading;
  final Widget body;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Semantics(
      button: onTap != null,
      child: NexaCard(
        onTap: onTap,
        padding: _cardPadding,
        child: Row(
          children: [
            Container(
              constraints: const BoxConstraints(
                minWidth: _leadingWidth,
                maxWidth: _leadingWidth,
                minHeight: _leadingMinHeight,
              ),
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              decoration: BoxDecoration(
                color: colors.surfaceRaised,
                borderRadius: AppRadii.mdAll,
                border: AppBorders.base(colors),
              ),
              child: leading,
            ),
            const SizedBox(width: _leadingGap),
            Expanded(child: body),
            if (onTap != null) ...[
              const SizedBox(width: AppSpacing.sm),
              Icon(
                Icons.chevron_right_rounded,
                size: 22,
                color: colors.onSurfaceMuted,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DateContent extends StatelessWidget {
  const _DateContent({required this.date});

  final _DateBlock date;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          date.weekday,
          maxLines: 1,
          style: AppTypography.soraRegular(
            fontSize: 10,
            letterSpacing: 0.8,
            color: colors.brandText,
          ),
        ),
        Text(
          date.day,
          maxLines: 1,
          style: AppTypography.mono(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            height: 24 / 22,
            color: colors.onSurface,
          ),
        ),
        Text(
          date.month,
          maxLines: 1,
          style: AppTypography.soraRegular(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.8,
            color: colors.onSurfaceMuted,
          ),
        ),
      ],
    );
  }
}

class _BookingBody extends StatelessWidget {
  const _BookingBody({required this.booking});

  final MyBookingItem booking;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final court = booking.courtName?.trim() ?? '';
    final time = '${booking.startTime} – ${booking.endTime}';
    final amount = booking.amountReais;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Title(booking.arenaName),
        const SizedBox(height: 3),
        Text(
          // Horário primeiro: quem a reticência corta é a quadra.
          court.isEmpty ? time : '$time · $court',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _bodyStyle(colors),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _StatusLine(status: homeBookingHeroStatusOf(booking.rawStatus)),
            if (amount != null)
              Text(
                'R\$ ${amount.toStringAsFixed(0)}',
                style: AppTypography.mono(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: colors.onSurfaceMuted,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.status});

  final HomeBookingHeroStatus status;

  @override
  Widget build(BuildContext context) {
    final (icon, tone) = _look(context.themeColors);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: tone),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            homeBookingStatusLabel(status).toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: 11,
              letterSpacing: 0.6,
              color: tone,
            ),
          ),
        ),
      ],
    );
  }

  /// Mesmos tons do card da reserva na Início.
  (IconData, Color) _look(AppThemeColors colors) => switch (status) {
    HomeBookingHeroStatus.confirmed => (Icons.check_rounded, colors.win),
    HomeBookingHeroStatus.checkInOpen => (Icons.how_to_reg_rounded, colors.win),
    HomeBookingHeroStatus.payAtArena => (
      Icons.payments_outlined,
      colors.pending,
    ),
    HomeBookingHeroStatus.pendingPayment || HomeBookingHeroStatus.processing =>
      (Icons.schedule_rounded, colors.pending),
    HomeBookingHeroStatus.other => (
      Icons.event_available_outlined,
      colors.onSurfaceMuted,
    ),
  };
}

class _EmptyBody extends StatelessWidget {
  const _EmptyBody({required this.showAction});

  final bool showAction;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Title('Nenhuma reserva próxima'),
        const SizedBox(height: 3),
        Text(
          'Reserve uma quadra e ela aparece aqui.',
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: _bodyStyle(colors),
        ),
        if (showAction) ...[
          const SizedBox(height: 6),
          Text(
            'Reserve uma quadra agora',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: 13,
              color: colors.brandText,
            ),
          ),
        ],
      ],
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: AppTypography.soraRegular(
      fontSize: 15,
      fontWeight: FontWeight.w600,
      color: context.themeColors.onSurface,
    ),
  );
}

TextStyle _bodyStyle(AppThemeColors colors) => AppTypography.soraRegular(
  fontSize: 13,
  fontWeight: FontWeight.w400,
  color: colors.onSurfaceMuted,
);

class _DateBlock {
  const _DateBlock({
    required this.weekday,
    required this.day,
    required this.month,
  });

  factory _DateBlock.parse(String dateRaw) {
    final date = DateTime.tryParse(
      dateRaw.length >= 10 ? dateRaw.substring(0, 10) : dateRaw,
    );
    if (date == null) return _invalid;
    return _DateBlock(
      weekday: _weekdays[date.weekday % DateTime.daysPerWeek],
      day: date.day.toString().padLeft(2, '0'),
      month: _months[date.month - 1],
    );
  }

  static const _invalid = _DateBlock(weekday: '—', day: '?', month: '—');

  static const _weekdays = ['DOM', 'SEG', 'TER', 'QUA', 'QUI', 'SEX', 'SÁB'];
  static const _months = [
    'JAN',
    'FEV',
    'MAR',
    'ABR',
    'MAI',
    'JUN',
    'JUL',
    'AGO',
    'SET',
    'OUT',
    'NOV',
    'DEZ',
  ];

  final String weekday;
  final String day;
  final String month;
}
