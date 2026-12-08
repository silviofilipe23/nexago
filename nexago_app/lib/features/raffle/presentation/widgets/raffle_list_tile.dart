import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../prize_draw/presentation/widgets/prize_draw_atoms.dart';
import '../../domain/raffle.dart';
import '../../domain/raffle_labels.dart';
import '../../domain/raffle_logic.dart';

/// Um sorteio na lista: foto, título, resumo, o status e a modalidade
/// ("Todo mundo" ou "Inscrição").
class RaffleListTile extends StatelessWidget {
  const RaffleListTile({super.key, required this.raffle, required this.onTap});

  final Raffle raffle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Material(
      color: colors.surfaceCard,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('raffle-tile-${raffle.id}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              PrizeImage(imageUrl: raffleCoverImage(raffle), size: 64),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      raffle.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.soraRegular(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      raffleSummaryLabel(raffle),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyS.copyWith(
                        color: colors.onSurfaceMuted,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        PrizeTag(
                          label: raffleStatusLabel(raffle.status),
                          tone: raffle.status == RaffleStatus.open
                              ? PrizeTagTone.open
                              : PrizeTagTone.neutral,
                        ),
                        PrizeTag(
                          key: ValueKey('raffle-mode-${raffle.id}'),
                          label: raffleEntryModeLabel(raffle.entryMode),
                          tone: raffle.isEveryone
                              ? PrizeTagTone.registered
                              : PrizeTagTone.neutral,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: colors.onSurfaceMuted),
            ],
          ),
        ),
      ),
    );
  }
}
