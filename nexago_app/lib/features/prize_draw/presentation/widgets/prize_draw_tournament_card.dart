import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../application/prize_draw_providers.dart';
import '../../domain/prize_draw.dart';
import '../../domain/prize_draw_labels.dart';
import '../../domain/prize_draw_logic.dart';
import 'prize_draw_atoms.dart';
import 'prize_draw_buttons.dart';

/// Tela 01: card "Sorteio de brindes" no detalhe do torneio. Some por
/// completo sem sorteio ou sem brinde publicado.
class PrizeDrawTournamentCard extends ConsumerWidget {
  const PrizeDrawTournamentCard({super.key, required this.tournamentId});

  final String tournamentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draw = ref.watch(prizeDrawProvider(tournamentId)).valueOrNull;
    if (draw == null || !shouldShowPrizeDrawCard(draw)) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      child: PrizeDrawHeroCard(
        draw: draw,
        onOpen: () => context.pushNamed(
          AppRouteNames.tournamentPrizeDraw,
          pathParameters: {'tournamentId': tournamentId},
        ),
      ),
    );
  }
}

/// O card em si, sem leitura (testável com um [PrizeDraw] pronto).
class PrizeDrawHeroCard extends StatelessWidget {
  const PrizeDrawHeroCard(
      {super.key, required this.draw, required this.onOpen});

  final PrizeDraw draw;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final prizes = draw.publishedPrizes;
    final drawAt = draw.drawAt;
    final live = draw.status == PrizeDrawStatus.live;
    final closed = draw.status == PrizeDrawStatus.closed;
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
            children: [
              Icon(Icons.card_giftcard_rounded,
                  size: 18, color: colors.brandText),
              const SizedBox(width: 6),
              Expanded(
                child: PrizeSectionLabel(
                  drawAt == null
                      ? 'Sorteio de brindes'
                      : 'Sorteio de brindes · ${drawAtLabel(drawAt)}',
                ),
              ),
              if (live)
                const PrizeTag(label: 'Ao vivo', tone: PrizeTagTone.live),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            closed ? 'Sorteio encerrado' : prizeDrawHeadline(prizes.length),
            style: AppTypography.soraRegular(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              height: 1.15,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            closed
                ? 'Veja quem levou cada brinde.'
                : 'Entre na lista em um toque. O sorteio acontece ao vivo na '
                    'arena e aqui no app.',
            style: AppTypography.bodyS.copyWith(
              color: colors.onSurfaceMuted,
              height: 1.45,
            ),
          ),
          if (!closed) ...[
            const SizedBox(height: 10),
            Text(
              prizeDrawEligibilitySummary(prizes),
              style: AppTypography.mono(
                fontSize: 11,
                letterSpacing: 0.6,
                color: colors.onSurfaceMuted,
              ),
            ),
          ],
          const SizedBox(height: 14),
          PrizePrimaryButton(
            key: const Key('prize-draw-open'),
            label: switch (draw.status) {
              PrizeDrawStatus.live => 'Acompanhar o sorteio',
              PrizeDrawStatus.closed => 'Ver resultado',
              _ => 'Ver brindes e participar',
            },
            onPressed: onOpen,
          ),
        ],
      ),
    );
  }
}
