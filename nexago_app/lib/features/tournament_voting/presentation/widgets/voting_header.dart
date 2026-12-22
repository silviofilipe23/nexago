import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/tournament_voting.dart';
import 'tournament_voting_card_parts.dart';
import 'voting_page_parts.dart';

const _awardFallback = 'Destaque da categoria';

/// Cabeçalho das telas da votação (escolher, voto registrado, reta final,
/// encerrada): etiquetas de estado, categoria, prêmio e quantos concorrem.
class VotingHeader extends StatelessWidget {
  const VotingHeader({
    super.key,
    required this.standings,
    required this.categoryName,
    required this.awardLabel,
    this.tags = const [],
  });

  final VotingStandings standings;
  final String categoryName;
  final String awardLabel;
  final List<VotingTag> tags;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final count = standings.candidateCount > 0
        ? standings.candidateCount
        : standings.candidates.length;
    final prize = standings.prizeText;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (tags.isNotEmpty) ...[
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: tags,
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          if (categoryName.isNotEmpty) ...[
            VotingKicker(categoryName, color: colors.brandText),
            const SizedBox(height: AppSpacing.xs),
          ],
          Text(
            awardLabel.isEmpty ? _awardFallback : awardLabel,
            style: AppTypography.soraRegular(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              height: 1.15,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Icon(
                Icons.emoji_events_rounded,
                size: 16,
                color: colors.brandText,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      if (prize.isNotEmpty)
                        TextSpan(
                          text: prize,
                          style: TextStyle(
                            color: colors.onSurface,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      if (prize.isNotEmpty && count > 0)
                        const TextSpan(text: ' · '),
                      if (count > 0) TextSpan(text: '$count atletas'),
                    ],
                  ),
                  style: votingMutedStyle(context),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
