import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/club_session_board.dart';
import 'club_session_board_layout.dart';
import 'club_session_palette.dart';
import 'club_session_slot_pulse.dart';
import 'club_session_token.dart';

/// Uma vaga desenhada: número, poço, o que está nele e o rótulo.
class ClubSessionSlotView extends StatelessWidget {
  const ClubSessionSlotView({
    super.key,
    required this.slot,
    required this.isBoardFull,
    required this.showsTakenLabel,
    this.tokenBuilder,
  });

  static const double _auraSize = 144;
  static const double _well = ClubBoardLayout.wellSize;

  final ClubSlot slot;

  /// Lista cheia: as fichas crescem e tampam os poços.
  final bool isBoardFull;

  /// Falso enquanto a lista de nomes carrega: "Ocupada" 16 vezes seria ruído.
  final bool showsTakenLabel;

  /// Envolve só a ficha, para a queda não mexer no rótulo nem no poço.
  final Widget Function(Widget token)? tokenBuilder;

  @override
  Widget build(BuildContext context) {
    final palette = ClubSessionPalette.of(context);
    final aura = slot.isMineConfirmed
        ? AppColors.win.withValues(alpha: 0.26)
        : slot.isMine
            ? AppColors.pending.withValues(alpha: 0.2)
            : slot.isNext
                ? AppColors.brand.withValues(alpha: 0.24)
                : null;
    final numberColor = slot.isMineConfirmed
        ? palette.win
        : slot.isMine
            ? palette.pending
            : slot.isNext
                ? palette.brandText
                : palette.slotNumber;

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.topCenter,
      children: [
        if (aura != null)
          Positioned(
            top: ClubBoardLayout.wellTop + (_well - _auraSize) / 2,
            width: _auraSize,
            height: _auraSize,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  colors: [aura, aura.withValues(alpha: 0)],
                  stops: const [0, 0.94],
                ),
              ),
            ),
          ),
        Positioned(
          left: 0,
          top: -2,
          child: Text(
            '${slot.number}',
            textScaler: TextScaler.noScaling,
            style: AppTypography.mono(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.2,
              height: 1.3,
              color: numberColor,
            ),
          ),
        ),
        Positioned(
          top: ClubBoardLayout.wellTop,
          width: _well,
          height: _well,
          child: Transform.scale(
            scale: slot.isMineConfirmed ? 1.07 : 1,
            child: CustomPaint(
              painter: ClubSessionSunkenPainter(
                fill: palette.well,
                shade: palette.wellShade,
                rim: palette.wellRim,
              ),
              child: _content(context, palette),
            ),
          ),
        ),
        Positioned(
          left: -4,
          right: -4,
          top: ClubBoardLayout.labelTop,
          child: _label(palette),
        ),
      ],
    );
  }

  Widget _content(BuildContext context, ClubSessionPalette palette) {
    return switch (slot.kind) {
      ClubSlotKind.confirmed => _seat(
          context,
          Stack(
            clipBehavior: Clip.none,
            fit: StackFit.expand,
            children: [
              _token(context),
              if (slot.isMine) ...[
                const _MyRing(),
                const _CornerBadge(
                  icon: Icons.check_rounded,
                  fill: AppColors.win,
                  ink: ClubSessionPalette.onWin,
                ),
              ],
            ],
          ),
        ),
      ClubSlotKind.taken => const Padding(
          padding: EdgeInsets.all(4),
          child: ClubSessionTakenToken(),
        ),
      ClubSlotKind.pending when slot.isMine => Stack(
          clipBehavior: Clip.none,
          fit: StackFit.expand,
          children: [
            Padding(
              padding: const EdgeInsets.all(3),
              child: CustomPaint(
                painter: ClubSessionDashedRingPainter(color: palette.pending),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(9),
              child: ClubSessionToken(
                participant: slot.participant!,
                isMine: true,
              ),
            ),
            const _CornerBadge(
              icon: Icons.schedule_rounded,
              fill: AppColors.pending,
              ink: ClubSessionPalette.onPending,
            ),
          ],
        ),
      ClubSlotKind.pending => Padding(
          padding: const EdgeInsets.all(4),
          child: CustomPaint(
            painter: ClubSessionDashedRingPainter(
              color: palette.pending,
              fill: AppColors.pending.withValues(alpha: 0.1),
            ),
            child: Center(
              child: Icon(
                Icons.schedule_rounded,
                size: 25,
                color: palette.pending,
              ),
            ),
          ),
        ),
      ClubSlotKind.free when slot.isNext => const _NextSeat(),
      ClubSlotKind.free =>
        Icon(Icons.add_rounded, size: 24, color: palette.wellMark),
      ClubSlotKind.closed => const SizedBox.shrink(),
    };
  }

  /// A queda e a saída movem a ficha inteira, com anel e check.
  Widget _seat(BuildContext context, Widget token) =>
      tokenBuilder?.call(token) ?? token;

  Widget _token(BuildContext context) => AnimatedPadding(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : AppMotion.slow,
        curve: AppMotion.curve,
        padding: EdgeInsets.all(isBoardFull && !slot.isMine
            ? 0
            : slot.isMine
                ? 3
                : 4),
        child: ClubSessionToken(
          participant: slot.participant!,
          isMine: slot.isMine,
        ),
      );

  Widget _label(ClubSessionPalette palette) {
    if (slot.kind == ClubSlotKind.taken && !showsTakenLabel) {
      return const SizedBox.shrink();
    }
    final isPending = slot.kind == ClubSlotKind.pending;
    final (Color color, FontWeight weight) = switch (slot.kind) {
      ClubSlotKind.confirmed when slot.isMine => (palette.win, FontWeight.w700),
      ClubSlotKind.confirmed => (palette.slotLabel, FontWeight.w600),
      ClubSlotKind.pending => (
          palette.pending,
          slot.isMine ? FontWeight.w800 : FontWeight.w600,
        ),
      ClubSlotKind.free when slot.isNext => (
          palette.brandText,
          FontWeight.w700,
        ),
      _ => (palette.freeLabel, FontWeight.w400),
    };
    final text = Text(
      slot.label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: AppTypography.soraRegular(
        fontSize: isPending ? 11 : 13,
        fontWeight: weight,
        letterSpacing: -0.25,
        height: 17 / (isPending ? 11 : 13),
        color: color,
      ),
    );
    // Rótulo fixo encolhe para caber; nome de gente ganha reticências.
    return slot.kind == ClubSlotKind.confirmed && !slot.isMine
        ? text
        : FittedBox(fit: BoxFit.scaleDown, child: text);
  }
}

