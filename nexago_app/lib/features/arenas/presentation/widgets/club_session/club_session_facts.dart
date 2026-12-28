import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/arena_club_session.dart';
import '../../../domain/club_session_schedule.dart';
import '../../../domain/club_sessions_discovery_logic.dart';
import 'club_session_clock.dart';
import 'club_session_glass.dart';
import 'club_session_palette.dart';

/// O que decide se eu entro, sobre a capa: quando, quanto falta, quadras e até
/// que hora dá para sair com estorno.
class ClubSessionFacts extends StatelessWidget {
  const ClubSessionFacts({
    super.key,
    required this.session,
    required this.clock,
  });

  final ArenaClubSession session;
  final DateTime Function() clock;

  @override
  Widget build(BuildContext context) => ClubSessionClock(
        session: session,
        clock: clock,
        builder: (context, now) {
          final countdown = clubSessionCountdown(session, now: now);
          final refund = clubRefundLabel(session, now: now);
          final courts = clubSessionCourtsLabel(session);
          final small = AppTypography.soraRegular(
            fontSize: 13,
            fontWeight: FontWeight.w400,
            height: 18 / 13,
            color: ClubSessionStageColors.softInk,
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: AppSpacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    clubDiscoveryWhenLabel(session, now: now),
                    style: AppTypography.soraRegular(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                      height: 24 / 18,
                      color: ClubSessionStageColors.ink,
                    ),
                  ),
                  if (countdown != null) _TimePill(label: countdown),
                ],
              ),
              if (courts != null || refund != null) ...[
                const SizedBox(height: 5),
                Text.rich(
                  TextSpan(
                    style: small,
                    children: [
                      if (courts != null) TextSpan(text: courts),
                      if (courts != null && refund != null)
                        const TextSpan(text: ' · '),
                      if (refund != null) ...clubTimeSpans(refund, _strong),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      );

  static final _strong = AppTypography.mono(
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
    color: ClubSessionStageColors.ink,
  );
}

/// O texto e o dado em destaque numa linha só.
List<InlineSpan> clubTimeSpans(ClubTimeLabel label, TextStyle strong) => [
      TextSpan(text: label.lead),
      if (label.value case final value?) ...[
        const TextSpan(text: ' '),
        TextSpan(text: value, style: strong),
      ],
    ];

class _TimePill extends StatelessWidget {
  const _TimePill({required this.label});

  final ClubTimeLabel label;

  // Rola junto com a capa, então é vidro sem desfoque: fundo translúcido e fio
  // de luz.
  @override
  Widget build(BuildContext context) => CustomPaint(
        foregroundPainter: const ClubSessionRimPainter(),
        child: Container(
          constraints: const BoxConstraints(minHeight: 28),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
          decoration: const BoxDecoration(
            borderRadius: AppRadii.pillAll,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xB3302A29), Color(0x9914100F)],
            ),
          ),
          child: Text.rich(
            TextSpan(
              children: clubTimeSpans(
                label,
                AppTypography.mono(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                  color: ClubSessionStageColors.ink,
                ),
              ),
            ),
            style: AppTypography.soraRegular(
              fontSize: 12,
              fontWeight: FontWeight.w400,
              height: 16 / 12,
              color: const Color(0xFFEDE8E5),
            ),
          ),
        ),
      );
}
