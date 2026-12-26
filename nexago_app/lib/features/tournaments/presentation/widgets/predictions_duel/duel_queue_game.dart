import 'package:flutter/material.dart';

import '../../../../../core/theme/app_spacing.dart';
import '../../../domain/predictions/duel/prediction_duel_view.dart';
import '../predictions_ranking/ranking_palette.dart';
import '../predictions_ranking/ranking_row_parts.dart';
import 'duel_palette.dart';
import 'duel_results_rows.dart';

/// Os jogos abertos de um horário.
class DuelQueueGroup extends StatelessWidget {
  const DuelQueueGroup({super.key, required this.group, required this.onGame});

  final PredictionDuelQueueGroup group;
  final ValueChanged<String> onGame;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(
          DuelPressableRow.bleed,
          AppSpacing.md,
          DuelPressableRow.bleed,
          2,
        ),
        child: _GroupLabel(group.label),
      ),
      for (final game in group.games)
        DuelQueueGameTile(
          key: ValueKey(game.matchId),
          game: game,
          onTap: () => onGame(game.matchId),
        ),
    ],
  );
}

/// "Previsto 15:40", com a hora em destaque.
class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text);

  static final RegExp _trailingTime = RegExp(r'\d{1,2}:\d{2}$');

  final String text;

  @override
  Widget build(BuildContext context) {
    final time = _trailingTime.stringMatch(text) ?? '';
    return Semantics(
      container: true,
      header: true,
      label: text,
      excludeSemantics: true,
      child: Text.rich(
        TextSpan(
          text: text.substring(0, text.length - time.length),
          children: [
            if (time.isNotEmpty)
              TextSpan(
                text: time,
                style: rankingRowMono(size: 13, line: 18, letterSpacing: 0),
              ),
          ],
        ),
        style: rankingRowText(
          size: 13,
          line: 18,
          weight: FontWeight.w600,
          color: RankingPalette.softInk,
          letterSpacing: 0,
        ),
      ),
    );
  }
}

/// Um jogo aberto: os dois lados, a fase e em que pé está o palpite.
class DuelQueueGameTile extends StatelessWidget {
  const DuelQueueGameTile({super.key, required this.game, required this.onTap});

  final PredictionDuelQueueGame game;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => DuelPressableRow(
    semanticLabel: '${game.semanticLabel}. ${game.phaseLabel}',
    minHeight: 72,
    verticalPadding: 8,
    onTap: onTap,
    child: Row(
      spacing: AppSpacing.md,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _name(game.nameA, PredictionDuelSide.a),
              _name(game.nameB, PredictionDuelSide.b),
              Text(
                game.phaseLabel,
                style: rankingRowText(
                  size: 13,
                  line: 18,
                  weight: FontWeight.w500,
                  color: RankingPalette.softInk,
                ),
              ),
            ],
          ),
        ),
        _StatusTag(status: game.status, label: game.statusLabel),
      ],
    ),
  );

  /// Com palpite, o lado em que fui se destaca; sem, os dois pesam igual.
  Widget _name(String name, PredictionDuelSide side) {
    final (weight, color) = switch (game.pick) {
      null => (FontWeight.w600, RankingPalette.ink),
      final pick when pick == side => (FontWeight.w700, RankingPalette.ink),
      _ => (FontWeight.w500, RankingPalette.softInk),
    };
    return Text(
      name,
      style: rankingRowText(
        size: 16,
        line: 22,
        weight: weight,
        color: color,
        letterSpacing: -0.4,
      ),
    );
  }
}

class _StatusTag extends StatelessWidget {
  const _StatusTag({required this.status, required this.label});

  final PredictionDuelQueueStatus status;
  final String label;

  @override
  Widget build(BuildContext context) {
    final (background, ink) = switch (status) {
      PredictionDuelQueueStatus.picked => (null, RankingPalette.softInk),
      PredictionDuelQueueStatus.missing => (
        RankingPalette.contrast,
        RankingPalette.onContrast,
      ),
      PredictionDuelQueueStatus.missingFinal => (
        DuelPalette.finalInk,
        RankingPalette.onContrast,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: background == null
          ? null
          : ShapeDecoration(color: background, shape: const StadiumBorder()),
      child: Text(
        label,
        maxLines: 1,
        style: rankingRowText(
          size: 13,
          line: 20,
          weight: FontWeight.w700,
          color: ink,
        ),
      ),
    );
  }
}
