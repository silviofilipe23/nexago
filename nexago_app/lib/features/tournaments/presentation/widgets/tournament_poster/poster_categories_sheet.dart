import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/category_filter.dart';
import '../../../domain/tournament_poster_category_groups.dart';
import '../../../domain/tournament_poster_category_schedule.dart';
import '../../../domain/tournament_poster_models.dart';
import 'poster_atoms.dart';
import 'poster_category_group.dart';
import 'poster_category_sheet.dart';
import 'poster_pick_tile.dart';
import 'poster_schedule_tile.dart';

/// Oito linhas cabem sem rolar num aparelho de 844 de altura.
const double _maxHeightFactor = 0.92;

/// "Ver todas" antes do evento: as categorias pelo que o atleta pode fazer.
/// Não inscreve: marcar devolve a escolha para a barra de ação.
Future<PosterCategoryResult?> showPosterPickSheet(
  BuildContext context, {
  required List<PosterCategory> categories,
  required bool athleteKnown,
  required List<CategoryFilterOption> filters,
  String? title,
}) => _showCategoriesSheet(
  context,
  title: title ?? _countTitle(categories.length),
  filters: filters,
  groupsFor: (sheetContext, filterId) => [
    for (final group in buildPosterPickGroups(
      filterPosterCategories(categories, filterId),
      athleteKnown: athleteKnown,
    ))
      PosterCategoryGroup(
        title: group.title,
        rows: [
          for (final category in group.categories)
            PosterPickTile(
              category: category,
              onTap: () => category.selectable
                  ? Navigator.of(sheetContext).pop((
                      category: category,
                      choice: PosterCategoryChoice.toggle,
                    ))
                  : unawaited(_openDetails(sheetContext, category)),
            ),
        ],
      ),
  ],
);

/// "Ver todas" durante e depois do evento: por horário, e o toque abre a
/// categoria.
Future<PosterCategoryResult?> showPosterScheduleSheet(
  BuildContext context, {
  required PosterCategorySchedule schedule,
  required int count,
  required List<CategoryFilterOption> filters,
}) => _showCategoriesSheet(
  context,
  title: _countTitle(count),
  filters: filters,
  groupsFor: (sheetContext, filterId) => [
    for (final group in schedule.filteredGroups(filterId))
      PosterCategoryGroup(
        title: group.title,
        rows: [
          for (final row in group.rows)
            PosterScheduleTile(
              row: row,
              onTap: () => Navigator.of(sheetContext).pop((
                category: row.category,
                choice: PosterCategoryChoice.open,
              )),
            ),
        ],
      ),
  ],
);

String _countTitle(int count) =>
    count == 1 ? '1 categoria' : '$count categorias';

/// Os detalhes abrem por cima; decidir lá fecha as duas folhas.
Future<void> _openDetails(BuildContext context, PosterCategory category) async {
  final result = await showPosterCategorySheet(context, category: category);
  if (result != null && context.mounted) Navigator.of(context).pop(result);
}

typedef _GroupsBuilder =
    List<Widget> Function(BuildContext sheetContext, String filterId);

Future<PosterCategoryResult?> _showCategoriesSheet(
  BuildContext context, {
  required String title,
  required List<CategoryFilterOption> filters,
  required _GroupsBuilder groupsFor,
}) => showPosterSheet<PosterCategoryResult>(
  context,
  title: title,
  ownsLayout: true,
  maxHeightFactor: _maxHeightFactor,
  builder: (_) => _FilteredGroups(filters: filters, groupsFor: groupsFor),
);

class _FilteredGroups extends StatefulWidget {
  const _FilteredGroups({required this.filters, required this.groupsFor});

  final List<CategoryFilterOption> filters;
  final _GroupsBuilder groupsFor;

  @override
  State<_FilteredGroups> createState() => _FilteredGroupsState();
}

class _FilteredGroupsState extends State<_FilteredGroups> {
  final _listKey = GlobalKey();
  final _scroll = ScrollController();
  String _filterId = categoryFilterAllId;

  /// Altura da lista inteira: filtrar não encolhe a folha debaixo do dedo.
  double? _fullHeight;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _pickFilter(String id) {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      _fullHeight ??= _listKey.currentContext?.size?.height;
      _filterId = id;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.filters.isNotEmpty)
          _FilterBar(
            filters: widget.filters,
            selectedId: _filterId,
            onPick: _pickFilter,
          ),
        Flexible(
          child: SizedBox(
            key: _listKey,
            height: _fullHeight,
            child: SingleChildScrollView(
              controller: _scroll,
              padding: EdgeInsets.only(
                bottom: 28 + MediaQuery.viewPaddingOf(context).bottom,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: widget.groupsFor(context, _filterId),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Pílulas "Todas", "Masculino", "Feminino", "Misto".
class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.filters,
    required this.selectedId,
    required this.onPick,
  });

  final List<CategoryFilterOption> filters;
  final String selectedId;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
    child: Row(
      spacing: 8,
      children: [
        for (final filter in filters)
          _FilterPill(
            label: filter.label,
            selected: filter.id == selectedId,
            onTap: () => onPick(filter.id),
          ),
      ],
    ),
  );
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return PosterPressable(
      onTap: onTap,
      semanticLabel: 'Filtrar: $label',
      selected: selected,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Container(
            constraints: const BoxConstraints(minHeight: 32),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: colors.onSurface.withValues(alpha: selected ? 1 : 0.08),
              borderRadius: AppRadii.pillAll,
            ),
            child: Text(
              label,
              style: AppTypography.soraRegular(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: selected ? colors.canvas : colors.onSurface,
                height: 20 / 13,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
