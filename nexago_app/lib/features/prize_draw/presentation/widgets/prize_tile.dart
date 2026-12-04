import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/prize_draw.dart';
import '../../domain/prize_draw_labels.dart';
import '../../domain/prize_draw_logic.dart';
import 'prize_draw_atoms.dart';
import 'prize_draw_buttons.dart';

/// Um brinde na lista (telas 02 e 03): foto, nome, unidades e lista,
/// etiquetas e a ação do estado.
class PrizeTile extends StatelessWidget {
  const PrizeTile({
    super.key,
    required this.prize,
    required this.state,
    required this.entrants,
    required this.onJoin,
    required this.onLeave,
    required this.onOpenRequirements,
    required this.onOpenCategories,
    required this.onOpenWin,
    this.busy = false,
  });

  final Prize prize;
  final PrizeTileState state;
  final int entrants;
  final bool busy;
  final VoidCallback onJoin;
  final VoidCallback onLeave;
  final VoidCallback onOpenRequirements;
  final VoidCallback onOpenCategories;
  final VoidCallback onOpenWin;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final locked = state == PrizeTileState.locked;
    return PrizeCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Opacity(
                opacity: locked ? 0.55 : 1,
                child: PrizeImage(imageUrl: prize.imageUrl),
              ),
              const SizedBox(width: 12),
              Expanded(child: _PrizeInfo(prize: prize, entrants: entrants)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _PrizeTags(prize: prize)),
              const SizedBox(width: 8),
              _action(),
            ],
          ),
          if (locked) ...[
            const SizedBox(height: 10),
            const PrizeNotice(
              icon: Icons.lock_outline_rounded,
              text: 'Este brinde é só para quem está inscrito no torneio com '
                  'pagamento confirmado.',
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: onOpenCategories,
                style: TextButton.styleFrom(
                  foregroundColor: colors.brandText,
                  padding: EdgeInsets.zero,
                ),
                child: const Text('Ver categorias e me inscrever'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _action() => switch (state) {
        PrizeTileState.open => PrizePrimaryButton(
            key: ValueKey('prize-join-${prize.id}'),
            label: 'Participar',
            compact: true,
            busy: busy,
            onPressed: onJoin,
          ),
        PrizeTileState.needsRequirements => PrizePrimaryButton(
            key: ValueKey('prize-requirements-${prize.id}'),
            label: 'Ver requisitos',
            compact: true,
            onPressed: onOpenRequirements,
          ),
        PrizeTileState.joined => PrizeGhostButton(
            key: ValueKey('prize-leave-${prize.id}'),
            label: 'Participando',
            icon: Icons.check_rounded,
            compact: true,
            busy: busy,
            onPressed: onLeave,
          ),
        PrizeTileState.won => PrizePrimaryButton(
            key: ValueKey('prize-won-${prize.id}'),
            label: 'Você ganhou',
            icon: Icons.emoji_events_rounded,
            compact: true,
            onPressed: onOpenWin,
          ),
        PrizeTileState.locked =>
          const Icon(Icons.lock_outline_rounded, size: 18),
        PrizeTileState.closed => const SizedBox.shrink(),
      };
}

class _PrizeInfo extends StatelessWidget {
  const _PrizeInfo({required this.prize, required this.entrants});

  final Prize prize;
  final int entrants;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final sponsor = sponsorLabel(prize);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          prize.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.soraRegular(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: colors.onSurface,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          prizeMetaLabel(prize, entrants),
          style: AppTypography.bodyS.copyWith(color: colors.onSurfaceMuted),
        ),
        if (sponsor != null)
          Text(
            sponsor,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.bodyS.copyWith(color: colors.onSurfaceMuted),
          ),
      ],
    );
  }
}

class _PrizeTags extends StatelessWidget {
  const _PrizeTags({required this.prize});

  final Prize prize;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        PrizeTag(
          label: eligibilityLabel(prize.eligibility),
          tone: prize.eligibility == PrizeEligibility.all
              ? PrizeTagTone.open
              : PrizeTagTone.registered,
        ),
        if (prize.hasRequirements)
          PrizeTag(
            label: requirementCountLabel(prize.requirements.length),
            tone: PrizeTagTone.neutral,
          ),
      ],
    );
  }
}
