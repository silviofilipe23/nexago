import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/observability/analytics_log.dart';
import '../../../../../core/router/routes.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../athlete_billing/presentation/widgets/athlete_billing_widgets.dart';
import '../../../../schedule_plans/presentation/widgets/schedule_plan_ui.dart';
import '../../../domain/agenda/agenda_pendencies.dart';
import '../../../domain/arena_review.dart';
import '../../../domain/arena_review_providers.dart';
import '../agenda/agenda_pendencies_section.dart';
import '../agenda/agenda_review_prompt_card.dart';
import '../arena_review/arena_review_widgets.dart';
import 'agenda_item_navigation.dart';
import 'agenda_pendency_stack_data.dart';

/// O que fazer depois que o leque fecha, com o contexto da Agenda.
typedef AgendaPendencyAction = void Function(BuildContext context);

/// Os cartões do leque: as vagas (vencem em minutos), as pendências da mais
/// urgente para a menos e, por último, a avaliação da arena.
List<Widget> buildAgendaPendencyCards(
  WidgetRef ref,
  AgendaPendencyStackData data, {
  required ValueChanged<AgendaPendencyAction> onOpen,
}) {
  final review = data.review;
  return [
    if (data.scheduleOffer)
      _FanCard(
        child: _OfferRow(
          key: const Key('agenda-pendency-schedule-offer'),
          icon: Icons.celebration_rounded,
          title: 'Abriu vaga no seu horário',
          subtitle: 'Toque para aceitar antes que a oferta vença.',
          onTap: () =>
              onOpen((context) => context.push(AppRoutes.mySchedulePlans)),
        ),
      ),
    if (data.waitlistOffer)
      _FanCard(
        child: _OfferRow(
          key: const Key('agenda-pendency-waitlist-offer'),
          icon: Icons.notifications_active_outlined,
          title: 'Abriu vaga na lista de espera',
          subtitle: 'Toque para reservar antes que o prazo acabe.',
          onTap: () => onOpen(
            (context) => context.pushNamed(AppRouteNames.athleteWaitlist),
          ),
        ),
      ),
    for (final pendency in data.pendencies)
      _FanCard(
        child: _pendencyRow(
          pendency,
          () => onOpen((context) => openAgendaPendency(context, pendency)),
        ),
      ),
    // O degradê laranja da avaliação só tem contraste sobre o cartão escuro.
    if (review != null)
      _FanCard(raised: false, child: _reviewCard(ref, review, onOpen)),
  ];
}

Widget _pendencyRow(AgendaPendency pendency, VoidCallback onTap) =>
    switch (pendency) {
      AgendaChargePendency(:final charge) => AthleteChargeRow(
        charge: charge,
        onTap: onTap,
      ),
      final AgendaInvitePendency invite => AgendaInviteRow(
        invite: invite,
        onTap: onTap,
      ),
    };

Widget _reviewCard(
  WidgetRef ref,
  PendingArenaReview review,
  ValueChanged<AgendaPendencyAction> onOpen,
) => AgendaReviewPromptView(
  pending: review,
  onRate: (rating) => onOpen(
    (context) => openArenaReview(context, review.bookingId, rating: rating),
  ),
  onDismiss: () {
    logAnalytics(ref, (a) => a.logArenaReviewPromptDismissed());
    unawaited(dismissArenaReviewPrompt(ref, review.bookingId));
  },
);

/// Fundo cheio por baixo do cartão (alguns são translúcidos e deixariam
/// passar o desfoque) e barreira do toque: tocar no cartão não fecha o leque.
class _FanCard extends StatelessWidget {
  const _FanCard({required this.child, this.raised = true});

  final Widget child;

  /// No escuro os cartões do app são quase pretos e sumiriam sobre o véu:
  /// aqui as mesmas superfícies sobem um degrau.
  final bool raised;

  static ThemeData _raise(ThemeData theme) => theme.copyWith(
    colorScheme: theme.colorScheme.copyWith(
      surface: const Color(0xFF242429),
      surfaceContainerHigh: const Color(0xFF323238),
      onSurfaceVariant: const Color(0xFFB4B4BD),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: () {},
      child: Theme(
        data: raised && isDark ? _raise(theme) : theme,
        child: Builder(
          builder: (context) => DecoratedBox(
            decoration: BoxDecoration(
              color: context.themeColors.surfaceCard,
              borderRadius: BorderRadius.circular(18),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Vaga aberta, no desenho de `MySchedulePlansAgendaTile` (que traz a margem
/// da lista antiga e navega sozinho, sem fechar o leque antes).
class _OfferRow extends StatelessWidget {
  const _OfferRow({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return ScheduleCard(
      selected: true,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: onTap,
      child: Row(
        children: [
          Icon(icon, size: 22, color: colors.brandText),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.soraRegular(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: AppTypography.soraRegular(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    color: colors.onSurfaceMuted,
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: colors.onSurfaceMuted),
        ],
      ),
    );
  }
}
