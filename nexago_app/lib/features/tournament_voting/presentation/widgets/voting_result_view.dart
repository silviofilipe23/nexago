import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/tournament_voting.dart';
import '../../domain/tournament_voting_card_logic.dart';
import '../../domain/tournament_voting_page_logic.dart';
import 'tournament_voting_card_parts.dart';
import 'voting_page_parts.dart';

/// R1 · resultado: vencedor(es), "Como ficou", o meu voto e "Como foi
/// decidido". Sem votos, só "Ninguém votou nesta categoria".
class VotingResultView extends StatelessWidget {
  const VotingResultView({
    super.key,
    required this.standings,
    required this.categoryName,
    required this.countedBallot,
    required this.onOpenProfile,
    this.onShareCard,
  });

  final VotingStandings standings;
  final String categoryName;

  /// Meu voto que contou; `null` sem voto (ou pendente).
  final VotingBallot? countedBallot;
  final ValueChanged<String> onOpenProfile;

  /// Abre o card do destaque (R3); só vem para quem está em `winners`.
  final VoidCallback? onShareCard;

  @override
  Widget build(BuildContext context) {
    final winners = standings.winners;
    final finalRows = votingFinalRows(standings);
    final decided = votingDecidedText(standings);
    final myVote = votingCandidate(standings, countedBallot?.candidateUid);
    final soleWinner = winners.length == 1 && winners.first.uid.isNotEmpty
        ? winners.first
        : null;

    final onShareCard = winners.isEmpty ? null : this.onShareCard;
    final footer = [
      if (onShareCard != null)
        VotingPrimaryButton(
          label: 'Compartilhar seu destaque',
          icon: Icons.ios_share_rounded,
          onPressed: onShareCard,
        ),
      if (soleWinner != null)
        VotingGhostButton(
          label: 'Ver o perfil de ${votingFirstName(soleWinner.name)}',
          onPressed: () => onOpenProfile(soleWinner.uid),
        ),
    ];

    return VotingScrollWithFooter(
      footer: footer.isEmpty
          ? null
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < footer.length; i++) ...[
                  if (i > 0) const SizedBox(height: AppSpacing.sm),
                  footer[i],
                ],
              ],
            ),
      children: [
        if (winners.isEmpty)
          _NoVotes(awardLabel: standings.awardLabel)
        else
          _WinnerHero(standings: standings, categoryName: categoryName),
        if (finalRows.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          VotingSurface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const VotingKicker('Como ficou'),
                const SizedBox(height: AppSpacing.sm),
                VotingBars(rows: finalRows),
              ],
            ),
          ),
        ],
        if (countedBallot != null && myVote != null) ...[
          const SizedBox(height: AppSpacing.md),
          VotingVoteCard(
            name: myVote.name,
            photoUrl: myVote.photoUrl,
            icon: Icons.check_rounded,
            color: context.themeColors.win,
            body: VotingBoldSentence(
              before: 'Seu voto foi em ',
              bold: myVote.name,
              after: ' e valeu ${countedBallot!.weight}.',
            ),
          ),
        ],
        if (decided.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          VotingSurface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Como foi decidido',
                  style: AppTypography.labelL.copyWith(
                    color: context.themeColors.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(decided, style: votingMutedStyle(context)),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _WinnerHero extends StatelessWidget {
  const _WinnerHero({required this.standings, required this.categoryName});

  final VotingStandings standings;
  final String categoryName;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final gold = colors.pending;
    final winners = standings.winners;
    final teamLabel = winners.length == 1 ? winners.first.teamLabel : '';
    final subtitle =
        teamLabel.isEmpty ? categoryName : '$categoryName · $teamLabel';
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [gold.withValues(alpha: 0.16), colors.surfaceCard],
        ),
        border: Border.all(color: gold.withValues(alpha: 0.4)),
      ),
      child: Column(
        children: [
          _WinnerAvatars(winners: winners, gold: gold),
          const SizedBox(height: AppSpacing.lg),
          VotingKicker(standings.awardLabel, color: gold),
          const SizedBox(height: AppSpacing.xs),
          Text(
            votingWinnerNames(winners),
            textAlign: TextAlign.center,
            style: AppTypography.soraRegular(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              height: 1.15,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: votingMutedStyle(context),
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              if (standings.prizeText.isNotEmpty)
                VotingTag(
                  label: standings.prizeText,
                  tone: VotingTagTone.weight,
                ),
              VotingTag(
                label: standings.sharedPrize
                    ? 'Prêmio dividido'
                    : '${winners.first.pct}% dos pontos',
                tone: VotingTagTone.done,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Foto de quem venceu com a estrela; no prêmio dividido, lado a lado.
class _WinnerAvatars extends StatelessWidget {
  const _WinnerAvatars({required this.winners, required this.gold});

  final List<VotingLeader> winners;
  final Color gold;

  static const int _maxShown = 3;

  @override
  Widget build(BuildContext context) {
    final shown = winners.take(_maxShown).toList();
    final size = shown.length == 1 ? 84.0 : 64.0;
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: AppSpacing.md,
      children: [
        for (final w in shown)
          VotingBadgedAvatar(
            name: w.name,
            photoUrl: w.photoUrl,
            icon: Icons.star_rounded,
            color: gold,
            size: size,
          ),
      ],
    );
  }
}

class _NoVotes extends StatelessWidget {
  const _NoVotes({required this.awardLabel});

  final String awardLabel;

  @override
  Widget build(BuildContext context) {
    return VotingSurface(
      child: Column(
        children: [
          Text(
            'Ninguém votou nesta categoria',
            textAlign: TextAlign.center,
            style: AppTypography.titleS.copyWith(
              color: context.themeColors.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (awardLabel.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              awardLabel,
              textAlign: TextAlign.center,
              style: votingMutedStyle(context),
            ),
          ],
        ],
      ),
    );
  }
}
