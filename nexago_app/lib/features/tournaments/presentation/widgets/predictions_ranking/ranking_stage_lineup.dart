import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../domain/predictions/ranking/prediction_ranking_view.dart';
import '../tournament_podium/podium_motion.dart';
import 'ranking_avatar.dart';
import 'ranking_metrics.dart';
import 'ranking_palette.dart';
import 'ranking_stage_layout.dart';
import 'ranking_stage_lineup_metrics.dart';
import 'ranking_step_block.dart';
import 'ranking_step_column.dart';

/// O palco antes do primeiro resultado: três vagas e quem já entrou.
class RankingStageLineup extends StatelessWidget {
  const RankingStageLineup({
    super.key,
    required this.lineup,
    required this.metrics,
    required this.onShowLineup,
  });

  final PredictionLineup lineup;
  final RankingLineupMetrics metrics;
  final VoidCallback? onShowLineup;

  RankingStageLayout get layout => metrics.layout;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: layout.contentLeft + RankingMetrics.gutter,
          width: layout.contentWidth - RankingMetrics.gutter * 2,
          top: layout.topInset + metrics.titleTop,
          child: _Title(lineup: lineup, metrics: metrics),
        ),
        for (final place in const [3, 2, 1]) _vacancy(place),
        if (lineup.insideLabel.isNotEmpty) ...[
          _shade(),
          Positioned(
            left: layout.contentLeft,
            width: layout.contentWidth,
            top: layout.topInset + metrics.facesTop,
            child: _InsideButton(
              lineup: lineup,
              labelGap: metrics.labelGap,
              onTap: onShowLineup,
            ),
          ),
        ],
      ],
    );
  }

  Widget _vacancy(int place) {
    final (left, width) = layout.column(place);
    return Positioned(
      left: left,
      width: width,
      top: layout.topInset + metrics.discTop,
      height: layout.restBody + RankingMetrics.sheetCorner - metrics.discTop,
      child: ExcludeSemantics(
        child: RankingStepClimb(
          place: place,
          child: _Vacancy(
            place: place,
            disc: metrics.disc,
            scale: layout.scale,
          ),
        ),
      ),
    );
  }

  static const double _shadeLead = 20;
  static const double _shadeAlpha = 0.88;

  /// Apaga a base dos degraus para a fileira de rostos ler bem.
  Widget _shade() => Positioned(
    left: 0,
    right: 0,
    top: layout.topInset + metrics.facesTop - _shadeLead,
    height:
        layout.restBody +
        RankingMetrics.sheetCorner -
        metrics.facesTop +
        _shadeLead,
    child: IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0, 0.5],
            colors: [
              RankingPalette.ground.withValues(alpha: 0),
              RankingPalette.ground.withValues(alpha: _shadeAlpha),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Title extends StatelessWidget {
  const _Title({required this.lineup, required this.metrics});

  final PredictionLineup lineup;
  final RankingLineupMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        children: [
          Semantics(
            header: true,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                lineup.headline,
                maxLines: 1,
                style: AppTypography.soraRegular(
                  fontSize: metrics.headlineSize,
                  fontWeight: FontWeight.w800,
                  color: RankingPalette.ink,
                  height: RankingLineupMetrics.headlineLeading,
                  letterSpacing: -1.1,
                ),
              ),
            ),
          ),
          SizedBox(height: metrics.titleGap),
          // Com letra grande a frase encolhe até o corpo normal antes de
          // ganhar uma terceira linha.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: constraints.maxWidth * textScale,
              ),
              child: Text(
                lineup.body,
                textAlign: TextAlign.center,
                style: AppTypography.soraRegular(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: RankingPalette.viewerSoftInk,
                  height: RankingLineupMetrics.bodyLine / 15,
                  letterSpacing: -0.2,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Vacancy extends StatelessWidget {
  const _Vacancy({
    required this.place,
    required this.disc,
    required this.scale,
  });

  final int place;
  final double disc;
  final double scale;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      RankingVacantDisc(key: ValueKey('ranking-vacant-$place'), size: disc),
      const SizedBox(height: RankingLineupMetrics.discGap),
      Expanded(
        child: Stack(
          fit: StackFit.expand,
          children: [
            RankingStepBlock.vacant(place: place),
            Positioned(
              left: 0,
              right: 0,
              top:
                  RankingStepBlock.lid +
                  RankingLineupMetrics.numeralTop * scale,
              child: RankingVacantNumeral(place: place, scale: scale),
            ),
          ],
        ),
      ),
    ],
  );
}

/// A fileira de rostos e "12 atletas já estão dentro": um botão só.
class _InsideButton extends StatelessWidget {
  const _InsideButton({
    required this.lineup,
    required this.labelGap,
    required this.onTap,
  });

  final PredictionLineup lineup;
  final double labelGap;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => PodiumPressable(
    semanticLabel: lineup.insideSemanticLabel,
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Decorativa: letra maior aqui só sumiria sob o disco vizinho.
          MediaQuery.withNoTextScaling(child: _Faces(lineup: lineup)),
          SizedBox(height: labelGap),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  lineup.insideLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.soraRegular(
                    fontSize: 15,
                    color: RankingPalette.ink,
                    height: 20 / 15,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              if (onTap != null) ...[
                const SizedBox(width: 2),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: RankingPalette.ink,
                ),
              ],
            ],
          ),
        ],
      ),
    ),
  );
}

/// Discos sobrepostos; em tela estreita sobrepõem mais, sem encolher.
class _Faces extends StatelessWidget {
  const _Faces({required this.lineup});

  final PredictionLineup lineup;

  static const double _size = RankingLineupMetrics.face;
  static const double _pitch = 38;

  @override
  Widget build(BuildContext context) {
    final discs = [
      for (final person in lineup.faces)
        RankingAvatar(
          person: person,
          size: _size,
          haloColor: RankingPalette.ground,
        ),
      if (lineup.extraFaces > 0)
        RankingAvatar.label(
          label: '+${lineup.extraFaces}',
          size: _size,
          haloColor: RankingPalette.ground,
        ),
    ];
    return LayoutBuilder(
      builder: (_, constraints) {
        final gaps = math.max(1, discs.length - 1);
        final pitch = math.min(_pitch, (constraints.maxWidth - _size) / gaps);
        return SizedBox(
          height: _size,
          width: _size + pitch * (discs.length - 1),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (final (index, disc) in discs.indexed)
                Positioned(left: pitch * index, child: disc),
            ],
          ),
        );
      },
    );
  }
}
