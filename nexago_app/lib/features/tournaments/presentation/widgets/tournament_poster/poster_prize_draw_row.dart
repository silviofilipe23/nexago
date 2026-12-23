import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/router/routes.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../prize_draw/application/prize_draw_providers.dart';
import '../../../../prize_draw/domain/prize_draw.dart';
import '../../../../prize_draw/domain/prize_draw_labels.dart';
import '../../../../prize_draw/domain/prize_draw_logic.dart';
import 'poster_atoms.dart';
import 'poster_link_row.dart';

/// "Sorteio às 18:00": abre a tela do sorteio. Some sem sorteio publicado.
///
/// Traz o próprio respiro de seção em cima ([AppSpacing.sectionGap]): quem
/// monta a página não sabe se há sorteio, e assim não sobra buraco.
class PosterPrizeDrawRow extends ConsumerWidget {
  const PosterPrizeDrawRow({super.key, required this.tournamentId});

  final String tournamentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draw = ref.watch(prizeDrawProvider(tournamentId)).valueOrNull;
    if (draw == null || !shouldShowPrizeDrawCard(draw)) {
      return const SizedBox.shrink();
    }

    final title = _titleOf(draw);
    final subtitle = _subtitleOf(draw, DateTime.now());
    void open() => context.pushNamed(
      AppRouteNames.tournamentPrizeDraw,
      pathParameters: {'tournamentId': tournamentId},
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenH,
        AppSpacing.sectionGap,
        AppSpacing.screenH,
        0,
      ),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: PosterPressable(
                onTap: open,
                semanticLabel: '$title. $subtitle',
                child: PosterOpenRowTitles(title: title, subtitle: subtitle),
              ),
            ),
          ),
          const SizedBox(width: 12),
          PosterPillButton(
            label: draw.status == PrizeDrawStatus.closed
                ? 'Ver resultado'
                : 'Ver sorteio',
            primary: false,
            height: 44,
            onTap: open,
          ),
        ],
      ),
    );
  }
}

String _titleOf(PrizeDraw draw) {
  if (draw.status == PrizeDrawStatus.live) return 'Sorteio ao vivo';
  if (draw.status == PrizeDrawStatus.closed) return 'Sorteio encerrado';
  final drawAt = draw.drawAt;
  if (drawAt == null) return 'Sorteio de brindes';
  // `drawAtLabel` = "Sáb · 18:00", já no fuso do aparelho.
  return 'Sorteio às ${drawAtLabel(drawAt).split(' · ').last}';
}

/// "Hoje, com 3 brindes", "Sáb, 05/12, com 3 brindes".
String _subtitleOf(PrizeDraw draw, DateTime now) {
  if (draw.status == PrizeDrawStatus.closed) {
    return 'Veja quem levou cada brinde';
  }
  final count = draw.publishedPrizes.length;
  final drawAt = draw.drawAt?.toLocal();
  if (drawAt == null || draw.status == PrizeDrawStatus.live) {
    return prizeDrawHeadline(count);
  }
  final prizes = count == 1 ? '1 brinde' : '$count brindes';
  if (DateUtils.isSameDay(drawAt, now)) return 'Hoje, com $prizes';
  final weekday = drawAtLabel(drawAt).split(' · ').first;
  final day = '${drawAt.day}'.padLeft(2, '0');
  final month = '${drawAt.month}'.padLeft(2, '0');
  return '$weekday, $day/$month, com $prizes';
}
