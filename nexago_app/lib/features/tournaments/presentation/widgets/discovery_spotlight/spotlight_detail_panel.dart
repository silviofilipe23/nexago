import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../organizer_public_profile/domain/organizer_public_profile_providers.dart';
import '../../../data/tournament_inscriptions_repository.dart';
import '../../../domain/discovery_spotlight_logic.dart';
import '../../../domain/discovery_spotlight_models.dart';
import 'spotlight_capacity_block.dart';
import 'spotlight_pill.dart';
import 'spotlight_tone.dart';

/// Tudo que muda junto com o pôster: situação, quando, onde, quem organiza
/// e quantas vagas restam.
class SpotlightDetailPanel extends StatelessWidget {
  const SpotlightDetailPanel({super.key, required this.item});

  final SpotlightItem item;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final statusColor = spotlightToneColor(context, item.statusTone);
    final countdown = item.countdownLabel;
    final note = item.note;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            // O selo fica com toda a sobra: só corta se a contagem ao lado
            // realmente não deixar espaço.
            Expanded(
              child: item.statusLabel.isEmpty
                  ? const SizedBox.shrink()
                  : Align(
                      alignment: Alignment.centerLeft,
                      child: SpotlightPill(
                        label: item.statusLabel,
                        color: statusColor,
                        background: statusColor.withValues(alpha: 0.14),
                      ),
                    ),
            ),
            if (countdown != null && countdown.isNotEmpty) ...[
              const SizedBox(width: 8),
              Text(
                countdown,
                maxLines: 1,
                style: AppTypography.soraRegular(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: item.statusTone == SpotlightTone.live
                      ? statusColor
                      : colors.onSurfaceMuted,
                  height: 16 / 12,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _DateBlock(big: item.dateBig, month: item.dateMonth),
            const SizedBox(width: 20),
            Expanded(child: _PlaceBlock(item: item)),
          ],
        ),
        const SizedBox(height: 20),
        _LiveCapacity(item: item),
        if (note != null && note.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            note,
            style: AppTypography.soraRegular(
              fontSize: 13,
              fontWeight: FontWeight.w400,
              color: colors.onSurfaceMuted,
              height: 18 / 13,
            ),
          ),
        ],
      ],
    );
  }
}

/// Vagas do torneio pela contagem viva de inscritos: os contadores gravados
/// no documento não são mantidos pelo servidor. Enquanto a contagem não
/// chega (ou se falhar), vale o que veio no item. Liga não consulta nada.
class _LiveCapacity extends ConsumerWidget {
  const _LiveCapacity({required this.item});

  final SpotlightItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tournament = item.tournament;
    if (item.kind != SpotlightItemKind.tournament || tournament == null) {
      return SpotlightCapacityBlock(capacity: item.capacity);
    }
    final counts = ref
        .watch(tournamentCategoryEnrollmentCountsProvider(tournament.id))
        .valueOrNull;
    return SpotlightCapacityBlock(
      capacity: counts == null
          ? item.capacity
          : tournamentSpotlightCapacity(
              tournament,
              now: DateTime.now(),
              inscriptionCounts: counts,
            ),
    );
  }
}

class _DateBlock extends StatelessWidget {
  const _DateBlock({required this.big, required this.month});

  final String big;
  final String month;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 48),
      child: Semantics(
        label: '$big $month'.trim(),
        excludeSemantics: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              big,
              maxLines: 1,
              style: AppTypography.soraRegular(
                fontSize: 32,
                fontWeight: FontWeight.w800,
                color: colors.onSurface,
                letterSpacing: -1,
                height: 36 / 32,
              ),
            ),
            if (month.isNotEmpty)
              Text(
                month,
                maxLines: 1,
                style: AppTypography.mono(
                  fontSize: 12,
                  color: colors.onSurfaceMuted,
                  letterSpacing: 0.4,
                  height: 16 / 12,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PlaceBlock extends StatelessWidget {
  const _PlaceBlock({required this.item});

  final SpotlightItem item;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final subtitle = item.placeSubtitle;
    final organizerId = item.organizerId?.trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          item.placeTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.soraRegular(
            fontSize: 14,
            color: colors.onSurface,
            height: 18 / 14,
          ),
        ),
        if (subtitle != null && subtitle.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: 13,
              fontWeight: FontWeight.w400,
              color: colors.onSurfaceMuted,
              height: 16 / 13,
            ),
          ),
        ],
        if (organizerId != null && organizerId.isNotEmpty)
          _VerifiedOrganizerLine(managerId: organizerId),
      ],
    );
  }
}

/// Nome do organizador com o selo. Mesma regra do card de descoberta: só
/// aparece para perfil exibível e verificado; sem isso a linha não existe.
class _VerifiedOrganizerLine extends ConsumerWidget {
  const _VerifiedOrganizerLine({required this.managerId});

  final String managerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile =
        ref.watch(organizerPublicProfileProvider(managerId)).valueOrNull;
    if (profile == null || !profile.isDisplayable || !profile.verified) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        children: [
          const Icon(
            Icons.verified_outlined,
            size: 14,
            color: AppColors.brand,
            semanticLabel: 'Organizador verificado',
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              profile.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.soraRegular(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: context.themeColors.onSurfaceMuted,
                height: 16 / 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
