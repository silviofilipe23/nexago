import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/tournament_voting.dart';
import '../../domain/tournament_voting_page_logic.dart';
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
    this.header,
  });

  final VotingStandings standings;
  final VotingBallot? countedBallot;

  /// Cabeçalho da tela (categoria, prêmio e a etiqueta "Votação encerrada").
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final ballot = countedBallot;
    final candidate = votingCandidate(standings, ballot?.candidateUid);
    return VotingScrollWithFooter(
      children: [
        ?header,
        VotingIconCard(
          borderColor: colors.pending.withValues(alpha: 0.4),
          badge: VotingIconBadge(
            icon: Icons.hourglass_bottom_rounded,
            color: colors.pending,
          ),
          title: 'Aguardando a premiação',
          body: Text(
            'A votação fechou. O resultado sai na premiação.',
            style: votingMutedStyle(context),
          ),
        ),
        if (ballot != null && candidate != null) ...[
          const SizedBox(height: AppSpacing.md),
          VotingVoteCard(
            name: candidate.name,
            photoUrl: candidate.photoUrl,
            icon: Icons.check_rounded,
            color: colors.win,
            body: VotingBoldSentence(
              before: 'Seu voto foi em ',
              bold: candidate.name,
              after: ' e valeu ${ballot.weight}.',
            ),
          ),
        ],
      ],
    );
  }
}
