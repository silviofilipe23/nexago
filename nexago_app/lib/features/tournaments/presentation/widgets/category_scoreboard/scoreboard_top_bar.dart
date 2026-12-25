import 'package:flutter/material.dart';

import 'package:nexago_app/core/theme/app_spacing.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_icons.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_pressable.dart';

/// Voltar, nome e meta da categoria, por cima do palco. Sem fundo, e só o
/// botão recebe toque.
class ScoreboardTopBar extends StatelessWidget {
  const ScoreboardTopBar({
    super.key,
    required this.categoryName,
    required this.categoryMeta,
    required this.isOnGold,
    required this.onBack,
  });

  static const _titleGap = 12.0;
  static const _iconSize = 20.0;

  /// Acima disto as duas linhas não cabem na altura da barra.
  static const _maxTextScale = 1.1;

  final String categoryName;
  final String categoryMeta;

  /// Tinta escura: por trás está a página de ouro.
  final bool isOnGold;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final palette = ScoreboardPalette.of(context);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: _maxTextScale,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
        child: SizedBox(
          height: ScoreboardMetrics.topBarHeight,
          child: Row(
            children: [
              AlbumPressable(
                semanticLabel: 'Voltar',
                onTap: onBack,
                child: Container(
                  width: ScoreboardMetrics.topBarHeight,
                  height: ScoreboardMetrics.topBarHeight,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isOnGold ? palette.goldChip : palette.chip,
                  ),
                  child: ScoreboardStageIcon(
                    ScoreboardStageGlyph.previous,
                    color: isOnGold ? palette.onGold : palette.ink,
                    size: _iconSize,
                    strokeWidth: 2,
                  ),
                ),
              ),
              const SizedBox(width: _titleGap),
              Expanded(child: IgnorePointer(child: _titles(palette))),
            ],
          ),
        ),
      ),
    );
  }

  Widget _titles(ScoreboardPalette palette) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Semantics(
        header: true,
        child: Text(
          categoryName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: ScoreboardPalette.text(
            17,
            FontWeight.w700,
            height: 22,
            letterSpacing: -0.5,
            color: isOnGold ? palette.onGold : palette.ink,
          ),
        ),
      ),
      Text(
        categoryMeta,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: ScoreboardPalette.text(
          13,
          FontWeight.w500,
          height: 18,
          color: isOnGold ? palette.onGoldSoft : palette.softInk,
        ),
      ),
    ],
  );
}
