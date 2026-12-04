import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/prize_draw.dart';
import '../../domain/prize_draw_entry.dart';
import '../../domain/prize_draw_labels.dart';
import '../../domain/prize_draw_results.dart';
import 'prize_draw_atoms.dart';

/// Tela 04: o brinde em sorteio agora, se o atleta está nele, e os já
/// sorteados.
class PrizeDrawLiveSection extends StatelessWidget {
  const PrizeDrawLiveSection({
    super.key,
    required this.draw,
    required this.entry,
  });

  final PrizeDraw draw;
  final PrizeDrawEntry? entry;

  @override
  Widget build(BuildContext context) {
    final current = currentLivePrize(draw);
    final history = drawnAwards(draw);
    final mine = entry;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (current != null) _NowDrawing(draw: draw, prize: current),
        if (current != null && mine != null && mine.isIn(current.id)) ...[
          const SizedBox(height: 12),
          _YouAreIn(entry: mine),
        ],
        if (history.isNotEmpty) ...[
          const SizedBox(height: 18),
          const PrizeSectionLabel('Já sorteados'),
          const SizedBox(height: 8),
          for (final item in history) _DrawnRow(item: item),
        ],
      ],
    );
  }
}

class _NowDrawing extends StatelessWidget {
  const _NowDrawing({required this.draw, required this.prize});

  final PrizeDraw draw;
  final Prize prize;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final position = livePrizePosition(draw, prize);
    final total = draw.publishedPrizes.length;
    return PrizeCard(
      highlight: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PrizeSectionLabel('Sorteando agora · brinde $position de $total'),
          const SizedBox(height: 10),
          Row(
            children: [
              PrizeImage(imageUrl: prize.imageUrl, size: 56),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  prize.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.soraRegular(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: colors.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${draw.entrantsOf(prize.id)} atletas na lista deste brinde',
            style: AppTypography.bodyS.copyWith(color: colors.onSurfaceMuted),
          ),
        ],
      ),
    );
  }
}

class _YouAreIn extends StatelessWidget {
  const _YouAreIn({required this.entry});

  final PrizeDrawEntry entry;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return PrizeCard(
      child: Row(
        children: [
          Icon(Icons.person_pin_circle_outlined, color: colors.brandText),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Você está neste brinde',
                  style: AppTypography.soraRegular(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: colors.onSurface,
                  ),
                ),
                Text(
                  'Número ${formatLuckyNumber(entry.luckyNumber)} · fique '
                  'por perto da mesa',
                  style: AppTypography.bodyS.copyWith(
                    color: colors.onSurfaceMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DrawnRow extends StatelessWidget {
  const _DrawnRow({required this.item});

  final DrawnAward item;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final award = item.award;
    final tone = switch (award.status) {
      PrizeAwardStatus.delivered => colors.win,
      PrizeAwardStatus.pending => colors.pending,
      _ => colors.onSurfaceMuted,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          _Initials(name: award.displayName),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${award.displayName} · '
                  '${formatLuckyNumber(award.luckyNumber)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.soraRegular(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: colors.onSurface,
                  ),
                ),
                Text(
                  item.prize.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodyS.copyWith(
                    color: colors.onSurfaceMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            awardStatusLabel(award.status),
            style: AppTypography.mono(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: tone,
            ),
          ),
        ],
      ),
    );
  }
}

class _Initials extends StatelessWidget {
  const _Initials({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final parts = name.split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    final initials = parts.take(2).map((p) => p[0].toUpperCase()).join();
    return CircleAvatar(
      radius: 17,
      backgroundColor: AppColors.brand.withValues(alpha: 0.18),
      child: Text(
        initials,
        style: AppTypography.soraRegular(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: context.themeColors.brandText,
        ),
      ),
    );
  }
}
