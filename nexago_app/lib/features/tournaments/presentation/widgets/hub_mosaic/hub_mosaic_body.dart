import 'package:flutter/material.dart';
import 'package:nexago_app/features/athlete/domain/tournament_access_providers.dart';
import 'package:nexago_app/features/athlete/presentation/widgets/athlete_home/athlete_home_tour.dart';
import 'package:nexago_app/features/tournaments/domain/hub_mosaic/hub_mosaic_extras.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_access_banner.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_athletes_tile.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_blog_tile.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_classes_tile.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_extra_tile.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_ranking_tile.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_teams_tile.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_tournaments_tile.dart';

const SizedBox _rowGap = SizedBox(height: HubMosaicMetrics.gap);
const SizedBox _columnGap = SizedBox(width: HubMosaicMetrics.gap);

/// A grade do mosaico: aviso de cadastro (quando há), as seis peças principais
/// e os extras.
///
/// É um `Column`, não uma lista preguiçosa, de propósito: são poucas peças, e
/// o tour da Início e o "Mais N" precisam encontrar a peça que ainda está fora
/// da tela.
class HubMosaicBody extends StatelessWidget {
  const HubMosaicBody({
    super.key,
    required this.density,
    required this.access,
    required this.extras,
    required this.coveredInsets,
    this.extrasKey,
  });

  final HubMosaicDensity density;
  final TournamentAccessState access;
  final List<HubMosaicExtra> extras;

  /// O que o cabeçalho e a doca cobrem da lista: o tour da Início destaca a
  /// peça no vão entre os dois.
  final EdgeInsets coveredInsets;

  /// Marca onde os extras começam, para o "Mais N" da doca rolar até lá.
  final Key? extrasKey;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (HubMosaicAccessBanner.shouldShow(access)) ...[
          HubMosaicAccessBanner(access: access),
          _rowGap,
        ],
        SizedBox(
          height: HubMosaicMetrics.tournamentsTileHeight(density),
          child: AthleteHomeTourAnchor(
            target: AthleteHomeTourTarget.tournaments,
            coveredInsets: coveredInsets,
            child: HubMosaicTournamentsTile(density: density),
          ),
        ),
        _rowGap,
        _RankingAndPeople(density: density, coveredInsets: coveredInsets),
        _rowGap,
        _ClassesAndBlog(density: density, coveredInsets: coveredInsets),
        SizedBox(key: extrasKey, height: 0),
        for (final row in hubMosaicExtraRows(extras)) ...[
          _rowGap,
          _ExtraRow(row: row),
        ],
      ],
    );
  }
}

class _RankingAndPeople extends StatelessWidget {
  const _RankingAndPeople({required this.density, required this.coveredInsets});

  final HubMosaicDensity density;
  final EdgeInsets coveredInsets;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: HubMosaicMetrics.rankingHeight(density),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: AthleteHomeTourAnchor(
              target: AthleteHomeTourTarget.ranking,
              coveredInsets: coveredInsets,
              child: HubMosaicRankingTile(density: density),
            ),
          ),
          _columnGap,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: HubMosaicAthletesTile(density: density)),
                _rowGap,
                Expanded(child: HubMosaicTeamsTile(density: density)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ClassesAndBlog extends StatelessWidget {
  const _ClassesAndBlog({required this.density, required this.coveredInsets});

  final HubMosaicDensity density;
  final EdgeInsets coveredInsets;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: HubMosaicMetrics.mediaHeight(density),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: HubMosaicClassesTile(density: density)),
          _columnGap,
          Expanded(
            child: AthleteHomeTourAnchor(
              target: AthleteHomeTourTarget.blog,
              coveredInsets: coveredInsets,
              child: HubMosaicBlogTile(density: density),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExtraRow extends StatelessWidget {
  const _ExtraRow({required this.row});

  final List<HubMosaicExtra> row;

  @override
  Widget build(BuildContext context) {
    final wide = row.length == 1;
    return SizedBox(
      height: _heightOf(row.first),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, extra) in row.indexed) ...[
            if (index > 0) _columnGap,
            Expanded(
              child: HubMosaicExtraTile(
                key: ValueKey(extra),
                extra: extra,
                wide: wide,
              ),
            ),
          ],
        ],
      ),
    );
  }

  static double _heightOf(HubMosaicExtra extra) => switch (extra) {
        HubMosaicExtra.ladder ||
        HubMosaicExtra.benefitsClub =>
          HubMosaicMetrics.extraTileHeight,
        HubMosaicExtra.raffle => HubMosaicMetrics.raffleTileHeight,
        HubMosaicExtra.organizers => HubMosaicMetrics.organizersTileHeight,
      };
}

/// Linhas dos extras: duas peças seguidas que aceitam dividir ficam lado a
/// lado; as outras ocupam a largura inteira.
List<List<HubMosaicExtra>> hubMosaicExtraRows(List<HubMosaicExtra> extras) {
  final rows = <List<HubMosaicExtra>>[];
  var index = 0;
  while (index < extras.length) {
    final pair = extras.skip(index).take(2).toList(growable: false);
    final shares = pair.length == 2 && pair.every((e) => e.canShareRow);
    rows.add(shares ? pair : [pair.first]);
    index += shares ? 2 : 1;
  }
  return rows;
}

/// `compact` com o aviso de cadastro na tela, ou quando as seis peças
/// principais no tamanho cheio não caberiam entre [contentTop] e [dockTop].
HubMosaicDensity hubMosaicDensityFor({
  required double contentTop,
  required double dockTop,
  required bool showsAccessBanner,
}) {
  if (showsAccessBanner) return HubMosaicDensity.compact;
  const density = HubMosaicDensity.regular;
  final needed = HubMosaicMetrics.tournamentsTileHeight(density) +
      HubMosaicMetrics.rankingHeight(density) +
      HubMosaicMetrics.mediaHeight(density) +
      2 * HubMosaicMetrics.gap;
  // Meio ponto de tolerância: medida de tela vem com arredondamento.
  return contentTop + needed <= dockTop + 0.5
      ? density
      : HubMosaicDensity.compact;
}
