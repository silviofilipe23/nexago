import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';

/// Topo da Agenda: o título, a data de hoje e o que não é compromisso
/// (listas de espera e notificações).
class AgendaPassHeader extends StatelessWidget {
  const AgendaPassHeader({
    super.key,
    required this.today,
    required this.unreadNotificationCount,
    required this.onNotificationsTap,
    this.waitlistActiveCount = 0,
    this.waitlistHasOffer = false,
    this.onWaitlistTap,
  });

  final DateTime today;
  final int unreadNotificationCount;
  final VoidCallback onNotificationsTap;

  /// Filas de espera em que o atleta está; zero esconde a ampulheta.
  final int waitlistActiveCount;

  /// Vaga liberada numa fila: a ampulheta fica verde.
  final bool waitlistHasOffer;
  final VoidCallback? onWaitlistTap;

  static final _date = DateFormat("EEE, d 'de' MMM", 'pt_BR');

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final onWaitlist = onWaitlistTap;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 8, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    'Agenda',
                    style: AppTypography.soraRegular(
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                      color: colors.onSurface,
                      letterSpacing: -1.2,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    _date.format(today).replaceAll('.', ''),
                    style: AppTypography.soraRegular(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: colors.onSurfaceMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (onWaitlist != null && waitlistActiveCount > 0)
            _Badged(
              dotColor: waitlistHasOffer ? colors.win : AppColors.brand,
              child: IconButton(
                key: const ValueKey('agenda-waitlist-button'),
                tooltip: waitlistHasOffer
                    ? 'Listas de espera · vaga liberada'
                    : 'Listas de espera',
                onPressed: onWaitlist,
                color: waitlistHasOffer ? colors.win : colors.onSurface,
                icon: const Icon(Icons.hourglass_top_rounded, size: 24),
              ),
            ),
          _Badged(
            dotColor: unreadNotificationCount > 0 ? colors.live : null,
            child: IconButton(
              tooltip: unreadNotificationCount > 0
                  ? 'Notificações · $unreadNotificationCount não lidas'
                  : 'Notificações',
              onPressed: onNotificationsTap,
              color: colors.onSurface,
              icon: const Icon(Icons.notifications_none_rounded, size: 26),
            ),
          ),
        ],
      ),
    );
  }
}

/// Bolinha de aviso no canto do botão.
class _Badged extends StatelessWidget {
  const _Badged({required this.child, required this.dotColor});

  final Widget child;
  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    final dot = dotColor;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        if (dot != null)
          Positioned(
            right: 9,
            top: 9,
            child: IgnorePointer(
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: dot,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: context.themeColors.canvas,
                    width: 1.5,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
