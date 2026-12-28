import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/features/ranking/domain/ranking_list_models.dart';
import 'package:nexago_app/features/ranking/domain/ranking_providers.dart';
import 'package:nexago_app/features/tournaments/domain/hub_mosaic/hub_mosaic_ranking_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_ranking_content.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_shortcut.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_tile.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_tile_title.dart';

/// Topo do degradê da peça com posição: um tom acima do laranja da marca.
const Color _brandGlow = Color(0xFFFF7A30);

/// Acima disto o texto não cabe nas alturas fixas do mosaico.
const double _maxTextScale = 1.3;

/// Peça "Ranking" do mosaico do Hub: laranja cheio com a posição do atleta;
/// neutra, com uma frase, para quem ainda não tem posição.
class HubMosaicRankingTile extends ConsumerWidget {
  const HubMosaicRankingTile(
      {super.key, this.density = HubMosaicDensity.regular});

  final HubMosaicDensity density;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = HubMosaicRankingView.from(
      ref.watch(competeHubUserRankingProvider).valueOrNull,
    );
    final palette = HubMosaicPalette.of(context);
    final hasPosition = view is HubMosaicRankingPosition;

    return HubMosaicTile(
      name: 'Ranking',
      semanticsLabel: view.semanticsLabel,
      height: HubMosaicMetrics.rankingHeight(density),
      gradient: hasPosition
          ? LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [_brandGlow, palette.brandFill],
              stops: const [0, 0.55],
            )
          : null,
      accent: palette.orange,
      moreColor: hasPosition ? palette.onBrand : null,
      onTap: () => _openAthleteRanking(context, ref),
      shortcuts: _shortcuts(context, ref, view),
      child: ExcludeSemantics(
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: _maxTextScale,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Positioned(
                left: HubMosaicMetrics.tilePadH,
                right: HubMosaicMetrics.moreButtonSize,
                top: HubMosaicMetrics.tilePadTop,
                child: HubMosaicTileTitle(
                  icon: Icons.leaderboard_outlined,
                  label: 'Ranking',
                  iconColor: hasPosition ? palette.onBrand : palette.orange,
                  textColor: hasPosition ? palette.onBrand : palette.ink,
                ),
              ),
              switch (view) {
                HubMosaicRankingPosition() => HubMosaicRankingPositionContent(
                    view: view,
                    density: density,
                  ),
                HubMosaicRankingMessage() => HubMosaicRankingMessageContent(
                    view: view,
                    density: density,
                  ),
              },
            ],
          ),
        ),
      ),
    );
  }

  /// A peça mostra a posição do atleta, e o filtro do ranking vale pela
  /// sessão: se ficou em equipes, volta para atletas e o resto continua.
  void _openAthleteRanking(BuildContext context, WidgetRef ref) {
    final filter = ref.read(rankingPageFilterProvider.notifier);
    if (filter.state.mode != RankingListMode.athletes) {
      filter.state = filter.state.copyWith(
        mode: RankingListMode.athletes,
        // Formato só existe em equipes, como na troca de modo da própria
        // tela: um "trio" preso esvaziaria a lista de atletas sem explicação.
        format: RankingFormatFilter.all,
      );
    }
    context.pushNamed(AppRouteNames.athleteRanking);
  }

  List<HubMosaicShortcut> _shortcuts(
    BuildContext context,
    WidgetRef ref,
    HubMosaicRankingView view,
  ) {
    final year = ref.watch(rankingSeasonYearProvider);
    return [
      HubMosaicShortcut(
        label: 'Primeiros da temporada',
        icon: Icons.leaderboard_outlined,
        onTap: () {
          // A rota do ranking não recebe recorte: a tela lê este filtro, que
          // pode ter ficado em equipes, em outro ano ou num nível.
          final filter = ref.read(rankingPageFilterProvider.notifier);
          filter.state =
              RankingPageFilter(year: year, sport: filter.state.sport);
          context.pushNamed(AppRouteNames.athleteRanking);
        },
      ),
      // O story é o da temporada: quem só pontuou no ranking geral não está
      // na lista que ele abre.
      if (view is HubMosaicRankingPosition && view.isSeasonMode)
        HubMosaicShortcut(
          label: 'Compartilhar posição',
          icon: Icons.ios_share_rounded,
          onTap: () => context.pushNamed(
            AppRouteNames.athleteRanking,
            queryParameters: {'story': '1', 'ano': '$year'},
          ),
        ),
      HubMosaicShortcut(
        label: 'Como funciona',
        icon: Icons.help_outline_rounded,
        onTap: () => context.pushNamed(
          AppRouteNames.athleteHowItWorks,
          queryParameters: const {'aba': 'ranking'},
        ),
      ),
    ];
  }
}
