import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../application/tournament_voting_providers.dart';
import '../../domain/tournament_voting.dart';
import '../../domain/tournament_voting_card_logic.dart';
import 'tournament_voting_card_parts.dart';

const _categoryFallback = 'Categoria';
const _leaderCount = 3;
const Color _onBrand = Color(0xFF0A0A0A);

void _openVoting(BuildContext context, String tournamentId, String categoryId) {
  context.pushNamed(
    AppRouteNames.tournamentVoting,
    pathParameters: {'tournamentId': tournamentId, 'categoryId': categoryId},
  );
}

/// A1: card da votação do destaque na página do torneio — a categoria em
/// destaque, as outras categorias e a regra. Some por completo (sem altura)
/// sem votação, carregando, com erro ou com todas as categorias em espera ou
/// canceladas: a página fica igual à de um torneio sem votação. Com a votação
/// desligada, só os resultados já anunciados continuam.
class TournamentVotingCard extends ConsumerWidget {
  const TournamentVotingCard({
    super.key,
    required this.tournamentId,
    this.categoryNames = const {},
  });

  final String tournamentId;

  /// Nome de cada categoria por id, na ordem do torneio.
  final Map<String, String> categoryNames;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(votingConfigProvider(tournamentId)).valueOrNull;
    final byCategory =
        ref.watch(votingStandingsByCategoryProvider(tournamentId)).valueOrNull;
    if (config == null || byCategory == null) {
      return const SizedBox.shrink();
    }
    // Votação desligada depois do anúncio: o resultado anunciado continua (como no
    // portal); aberta, reta final e encerrada exigem a votação ligada.
    final shown = config.enabled
        ? byCategory
        : {
            for (final e in byCategory.entries)
              if (e.value.phase == VotingPhase.announced) e.key: e.value,
          };
    final categories = votingCardCategories(
      byCategory: shown,
      order: categoryNames.keys.toList(),
    );
    if (!votingCardVisible(categories)) return const SizedBox.shrink();

    final viewerUid = ref.watch(votingUidProvider);
    final featured = featuredVotingCategory(
      categories: categories,
      viewerUid: viewerUid,
    );
    final others = [
      for (final s in categories)
        if (s.categoryId != featured?.categoryId) s,
    ];
    String nameOf(String id) => categoryNames[id] ?? _categoryFallback;

    return Padding(
      key: const Key('tournament-voting-card'),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenH,
        AppSpacing.sm,
        AppSpacing.screenH,
        AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (featured != null)
            _FeaturedCategory(
              tournamentId: tournamentId,
              standings: featured,
              categoryName: nameOf(featured.categoryId),
              fallbackAwardName: config.awardName,
              viewerIsCandidate: viewerIsCandidate(featured, viewerUid),
            ),
          if (others.isNotEmpty) ...[
            if (featured != null) const SizedBox(height: AppSpacing.md),
            _OtherCategories(
              tournamentId: tournamentId,
              kicker: featured != null
                  ? 'Vote também nas outras categorias'
                  : 'Destaque de cada categoria',
              categories: others,
              nameOf: nameOf,
            ),
          ],
          if (featured != null) ...[
            const SizedBox(height: AppSpacing.md),
            const _RuleCard(),
          ],
        ],
      ),
    );
  }
}

class _FeaturedCategory extends ConsumerWidget {
  const _FeaturedCategory({
    required this.tournamentId,
    required this.standings,
    required this.categoryName,
    required this.fallbackAwardName,
    required this.viewerIsCandidate,
  });

  final String tournamentId;
  final VotingStandings standings;
  final String categoryName;
  final String fallbackAwardName;
  final bool viewerIsCandidate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.themeColors;
    final key = (
      tournamentId: tournamentId,
      categoryId: standings.categoryId,
    );
    final ballot = ref.watch(myVotingBallotProvider(key)).valueOrNull;
    final voted = hasCountedBallot(standings, ballot);
    final finalStretch = standings.phase == VotingPhase.finalStretch;
    final awardLabel = standings.awardLabel.isNotEmpty
        ? standings.awardLabel
        : fallbackAwardName;
    final muted = AppTypography.bodyS.copyWith(
      color: colors.onSurfaceMuted,
      height: 1.45,
    );

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: const [0, 0.75],
          colors: [
            AppColors.brand.withValues(alpha: colors.isDark ? 0.2 : 0.12),
            colors.surfaceCard,
          ],
        ),
        border: Border.all(color: AppColors.brand.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: finalStretch
                    ? const VotingTag(
                        label: 'Reta final',
                        tone: VotingTagTone.hidden,
                      )
                    : const VotingTag(
                        label: 'Votação aberta',
                        tone: VotingTagTone.open,
                      ),
              ),
              if (viewerIsCandidate) ...[
                const SizedBox(width: AppSpacing.sm),
                const Flexible(
                  child: VotingTag(
                    label: 'Seu voto vale 3',
                    tone: VotingTagTone.weight,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            awardLabel,
            style: AppTypography.soraRegular(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              height: 1.15,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: categoryName),
                if (standings.prizeText.isNotEmpty) ...[
                  const TextSpan(text: ' · vale '),
                  TextSpan(
                    text: standings.prizeText,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: colors.onSurface,
                    ),
                  ),
                ],
              ],
            ),
            style: muted,
          ),
          const SizedBox(height: AppSpacing.md),
          if (finalStretch)
            const _HiddenScoreboard()
          else
            for (final leader in standings.leaders.take(_leaderCount))
              VotingMiniBar(name: leader.name, pct: leader.pct),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            height: 50,
            width: double.infinity,
            child: FilledButton(
              key: const Key('tournament-voting-open'),
              onPressed: () =>
                  _openVoting(context, tournamentId, standings.categoryId),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.brand,
                foregroundColor: _onBrand,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                voted ? 'Ver meu voto' : 'Votar agora',
                style: AppTypography.labelL.copyWith(
                  color: _onBrand,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            finalStretch
                ? 'A votação fecha no fim da final. '
                    'O prêmio é entregue na premiação.'
                : 'Fecha quando a final da categoria terminar. '
                    'O prêmio é entregue na premiação.',
            style: muted,
          ),
        ],
      ),
    );
  }
}

