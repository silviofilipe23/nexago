import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../domain/tournament_voting.dart';
import '../../domain/tournament_voting_page_logic.dart';
import 'tournament_voting_card_parts.dart';
import 'voting_candidate_list.dart';
import 'voting_page_parts.dart';

/// A4 · reta final: o placar some (nenhum %), o voto continua e dá para
/// trocar (RD2).
class VotingFinalStretchView extends StatelessWidget {
  const VotingFinalStretchView({
    super.key,
    required this.standings,
    required this.viewerUid,
    required this.chosenUid,
    required this.currentVoteUid,
    required this.busy,
    required this.error,
    required this.onChoose,
    required this.onConfirm,
  });

  final VotingStandings standings;
  final String viewerUid;
  final String? chosenUid;
  final String? currentVoteUid;
  final bool busy;
  final String? error;
  final ValueChanged<String> onChoose;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final action = votingConfirmAction(
      chosenUid: chosenUid,
      chosenName: votingCandidateName(standings, chosenUid),
      currentVoteUid: currentVoteUid,
    );
    return VotingScrollWithFooter(
      footer: VotingConfirmFooter(
        action: action,
        busy: busy,
        error: error,
        finePrint: 'A votação fecha no fim da final.',
        onConfirm: onConfirm,
      ),
      children: [
        VotingIconCard(
          borderColor: colors.pending.withValues(alpha: 0.4),
          badge: VotingIconBadge(
            icon: Icons.lock_outline_rounded,
            color: colors.pending,
          ),
          title: 'Placar escondido',
          body: Text(
            'A final já tem os dois finalistas. O resultado sai na premiação.',
            style: votingMutedStyle(context),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        const Row(
          children: [
            Expanded(child: VotingKicker('Ainda dá para votar')),
            VotingTag(label: 'Reta final', tone: VotingTagTone.hidden),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        VotingCandidateList(
          standings: standings,
          viewerUid: viewerUid,
          showPct: false,
          chosenUid: chosenUid,
          currentVoteUid: currentVoteUid,
          onChoose: onChoose,
        ),
      ],
    );
  }
}
