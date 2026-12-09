import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';

import '../../../../organizer_public_profile/domain/organizer_event.dart';
import '../../../../organizer_public_profile/domain/organizer_public_profile_logic.dart';
import '../../../../tournaments/data/tournament_inscriptions_repository.dart';
import '../../../../tournaments/domain/tournament_detail_logic.dart';
import '../../../domain/arena_detail_play_logic.dart';
import '../../../domain/arena_events_providers.dart';
import 'arena_detail_play_sections.dart';

/// Próximos eventos listados da arena, do mais cedo ao mais tarde. Vazio
/// enquanto carrega, com erro ou sem evento.
List<OrganizerEvent> arenaDetailUpcomingEvents(
  WidgetRef ref,
  String arenaId,
  DateTime now,
) {
  final events = ref.watch(arenaEventsProvider(arenaId)).valueOrNull;
  if (events == null) return const [];
  return organizerUpcomingEvents(events, now);
}

/// "Torneios e ligas aqui": os próximos eventos que acontecem na arena, um
/// por linha (nome, esporte e data; inscrição à direita). Some sem evento.
class ArenaDetailEventsSection extends ConsumerWidget {
  const ArenaDetailEventsSection({
    super.key,
    required this.arenaId,
    required this.now,
    required this.onOpen,
    this.topSpacing = 28,
  });

  final String arenaId;

  /// Espaço acima do título; a aba do perfil usa o vão dela.
  final double topSpacing;
  final DateTime now;
  final ValueChanged<OrganizerEvent> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final upcoming = arenaDetailUpcomingEvents(ref, arenaId, now);
    if (upcoming.isEmpty) return const SizedBox.shrink();
    final shown = upcoming.take(kArenaEventsPreviewCount).toList();
    final more = upcoming.length - shown.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: topSpacing),
        const ArenaDetailPlaySectionTitle('Torneios e ligas aqui'),
        const SizedBox(height: 8),
        ArenaDetailListCard(
          rows: [
            for (final event in shown)
              _EventRow(event: event, now: now, onOpen: () => onOpen(event)),
          ],
        ),
        if (more > 0) ...[
          const SizedBox(height: 8),
          Text(
            more == 1 ? 'E mais 1 evento.' : 'E mais $more eventos.',
            style: TextStyle(
              fontSize: 12,
              color: context.themeColors.onSurfaceMuted,
            ),
          ),
        ],
      ],
    );
  }
}

class _EventRow extends ConsumerWidget {
  const _EventRow({
    required this.event,
    required this.now,
    required this.onOpen,
  });

  final OrganizerEvent event;
  final DateTime now;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = event.detail;
    final counts = ref.watch(tournamentCategoryEnrollmentCountsProvider(
      event.id,
    ));
    final stats = tournamentDetailStats(
      detail,
      enrollmentByCategoryId: counts.valueOrNull ?? const <String, int>{},
      enrollmentCountsResolved: counts.hasValue,
    );
    final badge = organizerEventBadge(
      event,
      enrolled: stats.spotsEnrolled,
      capacity: stats.spotsTotal,
      now: now,
    );
    final status = arenaEventStatusLabels(badge, detail);
    final sport = organizerSportLabel(detail.sport);
    return ArenaDetailListRow(
      icon: Icons.emoji_events_outlined,
      title: detail.name,
      subtitle: [
        if (sport.isNotEmpty) sport,
        organizerEventDateLabel(event, withYear: false),
      ].join(' · '),
      value: status.title,
      valueCaption: status.caption,
      onTap: onOpen,
    );
  }
}
