import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/tournament_voting.dart';
import '../../domain/tournament_voting_page_logic.dart';
import 'tournament_voting_card_parts.dart';
import 'voting_page_parts.dart';

/// Estado centralizado (indisponível, erro ao carregar).
class VotingMessageView extends StatelessWidget {
  const VotingMessageView({
    super.key,
    required this.title,
    required this.body,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String body;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final actionLabel = this.actionLabel;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTypography.titleS.copyWith(
                color: context.themeColors.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              body,
              textAlign: TextAlign.center,
              style: votingMutedStyle(context),
            ),
            if (actionLabel != null) ...[
              const SizedBox(height: AppSpacing.lg),
              VotingGhostButton(label: actionLabel, onPressed: onAction),
            ],
          ],
        ),
      ),
    );
  }
}

/// Votação encerrada, esperando o anúncio do organizador.
class VotingClosedView extends StatelessWidget {
  const VotingClosedView({
    super.key,
    required this.standings,
    required this.countedBallot,
  });

  final VotingStandings standings;
  final VotingBallot? countedBallot;

  @override
  Widget build(BuildContext context) {
    final name = votingCandidateName(standings, countedBallot?.candidateUid);
    return VotingScrollWithFooter(
      children: [
        VotingSurface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const VotingTag(
                label: 'Votação encerrada',
                tone: VotingTagTone.hidden,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'A votação fechou. O resultado sai na premiação.',
                style: votingMutedStyle(context),
              ),
            ],
          ),
        ),
        if (countedBallot != null && name != null) ...[
          const SizedBox(height: AppSpacing.md),
          VotingSurface(
            child: VotingBoldSentence(
              before: 'Seu voto foi em ',
              bold: name,
              after: ' e valeu ${countedBallot!.weight}.',
            ),
          ),
        ],
      ],
    );
  }
}
