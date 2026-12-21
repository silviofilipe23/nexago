import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/tournament_voting.dart';
import '../../domain/tournament_voting_page_logic.dart';
import 'tournament_voting_card_parts.dart';
import 'voting_page_parts.dart';

/// A3 · voto registrado: parcial, chamar a torcida e trocar o voto.
class VotingRegisteredView extends StatelessWidget {
  const VotingRegisteredView({
    super.key,
    required this.standings,
    required this.ballot,
    required this.onShare,
    required this.onChange,
  });

  final VotingStandings standings;

  /// Voto que conta (não pendente, em candidato da categoria).
  final VotingBallot ballot;
  final VoidCallback onShare;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final name = votingCandidateName(standings, ballot.candidateUid) ?? '';
    return VotingScrollWithFooter(
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          VotingGhostButton(label: 'Trocar meu voto', onPressed: onChange),
          const SizedBox(height: AppSpacing.sm),
          const VotingFinePrint('Fecha quando a final da categoria terminar.'),
        ],
      ),
      children: [
        VotingIconCard(
          badge: VotingIconBadge(icon: Icons.check_rounded, color: colors.win),
          title: 'Voto registrado',
          body: VotingBoldSentence(
            before: 'Você votou em ',
            bold: name,
            after: '. Seu voto valeu ${ballot.weight}.',
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        VotingSurface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Expanded(child: VotingKicker('Parcial agora')),
                  VotingTag(label: 'Aberta', tone: VotingTagTone.open),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              VotingBars(rows: votingPartialRows(standings)),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Em % dos pontos. O placar some quando os dois finalistas '
                'estiverem definidos.',
                style: votingMutedStyle(context),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        VotingSurface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Chame a torcida',
                style: AppTypography.labelL.copyWith(
                  color: colors.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Mande o link da votação. Quem não tem conta cria uma e '
                'confirma o celular para votar.',
                style: votingMutedStyle(context),
              ),
              const SizedBox(height: AppSpacing.md),
              VotingPrimaryButton(
                label: 'Compartilhar link',
                icon: Icons.ios_share_rounded,
                small: true,
                onPressed: onShare,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
