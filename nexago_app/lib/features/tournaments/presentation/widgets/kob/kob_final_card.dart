import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_spacing.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/core/ui/nexa_card.dart';

import '../../../domain/kob/kob_athletes.dart';
import '../../../domain/kob/kob_phases_view.dart';
import '../../../domain/kob/kob_words.dart';
import '../nexa_duo_avatars.dart';
import 'kob_round_card.dart';

const _podiumAvatarSize = 32.0;

/// A final do Rei/Rainha da Praia: as duas finalistas, cada uma com a parceira
/// que escolheu, e o pódio quando o jogo termina.
///
/// O título é da FINALISTA do lado vencedor; a parceira joga a final, mas não
/// sobe ao pódio por ela.
class KobFinalCard extends StatelessWidget {
  const KobFinalCard({
    super.key,
    required this.finalView,
    required this.podium,
    required this.athletes,
    required this.words,
    required this.decisiveGroups,
    required this.myTeamIds,
    required this.onOpenMatch,
  });

  final KobFinalView? finalView;
  final KobPodiumView? podium;
  final KobAthletes athletes;
  final KobWords words;

  /// Em quantos grupos se joga a fase que leva à final.
  final int decisiveGroups;
  final Set<String> myTeamIds;
  final ValueChanged<String> onOpenMatch;

  String _finalSide(KobFinalView view, int index) {
    final finalist = athletes.nameOf(view.finalists[index]);
    final partnerId = view.partners[index];
    if (partnerId.isEmpty) return finalist;
    return '$finalist com ${athletes.nameOf(partnerId)}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final view = finalView;
    final result = podium;
    final finalists = words.finalistsSentence(decisiveGroups: decisiveGroups);
    final partnerRule = words.isFemale
        ? 'Cada uma escolhe a parceira; o título é só da finalista que vencer.'
        : 'Cada um escolhe o parceiro; o título é só do finalista que vencer.';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'FINAL',
          style: AppTypography.eyebrow.copyWith(color: colors.brandText),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          '$finalists. $partnerRule',
          style: AppTypography.bodyM.copyWith(color: colors.onSurfaceMuted),
        ),
        const SizedBox(height: AppSpacing.md),
        if (view == null)
          NexaCard(
            child: Text(
              'A final aparece aqui quando a fase anterior terminar.',
              style: AppTypography.bodyM.copyWith(color: colors.onSurface),
            ),
          )
        else
          NexaCard(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: KobGameRow(
              match: view.match,
              athletes: athletes,
              words: words,
              myTeamIds: myTeamIds,
              onTap: () => onOpenMatch(view.match.id),
              sideLabels: view.built
                  ? [_finalSide(view, 0), _finalSide(view, 1)]
                  : null,
            ),
          ),
        if (result != null) ...[
          const SizedBox(height: AppSpacing.xl),
          Text(
            'PÓDIO',
            style: AppTypography.eyebrow.copyWith(color: colors.onSurfaceMuted),
          ),
          const SizedBox(height: AppSpacing.sm),
          NexaCard(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              children: [
                _PodiumRow(
                  place: 1,
                  teamId: result.champion,
                  caption: words.fullTitle,
                  athletes: athletes,
                  isMine: myTeamIds.contains(result.champion),
                ),
                _PodiumRow(
                  place: 2,
                  teamId: result.runnerUp,
                  caption: 'Vice',
                  athletes: athletes,
                  isMine: myTeamIds.contains(result.runnerUp),
                ),
                if (result.third != null)
                  _PodiumRow(
                    place: 3,
                    teamId: result.third!,
                    caption: '3º lugar',
                    athletes: athletes,
                    isMine: myTeamIds.contains(result.third),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _PodiumRow extends StatelessWidget {
  const _PodiumRow({
    required this.place,
    required this.teamId,
    required this.caption,
    required this.athletes,
    required this.isMine,
  });

  final int place;
  final String teamId;
  final String caption;
  final KobAthletes athletes;
  final bool isMine;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final player = athletes.playerOf(teamId);
    final name = athletes.nameOf(teamId);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: Text(
              '$placeº',
              style: AppTypography.monoStat.copyWith(
                color: place == 1 ? colors.brandText : colors.onSurfaceMuted,
              ),
            ),
          ),
          if (player != null) ...[
            NexaDuoAvatars(players: [player], size: _podiumAvatarSize),
            const SizedBox(width: AppSpacing.sm),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isMine ? '$name (você)' : name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.titleS.copyWith(color: colors.onSurface),
                ),
                Text(
                  caption,
                  style: AppTypography.bodyS.copyWith(
                    color: place == 1
                        ? colors.readableTone(AppColors.win)
                        : colors.onSurfaceMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
