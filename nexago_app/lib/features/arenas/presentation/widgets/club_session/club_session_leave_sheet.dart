import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/arena_club_session.dart';
import '../../../domain/club_session_leave.dart';
import '../../../domain/club_session_schedule.dart';
import 'club_session_clock.dart';
import 'club_session_glass.dart';
import 'club_session_palette.dart';
import 'club_session_sheet_surface.dart';
import 'club_session_token.dart';

/// Confirmação de "Sair da lista". Devolve `true` quando a pessoa confirma.
Future<bool> showClubSessionLeaveSheet(
  BuildContext context, {
  required ArenaClubSession session,
  required ClubParticipant? me,
  required DateTime Function() clock,
}) async {
  final confirmed = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    elevation: 0,
    barrierColor: const Color(0x9E000000),
    constraints: const BoxConstraints(maxWidth: 560),
    sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
        ? AnimationStyle.noAnimation
        : null,
    builder: (_) =>
        ClubSessionLeaveSheet(session: session, me: me, clock: clock),
  );
  return confirmed ?? false;
}

class ClubSessionLeaveSheet extends StatelessWidget {
  const ClubSessionLeaveSheet({
    super.key,
    required this.session,
    required this.me,
    required this.clock,
  });

  final ArenaClubSession session;
  final ClubParticipant? me;
  final DateTime Function() clock;

  @override
  Widget build(BuildContext context) {
    final palette = ClubSessionPalette.of(context);
    return CustomPaint(
      painter: ClubSessionSheetPainter(
        top: palette.leaveTop,
        bottom: palette.leaveBottom,
        edge: palette.leaveEdge,
        fadeHeight: 120,
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.xl,
          10,
          AppSpacing.xl,
          MediaQuery.paddingOf(context).bottom + AppSpacing.sm,
        ),
        // A regra vale para agora: se o prazo vence com a folha aberta, o texto
        // e o botão mudam na hora.
        child: ClubSessionClock(
          session: session,
          clock: clock,
          builder: (context, now) => _content(context, palette, now),
        ),
      ),
    );
  }

  Widget _content(
    BuildContext context,
    ClubSessionPalette palette,
    DateTime now,
  ) {
    final decision = clubLeaveDecision(session: session, me: me, now: now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Center(
          child: Container(
            width: 38,
            height: 5,
            decoration: BoxDecoration(
              color: palette.handle,
              borderRadius: AppRadii.pillAll,
            ),
          ),
        ),
        const SizedBox(height: 22),
        Semantics(
          header: true,
          child: Text(
            'Sair da lista?',
            style: AppTypography.soraRegular(
              fontSize: 25,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.9,
              height: 31 / 25,
              color: palette.ink,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          decision.message,
          style: AppTypography.soraRegular(
            fontSize: 15,
            fontWeight: FontWeight.w400,
            letterSpacing: -0.1,
            height: 23 / 15,
            color: palette.softInk,
          ),
        ),
        if (decision.refundDeadline case final deadline?) ...[
          const SizedBox(height: 18),
          _RefundDeadline(deadline: deadline, now: now),
        ],
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: _SheetButton(
                label: 'Voltar',
                fill: palette.leaveBack,
                ink: palette.ink,
                onTap: () => Navigator.pop(context, false),
              ),
            ),
            if (decision.canLeave) ...[
              const SizedBox(width: 10),
              Expanded(
                child: _SheetButton(
                  label: 'Sair da lista',
                  fill: palette.dangerFill,
                  ink: palette.onDanger,
                  onTap: () => Navigator.pop(context, true),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

/// "até hoje às 16:00 · faltam 1h20", cavado na folha.
class _RefundDeadline extends StatelessWidget {
  const _RefundDeadline({required this.deadline, required this.now});

  final DateTime deadline;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final palette = ClubSessionPalette.of(context);
    final left = deadline.difference(now);
    final caption = AppTypography.soraRegular(
      fontSize: 12,
      fontWeight: FontWeight.w400,
      height: 16 / 12,
      color: palette.muted,
    );
    return CustomPaint(
      painter: ClubSessionSunkenPainter(
        fill: palette.leaveInset,
        shade: palette.wellShade,
        rim: palette.wellRim,
        radius: 22,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Sai com estorno', style: caption),
                  Text(
                    'até ${clubDeadlineLabel(deadline, now: now)}',
                    style: AppTypography.soraRegular(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                      height: 21 / 16,
                      color: palette.ink,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(clubRemainingVerb(left), style: caption),
                Text(
                  clubRemainingLabel(left),
                  style: AppTypography.mono(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.8,
                    height: 21 / 18,
                    color: palette.ink,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetButton extends StatelessWidget {
  const _SheetButton({
    required this.label,
    required this.fill,
    required this.ink,
    required this.onTap,
  });

  final String label;
  final Color fill;
  final Color ink;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ClubSessionPressable(
        semanticLabel: label,
        onTap: onTap,
        child: CustomPaint(
          foregroundPainter: ClubSessionRimPainter(
            isLight: !ClubSessionPalette.of(context).isDark,
            strength: 0.5,
          ),
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: fill,
              borderRadius: AppRadii.pillAll,
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: AppTypography.soraRegular(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                  color: ink,
                ),
              ),
            ),
          ),
        ),
      );
}
