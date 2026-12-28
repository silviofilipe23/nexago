import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/features/tournaments/domain/compete_hub_providers.dart';
import 'package:nexago_app/features/tournaments/domain/hub_mosaic/hub_mosaic_tournaments_view.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_providers.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_shortcut.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_tile.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_tournaments_backdrop.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_tournaments_headline.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_tournaments_strip.dart';

/// Recuo da faixa dentro da peça e respiro entre ela e o número.
const double _stripInset = 8;
const double _headlineGap = 10;

/// Acima disto o texto não cabe nas alturas fixas do mosaico.
const double _maxTextScale = 1.3;

/// Peça "Torneios e ligas" do mosaico do Hub: inscrições abertas, jogos ao
/// vivo e a faixa que desliza entre os torneios da prévia.
class HubMosaicTournamentsTile extends ConsumerWidget {
  const HubMosaicTournamentsTile(
      {super.key, this.density = HubMosaicDensity.regular});

  final HubMosaicDensity density;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Direto da lista, não de `discoveryLiveStatsProvider`: lá o carregamento
    // vira lista vazia e a peça diria "nada aberto" por um instante.
    final tournaments = ref.watch(discoveryTournamentsProvider);
    final view = HubMosaicTournamentsView.from(
      tournaments: tournaments.valueOrNull,
      preview: ref.watch(competeHubTournamentPreviewProvider),
      isLoading: tournaments.isLoading,
      now: DateTime.now(),
    );
    final palette = HubMosaicPalette.of(context);

    return HubMosaicTile(
      name: 'Torneios e ligas',
      semanticsLabel: view.semanticsLabel,
      height: HubMosaicMetrics.tournamentsTileHeight(density),
      color: hubMosaicTournamentsBase,
      backdrop: const HubMosaicTournamentsBackdrop(),
      accent: palette.orange,
      moreColor: palette.onPhoto,
      onTap: () => context.pushNamed(AppRouteNames.tournamentDiscoveryList),
      shortcuts: _shortcuts(context, view, palette),
      child: ExcludeSemantics(
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: _maxTextScale,
          child: _TournamentsContent(view: view, density: density),
        ),
      ),
    );
  }

  List<HubMosaicShortcut> _shortcuts(
    BuildContext context,
    HubMosaicTournamentsView view,
    HubMosaicPalette palette,
  ) {
    final liveId = view.onlyLiveTournamentId;
    return [
      if (liveId != null)
        HubMosaicShortcut(
          label: 'Ao vivo agora',
          icon: Icons.sensors_rounded,
          value: view.liveMatchesShort,
          valueColor: palette.live,
          onTap: () => _openTournament(context, liveId),
        ),
      HubMosaicShortcut(
        label: 'Meus torneios',
        icon: Icons.person_outline_rounded,
        onTap: () => context.pushNamed(AppRouteNames.myTournaments),
      ),
      HubMosaicShortcut(
        label: 'Buscar torneio ou liga',
        icon: Icons.search_rounded,
        onTap: () => context.pushNamed(
          AppRouteNames.tournamentDiscoveryList,
          queryParameters: const {'search': '1'},
        ),
      ),
    ];
  }
}

void _openTournament(BuildContext context, String tournamentId) {
  context.pushNamed(
    AppRouteNames.tournamentDetail,
    pathParameters: {'tournamentId': tournamentId},
  );
}

class _TournamentsContent extends StatelessWidget {
  const _TournamentsContent({required this.view, required this.density});

  final HubMosaicTournamentsView view;
  final HubMosaicDensity density;

  bool get _isCompact => density == HubMosaicDensity.compact;

  @override
  Widget build(BuildContext context) {
    final items = view.items;
    final hasStrip = items.isNotEmpty || view.isLoading;
    final belowHeadline = hasStrip
        ? _stripInset + HubMosaicTournamentsStripFrame.height
        : HubMosaicMetrics.tilePadH;

    return Stack(
      children: [
        if (_isCompact)
          Positioned(
            left: HubMosaicMetrics.tilePadH,
            right: HubMosaicMetrics.moreButtonSize,
            top: 0,
            // Sem faixa, o cabeçalho desce para o meio da peça.
            bottom: hasStrip ? belowHeadline : 0,
            child: HubMosaicTournamentsCompactHeader(view: view),
          )
        else ...[
          const Positioned(
            left: 16,
            right: HubMosaicMetrics.moreButtonSize,
            top: HubMosaicMetrics.tilePadTop,
            child: HubMosaicTournamentsTitle(),
          ),
          Positioned(
            left: HubMosaicMetrics.tilePadH,
            right: HubMosaicMetrics.tilePadH,
            bottom: belowHeadline + (hasStrip ? _headlineGap : 0),
            height: 66,
            child: HubMosaicTournamentsHeadline(view: view),
          ),
        ],
        if (hasStrip)
          Positioned(
            left: _stripInset,
            right: _stripInset,
            bottom: _stripInset,
            child: HubMosaicTournamentsStripFrame(
              child: items.isEmpty
                  ? null
                  : HubMosaicTournamentsStrip(
                      items: items,
                      onOpen: (item) => _openTournament(context, item.id),
                    ),
            ),
          ),
      ],
    );
  }
}