/// Reta final (A4): o placar some; nenhum % nem ordem de candidatos.
class _HiddenScoreboard extends StatelessWidget {
  const _HiddenScoreboard();

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.lock_outline_rounded, size: 22, color: colors.pending),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Placar escondido',
                style: AppTypography.labelL.copyWith(
                  color: colors.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'A final já tem os dois finalistas. '
                'O resultado sai na premiação.',
                style: AppTypography.bodyS.copyWith(
                  color: colors.onSurfaceMuted,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _OtherCategories extends StatelessWidget {
  const _OtherCategories({
    required this.tournamentId,
    required this.kicker,
    required this.categories,
    required this.nameOf,
  });

  final String tournamentId;
  final String kicker;
  final List<VotingStandings> categories;
  final String Function(String categoryId) nameOf;

  @override
  Widget build(BuildContext context) {
    return VotingSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          VotingKicker(kicker),
          const SizedBox(height: AppSpacing.xs),
          for (final s in categories)
            _CategoryRow(
              tournamentId: tournamentId,
              standings: s,
              name: nameOf(s.categoryId),
            ),
        ],
      ),
    );
  }
}

/// Linha de outra categoria: "Votar", "Você votou", "Em breve", "Encerrada"
/// ou "Destaque eleito" com os nomes. Em espera não abre nada.
class _CategoryRow extends ConsumerWidget {
  const _CategoryRow({
    required this.tournamentId,
    required this.standings,
    required this.name,
  });

  final String tournamentId;
  final VotingStandings standings;
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.themeColors;
    final phase = standings.phase;
    final voting = isVotingPhase(phase);
    final ballot = voting
        ? ref
            .watch(
              myVotingBallotProvider((
                tournamentId: tournamentId,
                categoryId: standings.categoryId,
              )),
            )
            .valueOrNull
        : null;

    final subtitle = switch (phase) {
      VotingPhase.waiting => 'Abre quando a chave for publicada',
      VotingPhase.announced => standings.winners.isEmpty
          ? 'Ninguém votou'
          : votingWinnerNames(standings.winners),
      _ => votingPrizeSubtitle(standings),
    };
    final Widget trailing = switch (phase) {
      VotingPhase.waiting =>
        const VotingTag(label: 'Em breve', tone: VotingTagTone.waiting),
      // Anunciada sem voto: sem vencedor, a tag não promete um destaque eleito.
      VotingPhase.announced when standings.winners.isEmpty =>
        const VotingTag(label: 'Encerrada', tone: VotingTagTone.waiting),
      VotingPhase.announced =>
        const VotingTag(label: 'Destaque eleito', tone: VotingTagTone.open),
      VotingPhase.closed =>
        const VotingTag(label: 'Encerrada', tone: VotingTagTone.waiting),
      _ when hasCountedBallot(standings, ballot) =>
        const VotingTag(label: 'Você votou', tone: VotingTagTone.open),
      _ => Text(
          'Votar',
          style: AppTypography.labelL.copyWith(
            color: colors.brandText,
            fontWeight: FontWeight.w700,
          ),
        ),
    };

    return InkWell(
      onTap: phase == VotingPhase.waiting
          ? null
          : () => _openVoting(context, tournamentId, standings.categoryId),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: AppTypography.labelL.copyWith(
                      color: colors.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: AppTypography.bodyS.copyWith(
                        color: colors.onSurfaceMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            trailing,
          ],
        ),
      ),
    );
  }
}

class _RuleCard extends StatelessWidget {
  const _RuleCard();

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return VotingSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Quem joga na categoria vale 3 votos nela. O público vale 1. '
            'O voto é secreto.',
            style: AppTypography.bodyS.copyWith(
              color: colors.onSurfaceMuted,
              height: 1.45,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          InkWell(
            onTap: () => showVotingRulesSheet(context),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Text(
                'Ver a regra',
                style: AppTypography.labelL.copyWith(
                  color: colors.brandText,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
