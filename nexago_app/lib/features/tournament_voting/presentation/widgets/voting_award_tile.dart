import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/routes.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/tournament_voting.dart';
import '../../domain/voting_share.dart';

/// R2 · selo no perfil público: "Melhor jogador da competição", "{torneio} ·
/// {categoria} · {ano}" e "Eleito por votação". Fica antes dos pódios, um por
/// prêmio; o toque abre o resultado da votação (R1).
class VotingAwardTile extends StatelessWidget {
  const VotingAwardTile({super.key, required this.award});

  final VotingAward award;

  void _openResult(BuildContext context) {
    if (award.tournamentId.isEmpty || award.categoryId.isEmpty) return;
    context.pushNamed(
      AppRouteNames.tournamentVoting,
      pathParameters: {
        'tournamentId': award.tournamentId,
        'categoryId': award.categoryId,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final gold = colors.pending;
    final subtitle = votingAwardSubtitle(award);

    return Material(
      color: colors.surfaceCard,
      borderRadius: AppRadii.mdAll,
      child: InkWell(
        onTap: () => _openResult(context),
        borderRadius: AppRadii.mdAll,
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            borderRadius: AppRadii.mdAll,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [gold.withValues(alpha: 0.12), Colors.transparent],
            ),
            border: Border.all(color: gold.withValues(alpha: 0.55)),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: gold.withValues(alpha: 0.16),
                  border: Border.all(color: gold.withValues(alpha: 0.5)),
                ),
                child: Icon(Icons.star_rounded, size: 22, color: gold),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      votingAwardTitle(award),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.soraRegular(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: colors.onSurface,
                      ),
                    ),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.soraRegular(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: colors.onSurfaceMuted,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      votingAwardFootnote(award),
                      style: AppTypography.soraRegular(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: gold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
