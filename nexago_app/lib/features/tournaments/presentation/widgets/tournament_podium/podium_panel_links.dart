import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../tournament_poster/poster_atoms.dart';

/// Um atalho do painel.
@immutable
class PodiumLink {
  const PodiumLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;
}

/// Atalhos em pílulas neutras, lado a lado e de mesma largura.
class PodiumLinks extends StatelessWidget {
  const PodiumLinks({super.key, required this.links});

  static const double _height = 48;

  final List<PodiumLink> links;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < links.length; i++) ...[
          if (i > 0) const SizedBox(width: AppSpacing.sm),
          Expanded(child: _pill(context, links[i])),
        ],
      ],
    );
  }

  Widget _pill(BuildContext context, PodiumLink link) {
    final colors = context.themeColors;
    return PosterPressable(
      onTap: link.onTap,
      semanticLabel: link.label,
      child: Container(
        height: _height,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        decoration: BoxDecoration(
          color: colors.surfaceSheet,
          borderRadius: AppRadii.pillAll,
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            link.label,
            maxLines: 1,
            style: AppTypography.soraRegular(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: colors.onSurface,
              height: 20 / 14,
            ),
          ),
        ),
      ),
    );
  }
}