class _MyRing extends StatelessWidget {
  const _MyRing();

  @override
  Widget build(BuildContext context) => Positioned(
        left: -1,
        right: -1,
        top: -1,
        bottom: -1,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.win, width: 2.5),
          ),
        ),
      );
}

/// Disco no canto da ficha, recortado da folha.
class _CornerBadge extends StatelessWidget {
  const _CornerBadge({
    required this.icon,
    required this.fill,
    required this.ink,
  });

  static const double _size = 24;
  static const double _gap = 3;

  final IconData icon;
  final Color fill;
  final Color ink;

  @override
  Widget build(BuildContext context) => Positioned(
        right: -4 - _gap,
        bottom: -2 - _gap,
        width: _size + 2 * _gap,
        height: _size + 2 * _gap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: ClubSessionPalette.of(context).badgeGap,
          ),
          child: Padding(
            padding: const EdgeInsets.all(_gap),
            child: DecoratedBox(
              decoration: BoxDecoration(shape: BoxShape.circle, color: fill),
              child: Icon(icon, size: 17, color: ink),
            ),
          ),
        ),
      );
}

/// "Sua vaga": o poço aceso, com o anel que pulsa em volta.
class _NextSeat extends StatelessWidget {
  const _NextSeat();

  @override
  Widget build(BuildContext context) {
    final palette = ClubSessionPalette.of(context);
    return Padding(
      padding: const EdgeInsets.all(2),
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.expand,
        children: [
          const ClubSessionSlotPulse(),
          DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.brand, width: 2),
              gradient: const RadialGradient(
                center: Alignment(0, -0.4),
                colors: [Color(0x6BFF8640), Color(0x24FF6A1A)],
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.brand
                      .withValues(alpha: palette.isDark ? 0.5 : 0.35),
                  blurRadius: 22,
                  spreadRadius: -2,
                  blurStyle: BlurStyle.outer,
                ),
              ],
            ),
            child: Icon(
              Icons.add_rounded,
              size: 32,
              color: palette.isDark
                  ? const Color(0xFFFF9A5C)
                  : palette.brandText,
            ),
          ),
        ],
      ),
    );
  }
}
