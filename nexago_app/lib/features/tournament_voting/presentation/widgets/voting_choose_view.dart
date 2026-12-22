import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../domain/tournament_voting.dart';
import '../../domain/tournament_voting_card_logic.dart';
import '../../domain/tournament_voting_page_logic.dart';
import 'tournament_voting_card_parts.dart';
import 'voting_candidate_list.dart';
import 'voting_page_parts.dart';

/// A2 · escolher: um voto por categoria, com a parcial em %.
/// Também é a tela de "Trocar meu voto" ([currentVoteUid] = voto atual).
class VotingChooseView extends StatelessWidget {
  const VotingChooseView({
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
        finePrint: 'Voto secreto. Dá para trocar até a votação fechar.',
        onConfirm: onConfirm,
      ),
      children: [
        if (viewerIsCandidate(standings, viewerUid)) ...[
          const _WeightBanner(),
          const SizedBox(height: AppSpacing.md),
        ],
        VotingCandidateList(
          standings: standings,
          viewerUid: viewerUid,
          showPct: standings.phase == VotingPhase.open,
          chosenUid: chosenUid,
          onChoose: onChoose,
        ),
      ],
    );
  }
}

/// "Vale 3": quem joga na categoria.
class _WeightBanner extends StatelessWidget {
  const _WeightBanner();

  @override
  Widget build(BuildContext context) {
    return VotingSurface(
      child: Row(
        children: [
          const VotingTag(label: 'Vale 3', tone: VotingTagTone.weight),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              'Você joga nesta categoria, então seu voto vale 3 aqui. '
              'Nas outras, vale 1.',
              style: votingMutedStyle(context),
            ),
          ),
        ],
      ),
    );
  }
}
