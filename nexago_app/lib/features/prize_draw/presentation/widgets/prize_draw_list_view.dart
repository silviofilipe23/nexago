import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/prize_draw.dart';
import '../../domain/prize_draw_entry.dart';
import '../../domain/prize_draw_labels.dart';
import '../../domain/prize_draw_logic.dart';
import '../../domain/prize_draw_results.dart';
import 'lucky_number_card.dart';
import 'prize_draw_atoms.dart';
import 'prize_draw_buttons.dart';
import 'prize_draw_live_section.dart';
import 'prize_tile.dart';
import 'package:nexago_app/core/layout/nexa_content_width.dart';

/// Callbacks da lista de brindes (a página decide o que cada um faz).
class PrizeListCallbacks {
  const PrizeListCallbacks({
    required this.onJoin,
    required this.onLeave,
    required this.onOpenRequirements,
    required this.onOpenCategories,
    required this.onOpenWin,
  });

  final void Function(List<String> prizeIds) onJoin;
  final ValueChanged<String> onLeave;
  final ValueChanged<String> onOpenRequirements;
  final VoidCallback onOpenCategories;
  final VoidCallback onOpenWin;
}

/// Telas 02, 03 e 04: ao vivo, avisos de prêmio perdido, número da sorte,
/// "participar de todos" e os brindes.
class PrizeDrawListView extends StatelessWidget {
  const PrizeDrawListView({
    super.key,
    required this.draw,
    required this.entry,
    required this.isRegistered,
    required this.busyPrizeIds,
    required this.callbacks,
  });

  final PrizeDraw draw;
  final PrizeDrawEntry? entry;
  final bool isRegistered;
  final Set<String> busyPrizeIds;
  final PrizeListCallbacks callbacks;

  @override
  Widget build(BuildContext context) {
    final prizes = draw.publishedPrizes;
    final oneTap = oneTapJoinablePrizeIds(
      draw: draw,
      entry: entry,
      isRegistered: isRegistered,
    );
    final mine = entry;
    final lostWins = myPrizeWins(draw, mine).where((w) => !w.isStanding);
    final joinedCount = mine?.prizeIds.length ?? 0;
    const gap = SizedBox(height: 12);

    return NexaReadableInset(
        builder: (context, inset) => ListView(
              padding: EdgeInsets.fromLTRB(20 + inset, 4, 20 + inset, 32),
              children: [
                if (draw.status == PrizeDrawStatus.live) ...[
                  PrizeDrawLiveSection(draw: draw, entry: mine),
                  const SizedBox(height: 18),
                ],
                for (final lost in lostWins) ...[
                  PrizeNotice(
                    icon: Icons.error_outline_rounded,
                    tone: context.themeColors.live,
                    text: lostWinMessage(lost.award.status, lost.prize.name),
                  ),
                  gap,
                ],
                if (draw.status == PrizeDrawStatus.closed) ...[
                  const PrizeNotice(
                    icon: Icons.flag_outlined,
                    text: 'Sorteio encerrado. Obrigado por participar!',
                  ),
                  gap,
                ],
                if (mine != null &&
                    joinedCount > 0 &&
                    mine.luckyNumber > 0) ...[
                  LuckyNumberCard(
                    luckyNumber: mine.luckyNumber,
                    prizeCount: joinedCount,
                  ),
                  gap,
                ],
                if (prizeDrawAcceptsEntries(draw)) ...[
                  _JoinAllButton(
                    prizeIds: oneTap,
                    busy: oneTap.any(busyPrizeIds.contains),
                    onJoin: callbacks.onJoin,
                  ),
                  gap,
                ],
                for (final prize in prizes) ...[
                  PrizeTile(
                    prize: prize,
                    entrants: draw.entrantsOf(prize.id),
                    busy: busyPrizeIds.contains(prize.id),
                    state: prizeTileState(
                      draw: draw,
                      prize: prize,
                      entry: mine,
                      isRegistered: isRegistered,
                    ),
                    onJoin: () => callbacks.onJoin([prize.id]),
                    onLeave: () => callbacks.onLeave(prize.id),
                    onOpenRequirements: () =>
                        callbacks.onOpenRequirements(prize.id),
                    onOpenCategories: callbacks.onOpenCategories,
                    onOpenWin: callbacks.onOpenWin,
                  ),
                  gap,
                ],
                if (joinedCount > 0 && prizeDrawAcceptsEntries(draw))
                  _Hint('Sair de um brinde: toque em Participando.'),
                _Hint(
                  rulesFootnote(
                    draw.rules,
                    anyRequirements: prizes.any((p) => p.hasRequirements),
                  ),
                ),
              ],
            ));
  }
}

class _JoinAllButton extends StatelessWidget {
  const _JoinAllButton({
    required this.prizeIds,
    required this.busy,
    required this.onJoin,
  });

  final List<String> prizeIds;
  final bool busy;
  final void Function(List<String> prizeIds) onJoin;

  @override
  Widget build(BuildContext context) {
    final label = joinAllLabel(prizeIds.length);
    if (prizeIds.isEmpty) {
      return PrizeGhostButton(
        key: const Key('prize-join-all'),
        label: label,
        icon: Icons.check_rounded,
        onPressed: null,
      );
    }
    return PrizePrimaryButton(
      key: const Key('prize-join-all'),
      label: label,
      busy: busy,
      onPressed: () => onJoin(prizeIds),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    if (text.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 6),
      child: Text(
        text,
        style: AppTypography.bodyS.copyWith(
          color: context.themeColors.onSurfaceMuted,
          height: 1.45,
        ),
      ),
    );
  }
}
