import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/tournament_match_display.dart';
import '../tournament_match_live_badge.dart';
import 'trail_labels.dart';
import 'trail_shared.dart';

/// A porta para a chave completa, com o que está acontecendo lá dentro.
class TrailFullBracketButton extends StatelessWidget {
  const TrailFullBracketButton({
    super.key,
    required this.data,
    required this.onTap,
  });

  final TrailData data;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final (live, status) = _status();
    return TrailPressable(
      onTap: onTap,
      semanticLabel: 'Ver chave completa, $status',
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 14, 16),
        decoration: BoxDecoration(
          color: colors.surfaceSheet,
          borderRadius: AppRadii.xlAll,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ver chave completa',
                    style: AppTypography.soraRegular(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                      height: 1.3,
                      color: colors.onSurface,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      if (live) ...[
                        const TournamentMatchCardLiveDot(size: 8),
                        const SizedBox(width: 7),
                      ],
                      Expanded(
                        child: Text(
                          status,
                          style: AppTypography.soraRegular(
                            fontSize: 13,
                            fontWeight: FontWeight.w400,
                            height: 17 / 13,
                            color: colors.trailSoft,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: colors.onSurface.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.chevron_right_rounded,
                size: 24,
                color: colors.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// "1 ao vivo · próximos às 10:40", só desta categoria.
  (bool, String) _status() {
    final category = data.trail.steps.firstOrNull?.match.categoryId;
    final matches = [
      for (final card in data.cardsById.values)
        if (category == null || card.match.categoryId == category) card.match,
    ];
    final live = matches.where((m) => m.isInProgress).length;
    final upcoming = [
      for (final m in matches)
        if (!m.isInProgress &&
            !m.isCompleted &&
            !m.isCanceled &&
            (m.scheduleTime?.isAfter(data.now) ?? false))
          m,
    ]..sort((a, b) => a.scheduleTime!.compareTo(b.scheduleTime!));

    final parts = <String>[if (live > 0) '$live ao vivo'];
    if (upcoming.isNotEmpty) {
      final when = matchTimeLabelForCard(upcoming.first, reference: data.now);
      // Com data vira "28/12 · 09:00", que não casa com "às".
      parts.add(when.contains('·') ? 'próximos $when' : 'próximos às $when');
    }
    final text =
        parts.isEmpty ? 'Todos os jogos e resultados' : parts.join(' · ');
    return (live > 0, '${text[0].toUpperCase()}${text.substring(1)}');
  }
}
