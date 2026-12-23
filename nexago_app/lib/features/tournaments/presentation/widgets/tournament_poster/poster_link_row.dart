import 'package:flutter/material.dart';

import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import 'poster_atoms.dart';

/// Linha aberta, sem caixa, que leva a outra tela (Palpites).
class PosterLinkRow extends StatelessWidget {
  const PosterLinkRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
      child: Semantics(
        header: true,
        child: PosterPressable(
          onTap: onTap,
          semanticLabel: subtitle.isEmpty ? title : '$title. $subtitle',
          child: Row(
            children: [
              Expanded(
                child: PosterOpenRowTitles(title: title, subtitle: subtitle),
              ),
              const SizedBox(width: 12),
              Icon(
                Icons.chevron_right_rounded,
                size: 24,
                color: context.themeColors.onSurfaceMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Título de seção e segunda linha das linhas abertas (Palpites, Sorteio).
class PosterOpenRowTitles extends StatelessWidget {
  const PosterOpenRowTitles({
    super.key,
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: context.themeColors.onSurface,
              height: 28 / 22,
              letterSpacing: -0.4,
            ),
          ),
          if (subtitle.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.soraRegular(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: posterSecondary(context),
                height: 20 / 13,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
