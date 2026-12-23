import 'package:flutter/material.dart';

import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/podium/tournament_podium_view.dart';
import '../tournament_poster/poster_atoms.dart';

/// Trilho de categorias da barra do polegar. A ativa fica sempre à vista,
/// inclusive quando a troca vem de fora (deslize no palco).
class PodiumDockRail extends StatefulWidget {
  const PodiumDockRail({
    super.key,
    required this.categories,
    required this.selectedCategoryId,
    required this.onSelect,
  });

  static const double height = 56;

  final List<PodiumCategoryView> categories;
  final String selectedCategoryId;
  final ValueChanged<String> onSelect;

  @override
  State<PodiumDockRail> createState() => _PodiumDockRailState();
}

class _PodiumDockRailState extends State<PodiumDockRail> {
  static const double _centered = 0.5;

  final _controller = ScrollController();

  /// Uma chave por categoria, para achar a ativa na hora de centralizar.
  final _itemKeys = <String, GlobalKey>{};

  @override
  void initState() {
    super.initState();
    _centerSelected(animate: false);
  }

  @override
  void didUpdateWidget(PodiumDockRail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedCategoryId != widget.selectedCategoryId) {
      _centerSelected(animate: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Rola só o trilho: `Scrollable.ensureVisible` mexeria também na página.
  void _centerSelected({required bool animate}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients) return;
      final target = _itemKeys[widget.selectedCategoryId]?.currentContext
          ?.findRenderObject();
      if (target == null) return;
      final still = !animate || MediaQuery.disableAnimationsOf(context);
      _controller.position.ensureVisible(
        target,
        alignment: _centered,
        duration: still ? Duration.zero : AppMotion.base,
        curve: AppMotion.curve,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: PodiumDockRail.height,
      child: SingleChildScrollView(
        controller: _controller,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        child: Row(
          children: [
            for (var i = 0; i < widget.categories.length; i++) ...[
              if (i > 0) const SizedBox(width: AppSpacing.xs),
              _item(widget.categories[i]),
            ],
          ],
        ),
      ),
    );
  }

  Widget _item(PodiumCategoryView category) {
    final selected = category.categoryId == widget.selectedCategoryId;
    return _RailItem(
      key: _itemKeys.putIfAbsent(category.categoryId, GlobalKey.new),
      category: category,
      selected: selected,
      onTap: () => widget.onSelect(category.categoryId),
    );
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({
    super.key,
    required this.category,
    required this.selected,
    required this.onTap,
  });

  /// Nome comprido corta aqui para a vizinha continuar aparecendo.
  static const double _maxWidth = 260;
  static const double _selectedStatusAlpha = 0.78;

  final PodiumCategoryView category;
  final bool selected;
  final VoidCallback onTap;

  Color _statusInk(AppThemeColors colors) {
    if (selected) return colors.canvas.withValues(alpha: _selectedStatusAlpha);
    return category.isViewerHighlighted
        ? colors.onSurface
        : colors.onSurfaceMuted;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final hasStatus = category.railStatus.trim().isNotEmpty;
    return PosterPressable(
      onTap: onTap,
      selected: selected,
      semanticLabel: hasStatus
          ? '${category.categoryName}, ${category.railStatus}'
          : category.categoryName,
      child: Container(
        height: PodiumDockRail.height,
        constraints: const BoxConstraints(maxWidth: _maxWidth),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        decoration: BoxDecoration(
          color: selected ? colors.onSurface : null,
          borderRadius: AppRadii.lgAll,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _line(
              category.categoryName,
              color: selected ? colors.canvas : colors.onSurface,
              weight: FontWeight.w700,
              size: 14,
            ),
            if (hasStatus) ...[
              const SizedBox(height: 2),
              _line(
                category.railStatus,
                color: _statusInk(colors),
                weight: category.isViewerHighlighted
                    ? FontWeight.w700
                    : FontWeight.w500,
                size: 13,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _line(
    String text, {
    required Color color,
    required FontWeight weight,
    required double size,
  }) {
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppTypography.soraRegular(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: 1.25,
        letterSpacing: -0.2,
      ),
    );
  }
}
