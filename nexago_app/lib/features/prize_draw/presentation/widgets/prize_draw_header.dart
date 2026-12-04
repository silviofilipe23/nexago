import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/ui/nexa_icon_square_button.dart';

/// Barra das telas do sorteio: voltar, título e a linha de contexto.
class PrizeDrawHeader extends StatelessWidget {
  const PrizeDrawHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.fallbackLocation,
  });

  final String title;
  final String subtitle;
  final Widget? trailing;

  /// Para onde ir quando não há o que desempilhar (aberto por push).
  final String? fallbackLocation;

  void _back(BuildContext context) {
    if (context.canPop()) {
      context.pop();
      return;
    }
    final fallback = fallbackLocation;
    if (fallback != null) context.go(fallback);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 20, 12),
      child: Row(
        children: [
          NexaIconSquareButton(
            icon: Icons.arrow_back_rounded,
            onTap: () => _back(context),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.soraRegular(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: colors.onSurface,
                  ),
                ),
                if (subtitle.isNotEmpty)
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodyS.copyWith(
                      color: colors.onSurfaceMuted,
                    ),
                  ),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ],
      ),
    );
  }
}
