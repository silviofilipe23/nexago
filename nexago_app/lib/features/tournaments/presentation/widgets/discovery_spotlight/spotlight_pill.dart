import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_typography.dart';

/// Selo em pílula com ponto: status no painel, marca no pôster.
///
/// Recebe as cores prontas porque o mesmo selo vive sobre foto (fundo quase
/// preto) e sobre superfície do tema (fundo tingido pelo tom).
class SpotlightPill extends StatelessWidget {
  const SpotlightPill({
    super.key,
    required this.label,
    required this.color,
    required this.background,
  });

  final String label;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 24),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: AppRadii.pillAll,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.soraRegular(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: color,
                height: 14 / 11,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
