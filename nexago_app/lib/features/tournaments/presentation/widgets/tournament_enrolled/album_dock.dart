import 'package:flutter/material.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/enrolled_album/enrolled_album_view.dart';
import '../tournament_poster/poster_atoms.dart';
import 'album_dock_rail.dart';
import 'album_palette.dart';

/// A base do polegar: o trilho de categorias e a única ação laranja da tela,
/// ou o motivo de não haver ação. Vai por cima da rolagem, encostada embaixo.
class AlbumDock extends StatelessWidget {
  const AlbumDock({
    super.key,
    required this.categories,
    required this.selectedCategoryId,
    required this.onSelectCategory,
    required this.onAction,
  });

  static const double _footerHeight = 56;
  static const double _topWithRail = 8;
  static const double _topAlone = 16;
  static const double _railGap = 12;
  static const double _bottomGap = 20;
  static const double _insetGap = 4;

  /// Texto maior que isto não cabe na altura do trilho e do botão.
  static const double _maxTextScale = 1.3;

  final List<EnrolledAlbumCategory> categories;
  final String selectedCategoryId;
  final ValueChanged<String> onSelectCategory;
  final ValueChanged<EnrolledAlbumAction> onAction;

  static bool _hasRail(List<EnrolledAlbumCategory> categories) =>
      categories.length > 1;

  static EnrolledAlbumCategory? _find(
    List<EnrolledAlbumCategory> categories,
    String id,
  ) {
    for (final category in categories) {
      if (category.id == id) return category;
    }
    return null;
  }

  static bool _hasFooter(EnrolledAlbumCategory? category) =>
      category != null &&
      (category.action != null || (category.blockedLine ?? '').isNotEmpty);

  /// Altura que a base ocupa nesta categoria, com a área segura: é o que a
  /// página reserva no fim da rolagem. Zero quando não há o que mostrar.
  static double heightOf(
    BuildContext context, {
    required List<EnrolledAlbumCategory> categories,
    required String selectedCategoryId,
  }) => _height(
    context,
    hasRail: _hasRail(categories),
    hasFooter: _hasFooter(_find(categories, selectedCategoryId)),
  );

  /// A maior altura possível (trilho e botão): a do esqueleto.
  static double fullHeightOf(BuildContext context) =>
      _height(context, hasRail: true, hasFooter: true);

  static double _height(
    BuildContext context, {
    required bool hasRail,
    required bool hasFooter,
  }) {
    if (!hasRail && !hasFooter) return 0;
    final inset = MediaQuery.viewPaddingOf(context).bottom;
    return (hasRail ? _topWithRail + AlbumDockRail.height : _topAlone) +
        (hasRail && hasFooter ? _railGap : 0) +
        (hasFooter ? _footerHeight : 0) +
        (inset > 0 ? inset + _insetGap : _bottomGap);
  }

  @override
  Widget build(BuildContext context) {
    final category = _find(categories, selectedCategoryId);
    final hasRail = _hasRail(categories);
    final hasFooter = _hasFooter(category);
    if (!hasRail && !hasFooter) return const SizedBox.shrink();

    return AlbumDockSurface(
      height: _height(context, hasRail: hasRail, hasFooter: hasFooter),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: _maxTextScale,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: hasRail ? _topWithRail : _topAlone),
            if (hasRail)
              AlbumDockRail(
                categories: categories,
                selectedCategoryId: selectedCategoryId,
                onSelect: onSelectCategory,
              ),
            if (hasRail && hasFooter) const SizedBox(height: _railGap),
            if (category != null && hasFooter)
              NexaContentWidth(
                child: Container(
                  height: _footerHeight,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.screenH,
                  ),
                  child: _footer(category),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _footer(EnrolledAlbumCategory category) {
    final action = category.action;
    if (action == null) return _BlockedLine(text: category.blockedLine ?? '');
    return PosterPillButton(
      label: action.label,
      onTap: () => onAction(action),
      height: _footerHeight,
      expand: true,
    );
  }
}

/// Por que não há botão nesta categoria.
class _BlockedLine extends StatelessWidget {
  const _BlockedLine({required this.text});

  static const double _iconSize = 20;

  final String text;

  @override
  Widget build(BuildContext context) {
    final ink = AlbumPalette.of(context).inkSoft;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: AppSpacing.sm,
      children: [
        Icon(Icons.lock_outline_rounded, size: _iconSize, color: ink),
        Flexible(
          child: Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: ink,
              height: 20 / 14,
            ),
          ),
        ),
      ],
    );
  }
}

/// A superfície da base: cantos de cima arredondados, fio no topo e o
/// conteúdo apagando ao chegar nela. Muda de altura com uma animação curta.
class AlbumDockSurface extends StatelessWidget {
  const AlbumDockSurface({
    super.key,
    required this.height,
    required this.child,
  });

  static const double _shadowBlur = 24;
  static const Offset _shadowOffset = Offset(0, -12);
  static const double _darkShadowAlpha = 0.6;
  static const double _lightShadowAlpha = 0.06;
  static const BorderRadius _radius = BorderRadius.vertical(
    top: Radius.circular(28),
  );

  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = AlbumPalette.of(context);
    return AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : AppMotion.base,
      curve: AppMotion.curve,
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: palette.dock,
        borderRadius: _radius,
        border: Border(top: BorderSide(color: palette.hairline)),
        boxShadow: [
          BoxShadow(
            color: AppColors.black.withValues(
              alpha: palette.isDark ? _darkShadowAlpha : _lightShadowAlpha,
            ),
            offset: _shadowOffset,
            blurRadius: _shadowBlur,
          ),
        ],
      ),
      // Enquanto a altura anima o conteúdo fica do tamanho final, cortado.
      child: OverflowBox(
        alignment: Alignment.topCenter,
        minHeight: height,
        maxHeight: height,
        child: child,
      ),
    );
  }
}
