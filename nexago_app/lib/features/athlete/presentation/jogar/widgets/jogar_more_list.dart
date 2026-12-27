import 'package:flutter/material.dart';

import '../../../../../core/theme/app_borders.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import 'jogar_look.dart';

const double _rowMinHeight = 64;
const double _iconBox = 40;
const double _iconGap = 14;

/// Uma linha da lista "Mais jeitos de jogar".
class JogarMoreItem {
  const JogarMoreItem({
    required this.key,
    required this.title,
    required this.description,
    required this.icon,
    required this.fill,
    required this.onTap,
  });

  final Key key;
  final String title;
  final String description;
  final IconData icon;

  /// Cor cheia do quadrado do ícone.
  final Color fill;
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
    if (grid) return _MoreGrid(items: items);
    return _MoreCard(
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                thickness: 1,
                indent: AppSpacing.lg + _iconBox + _iconGap,
                endIndent: AppSpacing.lg,
                color: AppBorders.baseSide(context.themeColors).color,
              ),
            _MoreRow(item: items[i]),
          ],
        ],
      ),
    );
  }
}

class _MoreCard extends StatelessWidget {
  const _MoreCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return CustomPaint(
      foregroundPainter: JogarEdgeLight.card(colors),
      child: Material(
        color: JogarLook.card(colors),
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(JogarLook.cardRadius),
        child: child,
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
    Widget card(JogarMoreItem item) => Expanded(
          child: _MoreCard(child: Center(child: _MoreRow(item: item))),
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
  const _MoreRow({required this.item});

  final JogarMoreItem item;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return InkWell(
      key: item.key,
      onTap: item.onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _rowMinHeight),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          child: Row(
            children: [
              _MoreIcon(icon: item.icon, fill: item.fill),
              const SizedBox(width: _iconGap),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: AppTypography.titleM.copyWith(
                        height: 1.25,
                        fontWeight: FontWeight.w600,
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.description,
                      style: AppTypography.bodyS.copyWith(
                        letterSpacing: 0,
                        fontSize: 13,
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
      ),
    );
  }
}

class _MoreIcon extends StatelessWidget {
  const _MoreIcon({required this.icon, required this.fill});

  final IconData icon;
  final Color fill;

  @override
  Widget build(BuildContext context) => Container(
        width: _iconBox,
        height: _iconBox,
        decoration: BoxDecoration(
          borderRadius: AppRadii.mdAll,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(fill, AppColors.white, 0.22)!, fill],
            stops: const [0, 0.6],
          ),
        ),
        child: Icon(icon, size: 22, color: JogarLook.onVivid),
      );
}
