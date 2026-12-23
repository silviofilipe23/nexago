import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../tournament_poster/poster_atoms.dart';
import 'season_style.dart';

/// Barra do alto da liga: voltar, nome e temporada, "Como pontua" e
/// compartilhar.
class SeasonTopBar extends StatelessWidget {
  const SeasonTopBar({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onBack,
    required this.onRules,
    required this.onShare,
  });

  /// Respiro do alto em aparelho sem área segura.
  static const double _minTop = 14;

  final String title;

  /// Vazio = só o nome.
  final String subtitle;
  final VoidCallback onBack;
  final VoidCallback onRules;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final secondary = posterSecondary(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        8,
        math.max(MediaQuery.viewPaddingOf(context).top, _minTop),
        8,
        0,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: SeasonStyle.minTap),
        child: Row(
          children: [
            _BarButton(
              icon: Icons.arrow_back_rounded,
              label: 'Voltar',
              color: context.themeColors.onSurface,
              onTap: onBack,
            ),
            const SizedBox(width: 8),
            Expanded(child: _titles(context)),
            const SizedBox(width: 8),
            _BarButton(
              icon: Icons.info_outline_rounded,
              label: 'Como pontua e regulamento',
              color: secondary,
              onTap: onRules,
            ),
            const SizedBox(width: 8),
            _BarButton(
              icon: Icons.ios_share_rounded,
              label: 'Compartilhar a liga',
              color: secondary,
              onTap: onShare,
            ),
          ],
        ),
      ),
    );
  }

  Widget _titles(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: SeasonStyle.text(
              16,
              22,
              weight: FontWeight.w700,
              color: context.themeColors.onSurface,
              spacing: -0.3,
            ),
          ),
        ),
        if (subtitle.isNotEmpty)
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: SeasonStyle.text(12, 16, color: posterSecondary(context)),
          ),
      ],
    );
  }
}

class _BarButton extends StatelessWidget {
  const _BarButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PosterPressable(
    onTap: onTap,
    semanticLabel: label,
    child: SizedBox.square(
      dimension: SeasonStyle.minTap,
      child: Icon(icon, size: 22, color: color),
    ),
  );
}
