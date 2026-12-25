import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/routes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/ui/nexa_card.dart';
import '../../domain/ladder.dart';
import '../../domain/ladder_calendar.dart';
import '../../domain/ladder_group.dart';
import '../../domain/ladder_group_logic.dart';
import '../../domain/ladder_labels.dart';
import 'ladder_ui.dart';

/// "Meu grupo" no topo do ranking: o grupo da rodada, o passo da vez e o
/// botão para abrir o grupo. Sem grupo, explica por quê.
class LadderMyGroupCard extends StatelessWidget {
  const LadderMyGroupCard({
    super.key,
    required this.ladder,
    required this.entry,
    required this.group,
    required this.window,
    required this.uid,
    required this.now,
  });

  final Ladder ladder;
  final LadderEntry? entry;
  final LadderGroup? group;
  final LadderRoundWindow? window;
  final String uid;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final g = group;
    if (g != null) {
      return _GroupCard(
          ladder: ladder, group: g, window: window, uid: uid, now: now);
    }
    return NexaCard(
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded,
              color: context.themeColors.onSurfaceMuted),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: LadderNote(_noGroupText())),
        ],
      ),
    );
  }

  String _noGroupText() {
    final e = entry;
    if (e == null) {
      return 'Você não está neste ranking. A lista abaixo é pública.';
    }
    if (ladder.status == LadderStatus.draft) {
      final start = ladder.firstRoundStartsOn.isEmpty
          ? 'em breve'
          : 'em ${ladderDayKeyLabel(ladder.firstRoundStartsOn)}';
      final position =
          e.position == null ? '' : ' Você é o ${e.position}º da lista.';
      return 'A 1ª rodada começa $start, com os grupos de 4 pela ordem da '
          'lista.$position';
    }
    if (e.position == null) {
      return 'Você entra no fim da lista no próximo fechamento de rodada e '
          'joga a partir da rodada seguinte.';
    }
    if (ladder.status != LadderStatus.running) {
      return 'Ranking ${ladderStatusLabel(ladder.status).toLowerCase()}.';
    }
    return 'Você não tem grupo nesta rodada.';
  }
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({
    required this.ladder,
    required this.group,
    required this.window,
    required this.uid,
    required this.now,
  });

  final Ladder ladder;
  final LadderGroup group;
  final LadderRoundWindow? window;
  final String uid;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final step = groupStepFor(group, uid, window, now);
    final copy = step == null
        ? null
        : groupStepCopy(step: step, group: group, window: window);
    final mates = [
      for (final a in group.athletes)
        if (a.uid != uid) a,
    ];
    return NexaCard(
      key: const Key('ladder-my-group-card'),
      side: BorderSide(color: colors.brand.withValues(alpha: 0.5)),
      onTap: () => context.pushNamed(
        AppRouteNames.ladderGroup,
        pathParameters: {'ladderId': ladder.id, 'groupId': group.id},
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'MEU GRUPO · RODADA ${group.round}',
            style: AppTypography.eyebrow.copyWith(color: colors.brandText),
          ),
          const SizedBox(height: 4),
          Text(
            'Grupo ${group.index}',
            style: AppTypography.titleL.copyWith(color: colors.onSurface),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              for (final a in mates) ...[
                LadderAvatar(name: a.name, photoUrl: a.photoUrl, size: 28),
                const SizedBox(width: 6),
              ],
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  mates.map((a) => group.firstNameOf(a.uid)).join(', '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodyS
                      .copyWith(color: colors.onSurfaceMuted),
                ),
              ),
            ],
          ),
          if (copy != null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              copy.title,
              style: AppTypography.titleS.copyWith(color: colors.onSurface),
            ),
            const SizedBox(height: 2),
            LadderNote(copy.detail),
          ],
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Text(
                'Abrir grupo',
                style: AppTypography.labelL.copyWith(color: colors.brandText),
              ),
              const SizedBox(width: 4),
              Icon(Icons.arrow_forward_rounded,
                  size: 18, color: colors.brandText),
            ],
          ),
        ],
      ),
    );
  }
}
