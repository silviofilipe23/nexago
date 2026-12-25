import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../domain/predictions/duel/prediction_duel_view.dart';
import '../predictions_ranking/ranking_palette.dart';
import '../predictions_ranking/ranking_row_parts.dart';
import 'duel_palette.dart';

/// Um jogo ao vivo em que palpitei: como estou, o placar e a torcida.
class DuelResultsLiveGame extends StatelessWidget {
  const DuelResultsLiveGame({super.key, required this.game});

  static const double _padding = 14;

  final PredictionDuelLiveResult game;

  @override
  Widget build(BuildContext context) {
    final crowd = game.crowd;
    return Semantics(
      container: true,
      label: _semanticLabel,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: _padding),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: RankingPalette.hairline)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _standing(),
            for (final line in game.lines) _ScoreLine(line),
            if (crowd != null) ...[
              if (crowd.sideA + crowd.sideB > 0)
                _CrowdBar(
                  crowd: crowd,
                  mineIsA: game.lines.isNotEmpty && game.lines.first.isMine,
                ),
              const SizedBox(height: 6),
              _support(crowd.label, RankingPalette.softInk),
            ],
            _support(game.phaseLabel, RankingPalette.mutedInk),
          ],
        ),
      ),
    );
  }

  String get _semanticLabel => [
    game.standingLabel,
    game.courtLabel,
    for (final line in game.lines)
      '${line.name}, ${line.points} pontos, sets ${line.sets}',
    if (game.crowd case final crowd?) crowd.label,
    game.phaseLabel,
  ].join('. ');

  /// Em tela estreita a quadra desce para a linha de baixo.
  Widget _standing() {
    final color = game.lead == PredictionDuelLead.ahead
        ? RankingPalette.up
        : RankingPalette.softInk;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.sm,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 5,
          children: [
            if (game.lead != PredictionDuelLead.level)
              Icon(
                game.lead == PredictionDuelLead.ahead
                    ? Icons.arrow_upward_rounded
                    : Icons.arrow_downward_rounded,
                size: 16,
                color: color,
              ),
            Flexible(
              child: Text(
                game.standingLabel,
                style: rankingRowText(
                  size: 15,
                  line: 20,
                  weight: FontWeight.w700,
                  color: color,
                  letterSpacing: -0.3,
                ),
              ),
            ),
          ],
        ),
        _support(game.courtLabel, RankingPalette.softInk),
      ],
    );
  }

  Widget _support(String text, Color color) => Text(
    text,
    style: rankingRowText(
      size: 13,
      line: 18,
      weight: FontWeight.w500,
      color: color,
      letterSpacing: 0,
    ),
  );
}

class _ScoreLine extends StatelessWidget {
  const _ScoreLine(this.line);

  static const double _minHeight = 40;
  static const double _pointsWidth = 44;

  final PredictionDuelScoreLine line;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: _minHeight),
    child: Row(
      spacing: AppSpacing.sm,
      children: [
        DuelResultsMineDot(visible: line.isMine),
        Expanded(
          child: Text(
            line.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: rankingRowText(
              size: 16,
              line: 21,
              weight: line.isMine ? FontWeight.w700 : FontWeight.w500,
              color: line.isMine ? RankingPalette.ink : RankingPalette.softInk,
              letterSpacing: -0.4,
            ),
          ),
        ),
        Text(
          line.sets,
          style: rankingRowMono(
            size: 15,
            line: 24,
            color: RankingPalette.softInk,
          ),
        ),
        SizedBox(
          width: MediaQuery.textScalerOf(context).scale(_pointsWidth),
          child: Text(
            line.points,
            textAlign: TextAlign.right,
            maxLines: 1,
            style: rankingRowMono(size: 26, line: 32, letterSpacing: -1.6),
          ),
        ),
      ],
    ),
  );
}

/// Marca laranja do lado em que fui. Invisível, ainda guarda o lugar.
class DuelResultsMineDot extends StatelessWidget {
  const DuelResultsMineDot({super.key, this.visible = true});

  static const double _size = 10;

  final bool visible;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: _size,
    child: visible
        ? const DecoratedBox(
            decoration: ShapeDecoration(
              color: DuelPalette.pick,
              shape: CircleBorder(),
            ),
          )
        : null,
  );
}

/// Quantos foram em cada lado, na ordem das linhas do placar.
class _CrowdBar extends StatelessWidget {
  const _CrowdBar({required this.crowd, required this.mineIsA});

  static const double _height = 6;
  static const double _gap = 3;

  final PredictionDuelCrowd crowd;
  final bool mineIsA;

  @override
  Widget build(BuildContext context) => Container(
    height: _height,
    margin: const EdgeInsets.only(top: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: _gap,
      children: [
        if (crowd.sideA > 0) _share(crowd.sideA, mine: mineIsA),
        if (crowd.sideB > 0) _share(crowd.sideB, mine: !mineIsA),
      ],
    ),
  );

  Widget _share(int people, {required bool mine}) => Expanded(
    flex: people,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: mine ? DuelPalette.pick : DuelPalette.crowdOther,
        borderRadius: AppRadii.pillAll,
      ),
    ),
  );
}
