import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_typography.dart';

/// Selo dos cards do hub ("12 arenas", "3 abertos"): números em mono, com um
/// ponto opcional quando o dado é "agora".
class JogarBadgePill extends StatelessWidget {
  const JogarBadgePill({
    super.key,
    required this.label,
    required this.color,
    required this.background,
    this.showDot = false,
    this.dense = false,
  });

  final String label;
  final Color color;
  final Color background;
  final bool showDot;

  /// Sem fundo: só o texto, sem o recuo da pílula.
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: dense
          ? EdgeInsets.zero
          : const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: AppRadii.pillAll,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.monoMeta.copyWith(
                fontSize: 11,
                height: 1.25,
                fontWeight: FontWeight.w600,
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
