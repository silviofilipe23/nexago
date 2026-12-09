import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/routes.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../application/schedule_plans_providers.dart';
import 'schedule_plan_ui.dart';

/// Entrada "Meu plano de horário" na agenda: aparece com assinatura viva ou
/// vaga oferecida pela lista de espera.
class MySchedulePlansAgendaTile extends ConsumerWidget {
  const MySchedulePlansAgendaTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subs =
        ref.watch(myLiveScheduleSubscriptionsCountProvider).valueOrNull ?? 0;
    final offers = ref.watch(myScheduleOffersCountProvider).valueOrNull ?? 0;
    if (subs == 0 && offers == 0) return const SizedBox.shrink();
    final colors = context.themeColors;
    final hasOffer = offers > 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
      child: ScheduleCard(
        key: const Key('agenda-my-schedule-plans'),
        selected: hasOffer,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        onTap: () => context.push(AppRoutes.mySchedulePlans),
        child: Row(
          children: [
            Icon(
              hasOffer ? Icons.celebration_rounded : Icons.event_repeat_rounded,
              size: 22,
              color: colors.brandText,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hasOffer
                        ? 'Abriu vaga no seu horário'
                        : subs == 1
                            ? 'Meu plano de horário'
                            : 'Meus planos de horário',
                    style: AppTypography.soraRegular(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: colors.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    hasOffer
                        ? 'Toque para aceitar antes que a oferta vença.'
                        : 'Faltar, reposição, trocar e pausar.',
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.onSurfaceMuted,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: colors.onSurfaceMuted),
          ],
        ),
      ),
    );
  }
}
