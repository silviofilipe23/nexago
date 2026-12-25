import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../domain/predictions/ranking/prediction_ranking_view.dart';
import 'ranking_metrics.dart';
import 'ranking_palette.dart';
import 'ranking_stage_backdrop.dart';
import 'ranking_stage_fit.dart';
import 'ranking_stage_layout.dart';
import 'ranking_stage_lineup.dart';
import 'ranking_stage_lineup_metrics.dart';
import 'ranking_step_column.dart';

/// O palco: três degraus (ou três vagas, antes do primeiro resultado) sobre a
/// foto da tela. Ocupa toda a altura que recebe.
///
/// É refeito a cada quadro da rolagem: aqui só mudam posição e transparência;
/// os textos ficam guardados em [RankingStageMemo].
class RankingStage extends StatelessWidget {
  const RankingStage({
    super.key,
    required this.view,
    required this.collapse,
    required this.topInset,
    required this.onOpenPerson,
    this.onShowLineup,
  });

  final PredictionRankingView view;

  /// 0 = palco em repouso; 1 = encolhido na faixa.
  final double collapse;

  /// Do alto do widget até a base da barra do topo (que é desenhada por cima,
  /// por outro widget). O conteúdo do palco começa abaixo disso.
  final double topInset;

  /// Toque num degrau ou num rosto da faixa: recebe o `userId`.
  final ValueChanged<String> onOpenPerson;

  /// Largada: toque em "12 atletas já estão dentro".
  final VoidCallback? onShowLineup;

  static const double _maxTextScale = 1.3;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: _maxTextScale,
    child: RepaintBoundary(
      child: ClipRect(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isLineup = view.phase == PredictionRankingPhase.lineup;
            final layout = RankingStageLayout(
              size: constraints.biggest,
              topInset: topInset,
              collapse: collapse,
              lineup: isLineup,
            );
            return Stack(
              fit: StackFit.expand,
              clipBehavior: Clip.none,
              children: [
                RankingStageScrim(
                  height: rankingScrimHeight(
                    topInset: topInset,
                    body: layout.restBody,
                  ),
                  closing: layout.closing,
                  lineup: isLineup,
                ),
                ...isLineup
                    ? _lineupLayers(context, layout)
                    : _standingsLayers(context, layout),
              ],
            );
          },
        ),
      ),
    ),
  );

  List<Widget> _lineupLayers(BuildContext context, RankingStageLayout layout) {
    final lineup = view.lineup;
    if (lineup == null) return const [];
    final metrics = RankingLineupMetrics(
      layout: layout,
      textScale: MediaQuery.textScalerOf(context).scale(1),
      bodyLines: '\n'.allMatches(lineup.body).length + 1,
      hasPeople: lineup.insideLabel.isNotEmpty,
    );
    final beamBottom = topInset + metrics.blockTop;
    return [
      RankingStageBeam(
        bottom: beamBottom,
        height: beamBottom,
        opacity: layout.lineupFade,
        color: RankingPalette.vacantBeam,
      ),
      RankingStageFade(
        opacity: layout.lineupFade,
        child: RankingStageLineup(
          lineup: lineup,
          metrics: metrics,
          onShowLineup: onShowLineup,
        ),
      ),
    ];
  }

  /// Quanto o facho entra no tampo do 1º.
  static const double _beamOverlap = 6;

  List<Widget> _standingsLayers(
    BuildContext context,
    RankingStageLayout layout,
  ) {
    final fit = RankingStageFit(
      layout: layout,
      podium: view.podium,
      textScale: MediaQuery.textScalerOf(context).scale(1),
    );
    final blockTop = layout.spot(place: 1, tier: 0).blockTop;
    return [
      RankingStageBeam(
        bottom: blockTop + _beamOverlap,
        height:
            topInset +
            layout.restBody -
            layout.stepHeight(0).roundToDouble() +
            _beamOverlap,
        opacity: layout.beam,
      ),
      Positioned(
        left: layout.contentLeft + RankingMetrics.gutter,
        width: layout.contentWidth - RankingMetrics.gutter * 2,
        top: topInset + fit.titleTop,
        child: RankingStageFade(
          opacity: layout.words,
          child: _Heading(
            title: fit.showTitle ? view.tournamentName : '',
            progress: fit.showProgress ? view.progressLine : '',
          ),
        ),
      ),
      // O 1º por último: o disco e a luz dele passam por cima dos laterais.
      for (final (place, tier, step) in _places().reversed)
        _column(place, tier, step, layout, fit),
    ];
  }

  /// Os três lugares, com a altura de cada um. Lugar vago desce um degrau em
  /// relação ao anterior.
  List<(int, int, PredictionPodiumStep?)> _places() {
    final podium = view.podium;
    final lastTier = podium.isEmpty ? -1 : podium.last.tier;
    return [
      for (var place = 1; place <= _placeCount; place++)
        if (place <= podium.length)
          (place, podium[place - 1].tier, podium[place - 1])
        else
          (
            place,
            math.min(_placeCount - 1, lastTier + place - podium.length),
            null,
          ),
    ];
  }

  static const int _placeCount = 3;

  Widget _column(
    int place,
    int tier,
    PredictionPodiumStep? step,
    RankingStageLayout layout,
    RankingStageFit fit,
  ) {
    final spot = layout.spot(place: place, tier: tier);
    return Positioned(
      key: ValueKey('ranking-place-$place'),
      left: spot.left,
      width: spot.width,
      top: spot.hitTop,
      bottom: 0,
      child: RankingStepColumn(
        place: place,
        step: step,
        spot: spot,
        fit: fit,
        onOpenPerson: onOpenPerson,
      ),
    );
  }
}

/// Nome do torneio e andamento, logo abaixo da barra do topo.
class _Heading extends StatelessWidget {
  const _Heading({required this.title, required this.progress});

  final String title;
  final String progress;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (title.isNotEmpty)
        Semantics(
          header: true,
          sortKey: const OrdinalSortKey(0),
          child: _line(
            title,
            15,
            RankingStageFit.titleLine,
            FontWeight.w700,
            RankingPalette.ink,
            -0.3,
          ),
        ),
      if (progress.isNotEmpty) ...[
        const SizedBox(height: RankingStageFit.lineGap),
        Semantics(
          sortKey: const OrdinalSortKey(0.5),
          child: _line(
            progress,
            13,
            RankingStageFit.progressLine,
            FontWeight.w500,
            RankingPalette.softInk,
            0,
          ),
        ),
      ],
    ],
  );

  Widget _line(
    String text,
    double size,
    double line,
    FontWeight weight,
    Color color,
    double spacing,
  ) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    textAlign: TextAlign.center,
    style: AppTypography.soraRegular(
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: line / size,
      letterSpacing: spacing,
    ),
  );
}
