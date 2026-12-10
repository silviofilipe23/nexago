import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';

import '../../../../../core/formatting/app_currency_format.dart';
import '../../../domain/arena_detail_facts_logic.dart';
import '../../../domain/arena_detail_hours_logic.dart';

/// Topo do perfil sem cartões: nome com a nota ao lado, "Aberta · local" no
/// mesmo parágrafo e fichas de preço e quadras que rolam para o lado.
class ArenaDetailIntroHeader extends StatelessWidget {
  const ArenaDetailIntroHeader({
    super.key,
    required this.name,
    required this.location,
    required this.openStatus,
    required this.rating,
    required this.reviewsCount,
    required this.entryPricePerHour,
    required this.totalCourts,
    required this.freeCourtsToday,
    this.horizontalPadding = 20,
  });

  final String name;
  final String location;
  final ArenaOpenStatus? openStatus;
  final double rating;
  final int reviewsCount;

  /// Menor preço/h da arena; `null` some com a ficha.
  final double? entryPricePerHour;
  final int totalCourts;
  final int freeCourtsToday;

  /// As fichas rolam até a borda da tela; o resto fica dentro deste recuo.
  final double horizontalPadding;

  @override
  Widget build(BuildContext context) {
    final price = entryPricePerHour;
    final courts = arenaCourtsFact(
      totalCourts: totalCourts,
      freeCourtsToday: freeCourtsToday,
    );
    final chips = [
      if (price != null)
        _FactChip(value: formatBRLWhole(price), caption: '/h', gap: 1),
      if (courts != null)
        _FactChip(value: courts.value, caption: courts.caption),
    ];
    final side = EdgeInsets.symmetric(horizontal: horizontalPadding);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: side,
          child: _NameRow(
            name: name,
            rating: arenaRatingFact(rating: rating, reviewsCount: reviewsCount),
          ),
        ),
        const SizedBox(height: 6),
        Padding(
          padding: side,
          child: _StatusLocationLine(status: openStatus, location: location),
        ),
        if (chips.isNotEmpty) ...[
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: side,
            child: Row(
              children: [
                for (final (i, chip) in chips.indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  chip,
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _NameRow extends StatelessWidget {
  const _NameRow({required this.name, required this.rating});

  final String name;
  final ({String value, String? count}) rating;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final theme = Theme.of(context);
    final count = rating.count;
    final isNew = count == null;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(
          child: Text(
            name,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w900,
              color: colors.onSurface,
              letterSpacing: -0.5,
              height: 1.15,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Semantics(
          label: isNew
              ? 'Arena nova, sem avaliações'
              : 'Nota ${rating.value}, $count avaliações',
          excludeSemantics: true,
          child: Text.rich(
            TextSpan(
              children: [
                if (!isNew)
                  WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 3),
                      child: Icon(
                        Icons.star_rounded,
                        size: 17,
                        color: colors.pending,
                      ),
                    ),
                  ),
                TextSpan(
                  text: rating.value,
                  style: AppTypography.mono(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: isNew ? colors.brandText : colors.onSurface,
                  ),
                ),
                if (!isNew)
                  TextSpan(
                    text: ' $count',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: colors.onSurfaceMuted,
                    ),
                  ),
              ],
            ),
            maxLines: 1,
          ),
        ),
      ],
    );
  }
}

/// "● Aberta agora · até 22:00 · Aparecida de Goiânia, GO · 0,33 km" num
/// parágrafo só: quebra em duas linhas quando não cabe, nunca em três.
class _StatusLocationLine extends StatelessWidget {
  const _StatusLocationLine({required this.status, required this.location});

  final ArenaOpenStatus? status;
  final String location;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final base = Theme.of(context).textTheme.bodySmall?.copyWith(
      fontWeight: FontWeight.w600,
      color: colors.onSurfaceMuted,
      height: 1.4,
    );
    final s = status;
    final statusColor = s == null
        ? null
        : (s.isOpen ? colors.win : colors.onSurfaceMuted);

    return Text.rich(
      TextSpan(
        style: base,
        children: [
          if (s != null) ...[
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.only(right: 6),
                decoration: BoxDecoration(
                  color: statusColor,
                  shape: BoxShape.circle,
                ),
              ),
            ),
            TextSpan(
              text: s.label,
              style: TextStyle(color: statusColor, fontWeight: FontWeight.w700),
            ),
            const TextSpan(text: '  ·  '),
          ],
          TextSpan(text: location),
        ],
      ),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
  }
}

class _FactChip extends StatelessWidget {
  const _FactChip({required this.value, required this.caption, this.gap = 5});

  final String value;
  final String caption;

  /// Espaço entre número e legenda ("R\$ 60/h" vem colado).
  final double gap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Semantics(
      label: '$value $caption',
      excludeSemantics: true,
      child: Container(
        constraints: const BoxConstraints(minHeight: 34),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: colors.surfaceCard,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: colors.outline.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              value,
              style: AppTypography.mono(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: colors.brandText,
              ),
            ),
            SizedBox(width: gap),
            Text(
              caption,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: colors.onSurfaceMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
