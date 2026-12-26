import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';

import '../../../domain/predictions/duel/prediction_duel_view.dart';
import '../predictions_ranking/ranking_palette.dart';
import 'duel_palette.dart';

/// As cores de um lado da quadra num dado momento.
@immutable
class DuelSideLook {
  const DuelSideLook({
    required this.ground,
    required this.ink,
    required this.disc,
    required this.ring,
  });

  factory DuelSideLook.of(
    PredictionDuelGame game,
    PredictionDuelSide side, {
    required bool isPreview,
    required bool isPressed,
  }) {
    final tones = game.isFinal ? DuelPalette.gold : DuelPalette.sand;
    final isMine = game.pick == side;
    final isOther = game.pick != null && !isMine;
    final base = switch (side) {
      PredictionDuelSide.a => tones.far,
      PredictionDuelSide.b => tones.near,
    };
    final ground = isMine
        ? DuelPalette.pick
        : isPreview
        ? tones.preview
        : isOther
        ? tones.dimmed
        : base;
    return DuelSideLook(
      ground: isPressed
          ? Color.lerp(ground, RankingPalette.ink, _pressedLight)!
          : ground,
      ink: _ink(game, isMine: isMine, isOther: isOther),
      disc: isMine ? DuelPalette.onPick : DuelPalette.disc,
      ring: isMine
          ? DuelPalette.onPick
          : isOther
          ? DuelPalette.discRingDimmed
          : DuelPalette.discRing,
    );
  }

  static const double _pressedLight = 0.12;

  final Color ground;
  final Color ink;
  final Color disc;
  final Color ring;

  static Color _ink(
    PredictionDuelGame game, {
    required bool isMine,
    required bool isOther,
  }) {
    if (isMine || (game.isFinal && !isOther)) return DuelPalette.onPick;
    return isOther && game.isOpen ? DuelPalette.dimmedInk : RankingPalette.ink;
  }

  @override
  bool operator ==(Object other) =>
      other is DuelSideLook &&
      other.ground == ground &&
      other.ink == ink &&
      other.disc == disc &&
      other.ring == ring;

  @override
  int get hashCode => Object.hash(ground, ink, disc, ring);
}

class DuelSideLookTween extends Tween<DuelSideLook> {
  DuelSideLookTween({super.end});

  @override
  DuelSideLook lerp(double t) {
    final from = begin!;
    final to = end!;
    return DuelSideLook(
      ground: Color.lerp(from.ground, to.ground, t)!,
      ink: Color.lerp(from.ink, to.ink, t)!,
      disc: Color.lerp(from.disc, to.disc, t)!,
      ring: Color.lerp(from.ring, to.ring, t)!,
    );
  }
}
