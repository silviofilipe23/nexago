import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/features/ranking/domain/ranking_list_models.dart';
import 'package:nexago_app/features/ranking/domain/ranking_providers.dart';
import 'package:nexago_app/features/tournaments/domain/compete_hub_providers.dart';
import 'package:nexago_app/features/tournaments/domain/team_discover_models.dart';
import 'package:nexago_app/features/tournaments/domain/team_discover_providers.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_avatar.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_extra_layout.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_extra_prepared_route.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_shortcut.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_teams_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_tile.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_tile_title.dart';

/// Peça "Equipes" do mosaico do Hub: até duas equipes da prévia, como pares
/// de avatares com o esporte embaixo. Sem prévia, a descrição de sempre.
class HubMosaicTeamsTile extends ConsumerStatefulWidget {
  const HubMosaicTeamsTile(
      {super.key, this.density = HubMosaicDensity.regular});

  final HubMosaicDensity density;

  @override
  ConsumerState<HubMosaicTeamsTile> createState() => _HubMosaicTeamsTileState();
}

class _HubMosaicTeamsTileState extends ConsumerState<HubMosaicTeamsTile>
    with HubMosaicExtraSeen {
  @override
  Widget build(BuildContext context) {
    final palette = HubMosaicPalette.of(context);
    final teams = hubMosaicTeamViews(
      wasSeen(context)
          ? ref.watch(competeHubTeamDiscoverPreviewProvider).valueOrNull
          : null,
    );
    return HubMosaicTile(
      name: 'Equipes',
      semanticsLabel: hubMosaicTeamsSemanticsLabel(teams),
      height: HubMosaicMetrics.smallHeight(widget.density),
      accent: palette.blue,
      onTap: _openDiscover,
      shortcuts: [
        HubMosaicShortcut(
          label: 'Mais próximas',
          icon: Icons.place_outlined,
          onTap: _openNearest,
        ),
        HubMosaicShortcut(
          label: 'Ranking de equipes',
          icon: Icons.leaderboard_outlined,
          onTap: _openTeamRanking,
        ),
        // A tela abre com o campo de busca no topo.
        HubMosaicShortcut(
          label: 'Buscar equipe',
          icon: Icons.search_rounded,
          onTap: _openDiscover,
        ),
      ],
      child: _TeamsContent(teams: teams, density: widget.density),
    );
  }

  void _openDiscover() => context.pushNamed(AppRouteNames.teamDiscover);

  /// Espera a primeira página: trocar a ordem recarrega a lista, e as duas
  /// cargas correriam juntas.
  void _openNearest() => openHubMosaicPreparedRoute<TeamDiscoverState>(
        context,
        routeName: AppRouteNames.teamDiscover,
        provider: teamDiscoverProvider,
        isReady: (state) => !state.isLoading,
        prepare: (container) => container
            .read(teamDiscoverProvider.notifier)
            .setSort(TeamDiscoverSort.proximity),
      );

  /// O filtro do ranking vive a sessão inteira: é o mesmo segmento
  /// Equipes/Atletas da tela, já virado.
  void _openTeamRanking() {
    final filter = ref.read(rankingPageFilterProvider.notifier);
    filter.state = filter.state.copyWith(mode: RankingListMode.teams);
    context.pushNamed(AppRouteNames.athleteRanking);
  }
}

class _TeamsContent extends StatelessWidget {
  const _TeamsContent({required this.teams, required this.density});

  final List<HubMosaicTeamView> teams;
  final HubMosaicDensity density;

  @override
  Widget build(BuildContext context) {
    final palette = HubMosaicPalette.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        HubMosaicMetrics.tilePadH,
        HubMosaicMetrics.tilePadTop,
        6,
        density == HubMosaicDensity.compact ? 7 : 11,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: hubMosaicTitleMoreInset + 8),
            child: HubMosaicTileTitle(
              icon: Icons.join_inner_rounded,
              label: 'Equipes',
              iconColor: palette.blue,
              textColor: palette.ink,
            ),
          ),
          Expanded(
            child: teams.isEmpty
                ? Align(
                    alignment: Alignment.bottomLeft,
                    child: HubMosaicExtraFittedText(
                      hubMosaicTeamsDescription,
                      style: AppTypography.soraRegular(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: palette.inkMuted,
                        letterSpacing: -0.2,
                        height: 16 / 12,
                      ),
                    ),
                  )
                : _TeamsRow(teams: teams, density: density),
          ),
        ],
      ),
    );
  }
}

/// Equipes lado a lado enquanto toda legenda couber inteira; senão, só a
/// primeira, com a linha toda para ela.
class _TeamsRow extends StatelessWidget {
  const _TeamsRow({required this.teams, required this.density});

  final List<HubMosaicTeamView> teams;
  final HubMosaicDensity density;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final share = constraints.maxWidth / teams.length - _Caption.gap;
          final allFit = teams.every(
            (team) => _Caption.widthOf(context, team.caption) <= share,
          );
          final shown = allFit ? teams : teams.take(1);
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final team in shown)
                Expanded(child: _Team(team: team, density: density)),
            ],
          );
        },
      );
}

class _Team extends StatelessWidget {
  const _Team({required this.team, required this.density});

  final HubMosaicTeamView team;
  final HubMosaicDensity density;

  @override
  Widget build(BuildContext context) {
    final compact = density == HubMosaicDensity.compact;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.bottomLeft,
            child: HubMosaicAvatarStack(
              people: team.people,
              density: density,
              overlap: compact ? 6 : 10,
            ),
          ),
        ),
        SizedBox(height: compact ? 2 : 5),
        Padding(
          padding: const EdgeInsets.only(right: _Caption.gap),
          child: _Caption(team.caption),
        ),
      ],
    );
  }
}

/// O esporte da equipe. Sem largura para ele nem na linha inteira, a letra
/// encolhe até [_minFontSize]; só depois disso corta.
class _Caption extends StatelessWidget {
  const _Caption(this.text);

  final String text;

  /// Respiro até a equipe do lado.
  static const double gap = 4;
  static const double _minFontSize = 10;

  static TextStyle _style(BuildContext context) => AppTypography.soraRegular(
        fontSize: 11,
        fontWeight:
            MediaQuery.boldTextOf(context) ? FontWeight.bold : FontWeight.w600,
        color: HubMosaicPalette.of(context).inkMuted,
        letterSpacing: -0.5,
        height: 16 / 11,
      );

  /// Largura de [text] numa linha, na letra que a pessoa usa.
  static double widthOf(BuildContext context, String text) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: DefaultTextStyle.of(context).style.merge(_style(context)),
      ),
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  @override
  Widget build(BuildContext context) {
    final style = _style(context);
    final fontSize =
        MediaQuery.textScalerOf(context).scale(style.fontSize ?? _minFontSize);
    return LayoutBuilder(
      builder: (context, constraints) {
        final fit = constraints.maxWidth / widthOf(context, text);
        final shrink = fit.clamp(_minFontSize / fontSize, 1.0);
        return Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textScaler: shrink < 1 ? TextScaler.noScaling : null,
          style: shrink < 1
              ? style.copyWith(
                  fontSize: fontSize * shrink,
                  letterSpacing: (style.letterSpacing ?? 0) * shrink,
                )
              : style,
        );
      },
    );
  }
}
