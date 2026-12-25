import 'package:flutter/material.dart';

import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/category_scoreboard/scoreboard_stage_icons.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_poster/poster_atoms.dart';

/// O sino da folha: seguir a partida na tela bloqueada. [tapSize] é o alvo de
/// toque, [diskSize] o disco pintado dentro dele.
class ScoreboardSheetFollowButton extends StatelessWidget {
  const ScoreboardSheetFollowButton({
    super.key,
    required this.follow,
    required this.onTap,
    required this.tapSize,
    required this.diskSize,
    required this.iconSize,
    required this.offColors,
    required this.onColors,
  });

  final ScoreboardFollow follow;
  final VoidCallback onTap;
  final double tapSize;
  final double diskSize;
  final double iconSize;
  final ({Color disk, Color icon}) offColors;
  final ({Color disk, Color icon}) onColors;

  @override
  Widget build(BuildContext context) {
    final colors = follow.isFollowing ? onColors : offColors;
    return Semantics(
      container: true,
      button: true,
      toggled: follow.isFollowing,
      label: follow.semanticsLabel,
      onTap: onTap,
      excludeSemantics: true,
      child: PosterPressable(
        onTap: onTap,
        child: SizedBox.square(
          dimension: tapSize,
          child: Center(
            child: Container(
              width: diskSize,
              height: diskSize,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.disk,
              ),
              child: ScoreboardStageIcon(
                ScoreboardStageGlyph.bell,
                color: colors.icon,
                size: iconSize,
                filled: follow.isFollowing,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
