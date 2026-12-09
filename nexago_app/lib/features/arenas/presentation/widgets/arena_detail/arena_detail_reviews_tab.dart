import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../athlete/domain/arena_reputation.dart';
import '../../../../athlete/domain/arena_review.dart';
import '../../../domain/arena_detail_reviews_logic.dart';
import 'arena_detail_players_count.dart';
import 'arena_detail_review_card.dart';
import 'arena_detail_tabs.dart';

/// Aba "Avaliações": nota média com a distribuição por estrelas, "Quem joga
/// aqui", filtros e as avaliações mais recentes, com atalho para a lista
/// completa (curtir, denunciar, respostas da arena).
class ArenaDetailReviewsTab extends StatefulWidget {
  const ArenaDetailReviewsTab({
    super.key,
    required this.arenaId,
    required this.reviews,
    required this.reputation,
    required this.loading,
    required this.now,
    required this.onViewAll,
  });

  /// Quantas avaliações a aba mostra antes do "Ver todas".
  static const int previewCount = 10;

  /// Só avalia quem reservou: a avaliação nasce de uma reserva da nexaGO.
  static const String whoReviewsNote = 'Só avalia quem jogou aqui pela nexaGO.';

  final String arenaId;
  final List<ArenaReview> reviews;
  final ArenaReputation? reputation;
  final bool loading;
  final DateTime now;
  final VoidCallback onViewAll;

  @override
  State<ArenaDetailReviewsTab> createState() => _ArenaDetailReviewsTabState();
}

class _ArenaDetailReviewsTabState extends State<ArenaDetailReviewsTab> {
  ArenaReviewsFilter _filter = ArenaReviewsFilter.recent;

  @override
  Widget build(BuildContext context) {
    const gap = ArenaDetailTabLayout.sectionGap;
    final colors = context.themeColors;
    final theme = Theme.of(context);
    final summary = arenaReviewsSummary(
      reputation: widget.reputation,
      reviews: widget.reviews,
    );
    final filtered = filterArenaReviews(widget.reviews, _filter);
    final shown = filtered.take(ArenaDetailReviewsTab.previewCount).toList();
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: colors.onSurfaceMuted,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ArenaDetailTabLayout.side,
        gap,
        ArenaDetailTabLayout.side,
        ArenaDetailTabLayout.bottomGap,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (summary != null)
            _SummaryCard(summary: summary)
          else if (widget.loading)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(
                child: CircularProgressIndicator(
                  color: AppColors.brand,
                  strokeWidth: 2,
                ),
              ),
            )
          else
            Text('Ainda não há avaliações para esta arena.', style: muted),
          ArenaDetailPlayersCount(arenaId: widget.arenaId, topSpacing: gap),
          if (widget.reviews.isNotEmpty) ...[
            const SizedBox(height: gap),
            _FilterChips(
              selected: _filter,
              onSelected: (f) => setState(() => _filter = f),
            ),
            const SizedBox(height: 12),
            if (shown.isEmpty)
              Text('Nenhuma avaliação com esse filtro.', style: muted)
            else
              for (final (i, review) in shown.indexed) ...[
                if (i > 0) const SizedBox(height: 10),
                ArenaDetailReviewCard(review: review, now: widget.now),
              ],
            const SizedBox(height: 12),
            Center(
              child: TextButton(
                onPressed: widget.onViewAll,
                style: TextButton.styleFrom(
                  foregroundColor: colors.brandText,
                  minimumSize: const Size(0, 44),
                ),
                child: Text(
                  'Ver todas as avaliações',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colors.brandText,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: gap),
          Text(
            ArenaDetailReviewsTab.whoReviewsNote,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.summary});

  final ArenaReviewsSummary summary;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final theme = Theme.of(context);
    final average = formatArenaRatingAverage(summary.average);
    final countLabel = arenaReviewsCountLabel(summary.count);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.outline.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Semantics(
            label: 'Nota $average de 5, $countLabel',
            excludeSemantics: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  average,
                  style: theme.textTheme.displaySmall?.copyWith(
                    fontSize: 40,
                    height: 1,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: 6),
                ArenaDetailStars(rating: summary.average.round(), size: 14),
                const SizedBox(height: 4),
                Text(
                  countLabel,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              children: [
                for (var star = 5; star >= 1; star--) ...[
                  if (star < 5) const SizedBox(height: 5),
                  _StarBar(star: star, share: summary.shareOf(star)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StarBar extends StatelessWidget {
  const _StarBar({required this.star, required this.share});

  final int star;
  final double share;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final percent = (share * 100).round();
    return Semantics(
      label: '$star estrelas: $percent%',
      excludeSemantics: true,
      child: Row(
        children: [
          SizedBox(
            width: 12,
            child: Text(
              '$star',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceMuted,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: share.clamp(0.0, 1.0),
                minHeight: 6,
                color: AppColors.pending,
                backgroundColor: colors.surfaceRaised,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChips extends StatelessWidget {
  const _FilterChips({required this.selected, required this.onSelected});

  final ArenaReviewsFilter selected;
  final ValueChanged<ArenaReviewsFilter> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final theme = Theme.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (i, filter) in ArenaReviewsFilter.values.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            ChoiceChip(
              label: Text(filter.label),
              selected: filter == selected,
              onSelected: (_) => onSelected(filter),
              showCheckmark: false,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              labelPadding: const EdgeInsets.symmetric(horizontal: 6),
              materialTapTargetSize: MaterialTapTargetSize.padded,
              selectedColor: AppColors.brand,
              backgroundColor: colors.surfaceCard,
              side: BorderSide(
                color: filter == selected
                    ? AppColors.brand
                    : colors.outline.withValues(alpha: 0.45),
              ),
              shape: const StadiumBorder(),
              labelStyle: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: filter == selected ? AppColors.black : colors.onSurface,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
