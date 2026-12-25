import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../domain/predictions/duel/prediction_duel_view.dart';
import '../predictions_ranking/ranking_palette.dart';
import '../predictions_ranking/ranking_row_parts.dart';
import 'duel_results_live.dart';

/// "Vão começar": um palpite dado que ainda dá para trocar.
class DuelResultsWaitingRow extends StatelessWidget {
  const DuelResultsWaitingRow({
    super.key,
    required this.game,
    required this.onTap,
  });

  final PredictionDuelWaiting game;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => DuelPressableRow(
    semanticLabel: '${game.semanticLabel}. ${game.subtitle}',
    minHeight: 56,
    verticalPadding: 6,
    onTap: onTap,
    child: Row(
      spacing: AppSpacing.sm,
      children: [
        const DuelResultsMineDot(),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                game.pickedName,
                style: _nameStyle(FontWeight.w700, RankingPalette.ink),
              ),
              Text(game.subtitle, style: _lineStyle(RankingPalette.softInk)),
            ],
          ),
        ),
        Text(
          'Trocar',
          style: rankingRowText(
            size: 13,
            line: 18,
            weight: FontWeight.w700,
            letterSpacing: 0,
          ),
        ),
      ],
    ),
  );
}

/// "Conferidos": o que deu num jogo já encerrado.
class DuelResultsCheckedRow extends StatelessWidget {
  const DuelResultsCheckedRow({super.key, required this.game});

  static const double _badge = 28;

  final PredictionDuelChecked game;

  bool get _hit => game.verdict == PredictionDuelVerdict.hit;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: [
      game.verdictLabel,
      game.name,
      game.resultLine,
      game.detailLine,
      if (game.pointsLabel.isNotEmpty) game.pointsLabel,
    ].join('. '),
    excludeSemantics: true,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.md,
        children: [
          _verdict(),
          Expanded(child: _texts()),
          if (game.pointsLabel.isNotEmpty)
            Text(
              game.pointsLabel,
              style: rankingRowMono(
                size: 18,
                line: 24,
                letterSpacing: 0,
                color: _hit ? RankingPalette.up : RankingPalette.mutedInk,
              ),
            ),
        ],
      ),
    ),
  );

  Widget _verdict() => Container(
    width: _badge,
    height: _badge,
    margin: const EdgeInsets.only(top: 1),
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: _hit ? RankingPalette.up : RankingPalette.pill,
    ),
    child: Icon(
      switch (game.verdict) {
        PredictionDuelVerdict.hit => Icons.check_rounded,
        PredictionDuelVerdict.miss => Icons.close_rounded,
        PredictionDuelVerdict.noPick => Icons.remove_rounded,
      },
      size: 18,
      color: _hit ? RankingPalette.onContrast : RankingPalette.softInk,
    ),
  );

  Widget _texts() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        game.name,
        style: _hit
            ? _nameStyle(FontWeight.w700, RankingPalette.ink)
            : _nameStyle(FontWeight.w500, RankingPalette.softInk),
      ),
      Text(game.resultLine, style: _lineStyle(RankingPalette.softInk)),
      Text(game.detailLine, style: _lineStyle(RankingPalette.mutedInk)),
    ],
  );
}

/// Linha tocável que acende um fundo arredondado além da margem do texto.
class DuelPressableRow extends StatefulWidget {
  const DuelPressableRow({
    super.key,
    required this.semanticLabel,
    required this.minHeight,
    required this.verticalPadding,
    required this.onTap,
    required this.child,
  });

  /// Quanto o fundo passa do texto, de cada lado.
  static const double bleed = 8;

  final String semanticLabel;
  final double minHeight;
  final double verticalPadding;
  final VoidCallback onTap;
  final Widget child;

  @override
  State<DuelPressableRow> createState() => _DuelPressableRowState();
}

class _DuelPressableRowState extends State<DuelPressableRow> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: widget.semanticLabel,
    onTap: widget.onTap,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      child: Container(
        constraints: BoxConstraints(minHeight: widget.minHeight),
        padding: EdgeInsets.symmetric(
          horizontal: DuelPressableRow.bleed,
          vertical: widget.verticalPadding,
        ),
        decoration: BoxDecoration(
          color: _pressed ? RankingPalette.pill : null,
          borderRadius: AppRadii.lgAll,
        ),
        // Sem `alignment` a altura mínima deixaria o texto no alto.
        child: Center(heightFactor: 1, child: widget.child),
      ),
    ),
  );
}

TextStyle _nameStyle(FontWeight weight, Color color) => rankingRowText(
  size: 16,
  line: 21,
  weight: weight,
  color: color,
  letterSpacing: -0.4,
);

TextStyle _lineStyle(Color color) =>
    rankingRowText(size: 13, line: 18, weight: FontWeight.w500, color: color);
