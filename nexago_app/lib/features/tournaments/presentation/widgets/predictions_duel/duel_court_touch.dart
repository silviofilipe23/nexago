import 'package:flutter/material.dart';

import '../../../domain/predictions/duel/prediction_duel_view.dart';

/// A metade tocável de um lado. Só reconhece toque parado: arrasto passa para
/// quem estiver em volta (o palco, que troca de jogo).
class DuelSideTouch extends StatelessWidget {
  const DuelSideTouch({
    super.key,
    required this.team,
    required this.isPicked,
    required this.onTap,
    required this.onPressed,
  });

  final PredictionDuelTeam team;
  final bool isPicked;
  final VoidCallback onTap;

  /// Avisa que o dedo desceu (`true`) ou saiu (`false`).
  final ValueChanged<bool> onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      selected: isPicked,
      label: team.semanticLabel,
      value: _scoreLabel,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTapDown: (_) => onPressed(true),
        onTapUp: (_) => onPressed(false),
        onTapCancel: () => onPressed(false),
        onTap: onTap,
      ),
    );
  }

  String get _scoreLabel => [
    if (team.points.isNotEmpty)
      team.points == '1' ? '1 ponto' : '${team.points} pontos',
    if (team.setsLabel.isNotEmpty) team.setsLabel,
  ].join(', ');
}
