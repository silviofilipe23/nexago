import 'package:flutter/material.dart';

import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/arena_club_session.dart';
import '../../../domain/arena_detail_play_logic.dart';
import '../../../domain/club_sessions_discovery_logic.dart';
import 'club_session_palette.dart';
import 'club_session_rolling_number.dart';

/// "Quem vai", as vagas que restam, os selos de estado e a contagem grande.
class ClubSessionListHead extends StatelessWidget {
  const ClubSessionListHead({
    super.key,
    required this.session,
    required this.confirmed,
    required this.isInList,
  });

  final ArenaClubSession session;
  final int confirmed;
  final bool isInList;

  @override
  Widget build(BuildContext context) {
    final palette = ClubSessionPalette.of(context);
    final isFull = session.isFull;
    // Cancelada ou encerrada, ninguém mais entra: vaga sobrando só confunde.
    final isOpen = session.isScheduled && !session.isCanceled;
    final spots = clubSessionSpotsLabel(session);
    final countStyle = AppTypography.mono(
      fontSize: 50,
      fontWeight: FontWeight.w800,
      letterSpacing: -3,
      height: 54 / 50,
      color: palette.ink,
    );
    return Semantics(
      container: true,
      header: true,
      label: 'Quem vai, $confirmed de ${session.capacity}'
          '${isOpen ? '. $spots' : ''}'
          '${isInList ? '. Você está na lista' : ''}',
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Quem vai',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.soraRegular(
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.8,
                    height: 28 / 23,
                    color: palette.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (isOpen && isFull)
                      _Badge(
                        icon: Icons.apps_rounded,
                        label: spots,
                        fill: palette.dangerFill,
                        ink: palette.onDanger,
                      )
                    else if (isOpen)
                      _SpotsLeft(session: session),
                    if (isInList)
                      const _Badge(
                        icon: Icons.check_rounded,
                        label: 'Na lista',
                        fill: ClubSessionPalette.inBadge,
                        ink: ClubSessionPalette.onInBadge,
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          // Número de placar: já é enorme e não cresce com a fonte do sistema.
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              ClubSessionRollingNumber(
                value: confirmed,
                height: 54,
                textScaler: TextScaler.noScaling,
                style: countStyle,
              ),
              const SizedBox(width: 3),
              Text(
                '/${session.capacity}',
                textScaler: TextScaler.noScaling,
                style: AppTypography.mono(
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1,
                  color: isFull ? palette.ink : palette.slotNumber,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// "4 vagas", com o número rolando. Laranja quando estão acabando e ainda dá
/// para entrar.
class _SpotsLeft extends StatelessWidget {
  const _SpotsLeft({required this.session});

  static const double _line = 20;

  final ArenaClubSession session;

  @override
  Widget build(BuildContext context) {
    final palette = ClubSessionPalette.of(context);
    final style = AppTypography.mono(
      fontSize: 14,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.2,
      height: _line / 14,
      color: session.isScheduled && clubSessionHasFewSpots(session)
          ? palette.brandText
          : palette.softInk,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClubSessionRollingNumber(
            value: session.spotsLeft,
            height: MediaQuery.textScalerOf(context).scale(_line),
            style: style,
          ),
          const SizedBox(width: 6),
          Text(session.spotsLeft == 1 ? 'vaga' : 'vagas', style: style),
        ],
      ),
    );
  }
}

/// Selo de estado: ícone e texto, para não depender só da cor.
class _Badge extends StatelessWidget {
  const _Badge({
    required this.icon,
    required this.label,
    required this.fill,
    required this.ink,
  });

  final IconData icon;
  final String label;
  final Color fill;
  final Color ink;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : AppMotion.slow,
        curve: AppMotion.curve,
        builder: (_, t, child) => Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 10 * (1 - t)),
            child: child,
          ),
        ),
        child: DecoratedBox(
          decoration:
              BoxDecoration(color: fill, borderRadius: AppRadii.pillAll),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(7, 4, 10, 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 15, color: ink),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: AppTypography.soraRegular(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    height: 16 / 12,
                    color: ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}
