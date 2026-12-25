import 'package:flutter/material.dart';

import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/predictions/ranking/prediction_ranking_view.dart';
import 'ranking_compare_game.dart';
import 'ranking_compare_tabs.dart';
import 'ranking_palette.dart';

/// A comparação dos palpites: seletor de recorte (quando há mais de um), o
/// resumo do recorte e os jogos dele.
class RankingPersonCompare extends StatefulWidget {
  const RankingPersonCompare({
    super.key,
    required this.tabs,
    required this.initialTab,
    required this.otherName,
  }) : assert(tabs.length > 0, 'Sem recorte não há comparação');

  final List<PredictionCompareTab> tabs;
  final int initialTab;
  final String otherName;

  @override
  State<RankingPersonCompare> createState() => _RankingPersonCompareState();
}

class _RankingPersonCompareState extends State<RankingPersonCompare> {
  late int _selected = widget.initialTab;

  @override
  Widget build(BuildContext context) {
    final tabs = widget.tabs;
    final selected = _selected.clamp(0, tabs.length - 1);
    final tab = tabs[selected];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (tabs.length > 1) ...[
          RankingCompareTabs(
            tabs: tabs,
            selected: selected,
            onSelect: (index) => setState(() => _selected = index),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        _summary(tab.summary),
        const SizedBox(height: AppSpacing.md),
        for (final game in tab.games)
          RankingCompareGame(
            key: ValueKey(game.matchId),
            game: game,
            otherName: widget.otherName,
          ),
      ],
    );
  }

  /// Região viva: trocar de recorte anuncia o resumo novo.
  Widget _summary(String text) => Semantics(
    container: true,
    liveRegion: true,
    child: Text(
      text,
      style: AppTypography.soraRegular(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: RankingPalette.ink,
        height: 20 / 13,
        letterSpacing: -0.1,
      ),
    ),
  );
}
