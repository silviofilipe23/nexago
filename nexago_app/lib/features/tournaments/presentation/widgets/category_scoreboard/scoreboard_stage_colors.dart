import 'package:flutter/widgets.dart';

import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_palette.dart';

/// Cores de uma página do palco: as do tema ou, na final, as do ouro.
@immutable
class ScoreboardStageColors {
  const ScoreboardStageColors._(this._palette, {required this.isGold});

  factory ScoreboardStageColors.of(
    ScoreboardPalette palette, {
    required bool isGold,
  }) => ScoreboardStageColors._(palette, isGold: isGold);

  final ScoreboardPalette _palette;
  final bool isGold;

  Color get ground => isGold ? _palette.gold : _palette.ground;
  Color get ink => isGold ? _palette.onGold : _palette.ink;
  Color get softInk => isGold ? _palette.onGoldSoft : _palette.softInk;
  Color get faintInk => isGold ? _palette.onGoldFaint : _palette.faintInk;
  Color get infoInk => isGold ? _palette.onGold : _palette.softInk;
  Color get net => isGold ? _palette.goldNet : _palette.net;
  Color get chip => isGold ? _palette.goldChip : _palette.chip;

  /// Botão cheio: preto com letra clara sobre o ouro, nos dois temas.
  Color get solid => isGold ? _palette.onGold : _palette.solid;
  Color get onSolid => isGold ? _palette.onGoldSolidInk : _palette.onSolid;

  Color get liveDot => _palette.liveDot;

  Color status(ScoreboardStatusTone tone) => switch (tone) {
    ScoreboardStatusTone.live => isGold ? onSolid : _palette.liveInk,
    ScoreboardStatusTone.mine => _mine,
    ScoreboardStatusTone.quiet => softInk,
  };

  Color score(ScoreboardStageSide side) => side.isDimmed ? faintInk : ink;

  /// O laranja some sobre o ouro: lá a dupla do atleta fica na tinta.
  Color name(ScoreboardStageSide side) {
    if (side.isMine && !isGold) return _mine;
    return side.isDimmed ? softInk : ink;
  }

  Color get _mine => isGold ? _palette.onGold : _palette.mineInk;

  Color chanceBar({required bool isMine, required bool isLeading}) {
    if (isMine) return _palette.brand;
    return isLeading ? ink : _palette.chanceRest;
  }
}
