import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';

import '../../../../class_agreements/application/class_agreements_providers.dart';
import '../../../../organizer_public_profile/domain/organizer_event.dart';
import '../../../../professor_links/application/professor_links_providers.dart';
import '../../../../professor_links/presentation/widgets/arena_professor_link_card.dart';
import '../../../../professor_links/presentation/widgets/arena_public_professors_section.dart';
import '../../../../schedule_plans/application/schedule_plans_providers.dart';
import '../../../domain/arena_club_providers.dart';
import '../../../domain/arena_events_providers.dart';
import 'arena_detail_club_section.dart';
import 'arena_detail_events_section.dart';
import 'arena_detail_other_offers.dart';
import 'arena_detail_play_sections.dart';
import 'arena_detail_tabs.dart';

/// Aba "Jogar", no desenho do canvas: Clubinho, Aulas (professores), Planos
/// (plano de aulas e horário fixo) e torneios na arena. Por último, o cartão
/// "Você é professor?". Cada seção some sem conteúdo; tudo vazio vira um
/// aviso.
class ArenaDetailPlayTab extends ConsumerWidget {
  const ArenaDetailPlayTab({
    super.key,
    required this.arenaId,
    required this.arenaName,
    required this.now,
    required this.onOpenEvent,
    this.arenaLogoUrl,
    this.clubKey,
    this.classesKey,
    this.plansKey,
  });

  final String arenaId;
  final String arenaName;
  final String? arenaLogoUrl;
  final DateTime now;
  final ValueChanged<OrganizerEvent> onOpenEvent;

  /// Âncoras para "Outras formas de jogar" (aba Reservar) rolar até a seção.
  final GlobalKey? clubKey;
  final GlobalKey? classesKey;
  final GlobalKey? plansKey;

  static const double _gap = ArenaDetailTabLayout.sectionGap;

  /// Todas as fontes da aba já responderam (com dado ou erro).
  static bool _settled(WidgetRef ref, String arenaId) => [
        ref.watch(arenaUpcomingClubSessionsProvider(arenaId)),
        ref.watch(arenaActiveSchedulePlansProvider(arenaId)),
        ref.watch(arenaClassSignupOpenProvider(arenaId)),
        ref.watch(arenaPublicProfessorsProvider(arenaId)),
        ref.watch(arenaEventsProvider(arenaId)),
      ].every((value) => !value.isLoading);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasOffers =
        ref.watch(arenaDetailOtherOffersProvider(arenaId)).isNotEmpty;
    final hasEvents = arenaDetailUpcomingEvents(ref, arenaId, now).isNotEmpty;
    final isEmpty = !hasOffers && !hasEvents && _settled(ref, arenaId);
    final hasProfessors = ref
            .watch(arenaPublicProfessorsProvider(arenaId))
            .valueOrNull
            ?.isNotEmpty ??
        false;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ArenaDetailTabLayout.side,
        0,
        ArenaDetailTabLayout.side,
        ArenaDetailTabLayout.bottomGap,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: _gap),
              child: Text(
                'Esta arena ainda não oferece aulas, Clubinho ou torneios '
                'pelo app.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: context.themeColors.onSurfaceMuted,
                    ),
              ),
            ),
          KeyedSubtree(
            key: clubKey,
            child: ArenaDetailClubSection(arenaId: arenaId, topSpacing: _gap),
          ),
          // "Aulas" leva aos professores; sem professor na vitrine, ao
          // plano de aulas, que fica no cartão "Planos".
          if (hasProfessors)
            KeyedSubtree(
              key: classesKey,
              child: ArenaPublicProfessorsSection(
                arenaId: arenaId,
                title: 'Aulas',
                topSpacing: _gap,
              ),
            ),
          KeyedSubtree(
            key: plansKey,
            child: hasProfessors
                ? ArenaDetailPlansSection(arenaId: arenaId, topSpacing: _gap)
                : KeyedSubtree(
                    key: classesKey,
                    child: ArenaDetailPlansSection(
                      arenaId: arenaId,
                      topSpacing: _gap,
                    ),
                  ),
          ),
          ArenaDetailEventsSection(
            arenaId: arenaId,
            now: now,
            onOpen: onOpenEvent,
            topSpacing: _gap,
          ),
          ArenaProfessorLinkCard(
            arenaId: arenaId,
            arenaName: arenaName,
            arenaLogoUrl: arenaLogoUrl,
            topSpacing: _gap,
          ),
        ],
      ),
    );
  }
}
