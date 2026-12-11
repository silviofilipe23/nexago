import 'package:flutter/material.dart';

import '../../../../../core/theme/app_borders.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';

/// Uma linha da lista "Mais jeitos de jogar".
class JogarMoreItem {
  const JogarMoreItem({
    required this.key,
    required this.title,
    required this.description,
    required this.icon,
    required this.accent,
    required this.onTap,
  });

  final Key key;
  final String title;
  final String description;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;
}

/// Celular: card único com as linhas separadas por um fio, como as listas de
/// ajustes. Tablet ([grid]): cada linha vira um card, em duas colunas.
class JogarMoreList extends StatelessWidget {
  const JogarMoreList({super.key, required this.items, this.grid = false});

  final List<JogarMoreItem> items;
  final bool grid;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    if (grid) return _MoreGrid(items: items);
    return Material(
      color: colors.surfaceCard,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.lgAll,
        side: AppBorders.baseSide(colors),
      ),
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                thickness: 1,
                indent: 64,
                color: AppBorders.baseSide(colors).color,
              ),
            _MoreRow(item: items[i]),
          ],
        ],
      ),
    );
  }
}

class _MoreGrid extends StatelessWidget {
  const _MoreGrid({required this.items});

  final List<JogarMoreItem> items;

  static const double _gap = AppSpacing.md;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    Widget card(JogarMoreItem item) => Expanded(
          child: Material(
            color: colors.surfaceCard,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: AppRadii.xlAll,
              side: AppBorders.baseSide(colors),
            ),
            child: _MoreRow(item: item, roomy: true),
          ),
        );

    return Column(
      children: [
        for (var i = 0; i < items.length; i += 2) ...[
          if (i > 0) const SizedBox(height: _gap),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                card(items[i]),
                const SizedBox(width: _gap),
                if (i + 1 < items.length)
                  card(items[i + 1])
                else
                  const Spacer(),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _MoreRow extends StatelessWidget {
  const _MoreRow({required this.item, this.roomy = false});

  final JogarMoreItem item;
  final bool roomy;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return InkWell(
      key: item.key,
      onTap: item.onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: roomy ? AppSpacing.lg : AppSpacing.md + 2,
          vertical: roomy ? AppSpacing.lg : AppSpacing.md,
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: item.accent.withValues(alpha: 0.14),
                borderRadius: AppRadii.mdAll,
              ),
              child: Icon(item.icon, color: item.accent, size: 19),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: AppTypography.titleS.copyWith(
                      fontSize: 15,
                      color: colors.onSurface,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodyS.copyWith(
                      fontSize: 12,
                      height: 1.3,
                      color: colors.onSurfaceMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: colors.onSurfaceMuted,
            ),
          ],
        ),
      ),
    );
  }
}
