import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_typography.dart';

/// Selo dos cards do hub ("12 arenas", "3 abertos"): números em mono, com um
/// ponto aceso opcional quando o dado é "agora". Encolhe se faltar largura,
/// em vez de cortar o número.
class JogarBadgePill extends StatelessWidget {
  const JogarBadgePill({
    super.key,
    required this.label,
    required this.color,
    this.fill,
    this.dotColor,
    this.alignment = Alignment.centerLeft,
  });

  final String label;
  final Color color;

  /// Pílula cheia, para o que espera ação do atleta. Sem ela, só o texto.
  final Color? fill;
  final Color? dotColor;
  final Alignment alignment;

  static const double _dotSize = 7;

  @override
  Widget build(BuildContext context) {
    final fill = this.fill;
    final dotColor = this.dotColor;
    final text = Text(
      label,
      maxLines: 1,
      style: AppTypography.monoMeta.copyWith(
        fontSize: fill == null ? 13 : 12,
        height: 1.25,
        fontWeight: FontWeight.w700,
        letterSpacing: 0,
        color: color,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );

    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignment,
      child: fill != null
          ? DecoratedBox(
              decoration: BoxDecoration(
                color: fill,
                borderRadius: AppRadii.pillAll,
              ),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                child: text,
              ),
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (dotColor != null) ...[
                  Container(
                    width: _dotSize,
                    height: _dotSize,
                    decoration: BoxDecoration(
                      color: dotColor,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: dotColor.withValues(alpha: 0.55),
                          blurRadius: 10,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: _dotSize),
                ],
                text,
              ],
            ),
    );
  }
}
