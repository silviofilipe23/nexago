import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/predictions/ranking/prediction_ranking_view.dart';
import '../tournament_poster/poster_atoms.dart';
import 'ranking_palette.dart';

/// Seletor dos recortes da comparação: "3 diferentes", "9 iguais", "4 só um
/// deu".
class RankingCompareTabs extends StatelessWidget {
  const RankingCompareTabs({
    super.key,
    required this.tabs,
    required this.selected,
    required this.onSelect,
  });

  static const double _padding = 4;

  final List<PredictionCompareTab> tabs;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(_padding),
    decoration: const BoxDecoration(
      color: RankingPalette.well,
      borderRadius: AppRadii.lgAll,
    ),
    child: Row(
      children: [
        for (final (index, tab) in tabs.indexed)
          Expanded(
            child: _Tab(
              tab: tab,
              selected: index == selected,
              onTap: () => onSelect(index),
            ),
          ),
      ],
    ),
  );
}

class _Tab extends StatelessWidget {
  const _Tab({required this.tab, required this.selected, required this.onTap});

  static const double _minHeight = 52;
  static const EdgeInsets _padding = EdgeInsets.symmetric(
    horizontal: 4,
    vertical: 6,
  );

  final PredictionCompareTab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = selected ? RankingPalette.ink : RankingPalette.softInk;
    return Semantics(
      container: true,
      child: PosterPressable(
        semanticLabel: '${tab.count} ${tab.label}',
        selected: selected,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: _minHeight),
          padding: _padding,
          decoration: BoxDecoration(
            color: selected ? RankingPalette.tag : null,
            borderRadius: AppRadii.mdAll,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${tab.count}',
                style: AppTypography.mono(
                  fontSize: 18,
                  color: ink,
                  height: 22 / 18,
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  tab.label,
                  maxLines: 1,
                  style: AppTypography.soraRegular(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: ink,
                    height: 18 / 13,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
