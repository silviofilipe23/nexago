import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import '../../../../athlete/domain/arena_review.dart';
import '../../../domain/arena_detail_logic.dart';

/// Uma avaliação na aba Avaliações: iniciais, nome e estrelas, quando foi e o
/// comentário (até 3 linhas).
class ArenaDetailReviewCard extends StatelessWidget {
  const ArenaDetailReviewCard({
    super.key,
    required this.review,
    required this.now,
  });

  final ArenaReview review;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.themeColors;
    final name = (review.athleteName?.trim().isNotEmpty == true)
        ? review.athleteName!.trim()
        : 'Atleta';
    final age = formatRelativeReviewAge(review.createdAt, now);
    final comment = review.comment?.trim() ?? '';

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.outline.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ExcludeSemantics(
                child: CircleAvatar(
                  radius: 18,
                  backgroundColor: colors.surfaceRaised,
                  child: Text(
                    reviewerInitials(name),
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: colors.onSurface,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 3),
                    ArenaDetailStars(rating: review.rating, size: 14),
                  ],
                ),
              ),
              if (age.isNotEmpty) ...[
                const SizedBox(width: 8),
                Text(
                  age,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
          if (comment.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              comment,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurface,
                height: 1.45,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Fileira de 5 estrelas, lida como "N de 5 estrelas".
class ArenaDetailStars extends StatelessWidget {
  const ArenaDetailStars({super.key, required this.rating, this.size = 16});

  final int rating;
  final double size;

  @override
  Widget build(BuildContext context) {
    final empty = context.themeColors.outline.withValues(alpha: 0.6);
    return Semantics(
      label: '$rating de 5 estrelas',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(5, (i) {
          final filled = i < rating;
          return Icon(
            filled ? Icons.star_rounded : Icons.star_outline_rounded,
            size: size,
            color: filled ? AppColors.pending : empty,
          );
        }),
      ),
    );
  }
}
