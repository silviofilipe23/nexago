import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../domain/tournament_voting.dart';
import '../../domain/tournament_voting_card_logic.dart';
import '../../domain/tournament_voting_page_logic.dart';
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
    this.header,
  });

  final VotingStandings standings;
  final String viewerUid;
  final String? chosenUid;
  final String? currentVoteUid;
  final bool busy;
  final String? error;
  final ValueChanged<String> onChoose;
  final VoidCallback onConfirm;

  /// Cabeçalho da tela (categoria, prêmio e etiquetas).
  final Widget? header;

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
        ?header,
        if (viewerIsCandidate(standings, viewerUid)) ...[
          const _WeightNote(),
          const SizedBox(height: AppSpacing.lg),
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

/// Por que vale 3: quem joga na categoria (a etiqueta fica no cabeçalho).
class _WeightNote extends StatelessWidget {
  const _WeightNote();

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.brandText.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.brandText.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.bolt_rounded, size: 18, color: colors.brandText),
          const SizedBox(width: AppSpacing.sm),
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
