import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/ranking_list_models.dart';

/// O recorte da tela numa linha só: "Filtros", os filtros ligados (com ×) e
/// "Limpar", depois o que ainda está aberto e o contexto (temporada e
/// esporte). Chip com seta abre a folha de filtros. É o mesmo recorte que o
/// "Compartilhar" leva.
class RankingFilterChipsRow extends StatelessWidget {
  const RankingFilterChipsRow({
    super.key,
    required this.filter,
    required this.sportLabel,
    required this.onChanged,
    required this.onOpenFilters,
    this.horizontalPadding = AppSpacing.screenH,
  });

  static const height = 44.0;

  final RankingPageFilter filter;
  final String sportLabel;
  final ValueChanged<RankingPageFilter> onChanged;
  final VoidCallback onOpenFilters;
  final double horizontalPadding;

  @override
  Widget build(BuildContext context) {
    final isTeam = filter.mode == RankingListMode.teams;
    final cuts = <({String name, String? value, RankingPageFilter without})>[
      (
        name: 'Gênero',
        value: filter.gender == RankingGenderFilter.all
            ? null
            : filter.gender.label,
        without: filter.copyWith(gender: RankingGenderFilter.all),
      ),
      (
        name: 'Nível',
        value:
            filter.level == RankingLevelFilter.all ? null : filter.level.label,
        without: filter.copyWith(level: RankingLevelFilter.all),
      ),
      // Linha individual não tem dupla/trio/quarteto/quinteto.
      if (isTeam)
        (
          name: 'Formato',
          value: filter.format == RankingFormatFilter.all
              ? null
              : filter.format.label,
          without: filter.copyWith(format: RankingFormatFilter.all),
        ),
    ];
    final active = cuts.where((c) => c.value != null).toList();
    final season = filter.isGeneralMode ? 'Geral' : '${filter.year}';

    final chips = <Widget>[
      _Chip(
        key: const Key('ranking-filters-button'),
        label: 'Filtros',
        // O ícone cheio avisa que a lista está recortada.
        leading: filter.hasActiveFilters
            ? Icons.filter_alt_rounded
            : Icons.tune_rounded,
        semanticLabel: filter.hasActiveFilters
            ? 'Filtros, ${active.length} '
                '${active.length == 1 ? 'ativo' : 'ativos'}'
            : 'Filtros',
        onTap: onOpenFilters,
      ),
      for (final cut in active)
        _Chip(
          key: ValueKey('ranking-filter-chip-${cut.value}'),
          label: cut.value!,
          trailing: Icons.close_rounded,
          selected: true,
          semanticLabel: 'Remover filtro ${cut.value}',
          onTap: () => onChanged(cut.without),
        ),
      if (active.isNotEmpty)
        _ClearButton(
          onTap: () => onChanged(
            filter.copyWith(
              gender: RankingGenderFilter.all,
              level: RankingLevelFilter.all,
              format: RankingFormatFilter.all,
            ),
          ),
        ),
      for (final cut in cuts)
        if (cut.value == null)
          _Chip(
            label: cut.name,
            trailing: Icons.keyboard_arrow_down_rounded,
            semanticLabel: '${cut.name}: todos',
            onTap: onOpenFilters,
          ),
      _Chip(
        label: season,
        trailing: Icons.keyboard_arrow_down_rounded,
        semanticLabel: 'Temporada: $season',
        onTap: onOpenFilters,
      ),
      _Chip(
        label: sportLabel,
        trailing: Icons.keyboard_arrow_down_rounded,
        semanticLabel: 'Esporte: $sportLabel',
        onTap: onOpenFilters,
      ),
    ];

    return SizedBox(
      height: height,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
        child: Row(
          children: [
            for (final (i, chip) in chips.indexed) ...[
              if (i > 0) const SizedBox(width: AppSpacing.sm),
              chip,
            ],
          ],
        ),
      ),
    );
  }
}

/// Pílula de 36 num alvo de toque de 44.
class _Chip extends StatelessWidget {
  const _Chip({
    super.key,
    required this.label,
    required this.semanticLabel,
    required this.onTap,
    this.leading,
    this.trailing,
    this.selected = false,
  });

  static const _pillHeight = 36.0;

  final String label;
  final String semanticLabel;
  final VoidCallback onTap;
  final IconData? leading;
  final IconData? trailing;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Semantics(
      container: true,
      button: true,
      label: semanticLabel,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: RankingFilterChipsRow.height,
          child: Center(
            child: Container(
              height: _pillHeight,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              decoration: BoxDecoration(
                color: selected
                    ? AppColors.brand.withValues(alpha: 0.14)
                    : colors.surfaceRaised,
                borderRadius: AppRadii.pillAll,
                border: Border.all(
                  color: selected
                      ? AppColors.brand.withValues(alpha: 0.45)
                      : colors.onSurface.withValues(alpha: 0.1),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (leading != null) ...[
                    Icon(leading, size: 18, color: colors.onSurface),
                    const SizedBox(width: AppSpacing.sm),
                  ],
                  Text(
                    label,
                    maxLines: 1,
                    style: AppTypography.soraRegular(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: colors.onSurface,
                    ),
                  ),
                  if (trailing != null) ...[
                    const SizedBox(width: 6),
                    Icon(trailing, size: 16, color: colors.onSurface),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ClearButton extends StatelessWidget {
  const _ClearButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: 'Limpar filtros',
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        key: const Key('ranking-filter-chips-clear'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: RankingFilterChipsRow.height,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: Center(
              child: Text(
                'Limpar',
                style: AppTypography.soraRegular(
                  fontSize: 14,
                  color: context.themeColors.brandText,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
