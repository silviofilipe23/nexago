import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/enrolled_album/enrolled_album_view.dart';
import '../tournament_poster/poster_atoms.dart';
import 'album_palette.dart';

/// Folha "Categorias": devolve o id tocado, ou nulo se fechou sem escolher.
///
/// Mesma casca de `showPosterSheet`, sem título próprio nem X: os títulos são
/// os grupos.
Future<String?> showAlbumCategoriesSheet(
  BuildContext context, {
  required EnrolledAlbumView view,
  required String currentCategoryId,
}) {
  final palette = AlbumPalette.of(context);
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    // No claro a folha é branca: a linha atual usa o tom que seria o dela.
    backgroundColor: palette.isDark ? palette.sheet : palette.dock,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.xl)),
    ),
    clipBehavior: Clip.antiAlias,
    builder: (_) => _CategoriesSheet(view: view, currentId: currentCategoryId),
  );
}

class _CategoriesSheet extends StatelessWidget {
  const _CategoriesSheet({required this.view, required this.currentId});

  static const double _maxHeightFactor = 0.85;

  final EnrolledAlbumView view;
  final String currentId;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Categorias',
      container: true,
      explicitChildNodes: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * _maxHeightFactor,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _Handle(),
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.sm,
                  0,
                  AppSpacing.sm,
                  AppSpacing.xxl + MediaQuery.viewPaddingOf(context).bottom,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [for (final group in view.groups) ..._group(group)],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _group(EnrolledAlbumCategoryGroup group) => [
    _GroupTitle(group.title),
    for (final id in group.categoryIds)
      if (view.categoryById(id) case final category?)
        _CategoryRow(category: category, selected: id == currentId),
  ];
}

class _Handle extends StatelessWidget {
  const _Handle();

  static const double _width = 36;
  static const double _height = 4;
  static const double _alpha = 0.28;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 10),
      child: Center(
        child: Container(
          width: _width,
          height: _height,
          decoration: BoxDecoration(
            color: AlbumPalette.of(context).ink.withValues(alpha: _alpha),
            borderRadius: AppRadii.pillAll,
          ),
        ),
      ),
    );
  }
}

class _GroupTitle extends StatelessWidget {
  const _GroupTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        0,
      ),
      child: Semantics(
        header: true,
        child: Text(
          title,
          style: AppTypography.soraRegular(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: AlbumPalette.of(context).ink,
            height: 32 / 20,
            letterSpacing: -0.5,
          ),
        ),
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({required this.category, required this.selected});

  static const double _minHeight = 64;
  static const BorderRadius _radius = BorderRadius.all(Radius.circular(20));

  final EnrolledAlbumCategory category;
  final bool selected;

  String get _semanticLabel => [
    category.name,
    if (category.railStatus.isNotEmpty) category.railStatus,
    category.sheetCounter,
  ].join(', ');

  @override
  Widget build(BuildContext context) {
    final palette = AlbumPalette.of(context);
    return PosterPressable(
      semanticLabel: _semanticLabel,
      selected: selected,
      onTap: () => Navigator.of(context).pop(category.id),
      child: Container(
        constraints: const BoxConstraints(minHeight: _minHeight),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: selected ? palette.tileMine : null,
          borderRadius: _radius,
        ),
        child: Row(
          spacing: AppSpacing.md,
          children: [
            Expanded(child: _texts(palette)),
            Text(
              category.sheetCounter,
              style: AppTypography.mono(
                fontSize: 14,
                color: palette.ink,
                height: 20 / 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _texts(AlbumPalette palette) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          category.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.soraRegular(
            fontSize: 16,
            color: palette.ink,
            height: 20 / 16,
            letterSpacing: -0.3,
          ),
        ),
        if (category.railStatus.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            category.railStatus,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: palette.tone(category.railTone),
              height: 20 / 14,
            ),
          ),
        ],
      ],
    );
  }
}
