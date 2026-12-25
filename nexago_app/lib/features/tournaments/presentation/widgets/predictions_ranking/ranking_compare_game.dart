import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/predictions/ranking/prediction_ranking_view.dart';
import 'ranking_palette.dart';

/// Uma partida com o palpite de cada um: onde foi, como acabou e os dois
/// lados, com a etiqueta de quem palpitou ali.
class RankingCompareGame extends StatelessWidget {
  const RankingCompareGame({
    super.key,
    required this.game,
    required this.otherName,
  });

  /// Teto do desfecho, para nome longo não espremer o "onde".
  static const double _outcomeMaxWidth = 180;

  final PredictionCompareGame game;

  /// Primeiro nome da outra pessoa, para a etiqueta dela.
  final String otherName;

  String _sideLabel(PredictionCompareSide side) => [
    side.name,
    if (side.won) 'venceu',
    if (side.pickedByViewer) 'seu palpite',
    if (side.pickedByOther) 'palpite de $otherName',
  ].join(', ');

  String get _semanticLabel => [
    if (game.whereLabel.isNotEmpty) game.whereLabel,
    for (final side in game.sides) _sideLabel(side),
    if (game.outcomeLabel.isNotEmpty) game.outcomeLabel,
  ].join('. ');

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: _semanticLabel,
    excludeSemantics: true,
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: RankingPalette.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading(),
          for (final side in game.sides)
            _SideLine(side: side, otherName: otherName),
        ],
      ),
    ),
  );

  Widget _heading() => Row(
    crossAxisAlignment: CrossAxisAlignment.baseline,
    textBaseline: TextBaseline.alphabetic,
    spacing: AppSpacing.sm,
    children: [
      Expanded(
        child: Text(
          game.whereLabel,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: _small(FontWeight.w600, RankingPalette.softInk),
        ),
      ),
      if (game.outcomeLabel.isNotEmpty)
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _outcomeMaxWidth),
          child: Text(
            game.outcomeLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _small(
              FontWeight.w700,
              game.isLive ? RankingPalette.live : RankingPalette.ink,
            ),
          ),
        ),
    ],
  );
}

TextStyle _small(FontWeight weight, Color color) => AppTypography.soraRegular(
  fontSize: 13,
  fontWeight: weight,
  color: color,
  height: 18 / 13,
  letterSpacing: -0.1,
);

class _SideLine extends StatelessWidget {
  const _SideLine({required this.side, required this.otherName});

  static const double _minHeight = 30;
  static const double _gap = 6;
  static const double _checkSize = 18;

  final PredictionCompareSide side;
  final String otherName;

  /// Sem resultado, os dois lados pesam igual.
  FontWeight get _nameWeight {
    if (side.won) return FontWeight.w700;
    return side.lost ? FontWeight.w500 : FontWeight.w600;
  }

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: _minHeight),
    margin: const EdgeInsets.only(top: 2),
    child: Row(
      spacing: _gap,
      children: [
        SizedBox(
          width: _checkSize,
          child: side.won
              ? const Icon(
                  Icons.check_rounded,
                  size: _checkSize,
                  color: RankingPalette.up,
                )
              : null,
        ),
        Expanded(
          child: Text(
            side.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: 15,
              fontWeight: _nameWeight,
              color: side.lost ? RankingPalette.softInk : RankingPalette.ink,
              height: 20 / 15,
              letterSpacing: -0.3,
            ),
          ),
        ),
        if (side.pickedByViewer)
          const _PickTag(
            label: 'Você',
            background: RankingPalette.contrast,
            ink: RankingPalette.onContrast,
          ),
        if (side.pickedByOther)
          _PickTag(
            label: otherName,
            background: RankingPalette.tag,
            ink: RankingPalette.ink,
          ),
      ],
    ),
  );
}

class _PickTag extends StatelessWidget {
  const _PickTag({
    required this.label,
    required this.background,
    required this.ink,
  });

  /// Primeiro nome comprido não pode tomar o lugar do nome da dupla.
  static const double _maxWidth = 112;

  final String label;
  final Color background;
  final Color ink;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(maxWidth: _maxWidth),
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
    decoration: BoxDecoration(
      color: background,
      borderRadius: AppRadii.pillAll,
    ),
    child: Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: _small(FontWeight.w700, ink),
    ),
  );
}
