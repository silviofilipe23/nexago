import 'package:flutter/material.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/discovery_spotlight_models.dart';
import 'spotlight_search_field.dart';
import 'spotlight_segmented.dart';
import 'spotlight_tone.dart';

/// Barra superior da tela "Torneios e ligas": voltar, recorte, busca e
/// filtros. Fica por cima do conteúdo; com [searching] vira campo de busca
/// com sugestões logo abaixo.
class SpotlightTopBar extends StatelessWidget {
  const SpotlightTopBar({
    super.key,
    required this.segment,
    required this.onSegmentChanged,
    required this.onBack,
    required this.searching,
    required this.searchController,
    required this.searchFocus,
    required this.onOpenSearch,
    required this.onCloseSearch,
    required this.onOpenFilters,
    required this.onSuggestionTap,
    this.suggestions = const [],
    this.activeFilterCount = 0,
    this.solid = false,
    this.onPhoto = true,
  });

  static const double _gap = AppSpacing.sm;
  static const double _controlHeight = 48;

  /// Entre os controles: apertado para os três recortes caberem inteiros.
  static const double _controlGap = 6;
  static const double _narrowControlGap = AppSpacing.xs;

  /// Altura da linha de controles, sem a área segura de cima.
  static const double contentHeight = _gap + _controlHeight + _gap;

  /// Quanto as sugestões somam a [contentHeight] com a busca aberta.
  static const double suggestionsHeight = _controlHeight + _gap;

  /// Abaixo disto a barra aperta as margens para o segmentado respirar.
  static const double _tightWidth = 375;

  /// Em 320 os três não cabem: aperta mais, para o último aparecer cortado e
  /// mostrar que o segmentado rola.
  static const double _narrowWidth = 360;

  /// Acima disto o texto não cabe nos controles de altura fixa.
  static const double _maxTextScale = 1.5;

  final DiscoveryListSegment segment;
  final ValueChanged<DiscoveryListSegment> onSegmentChanged;
  final VoidCallback onBack;
  final bool searching;
  final TextEditingController searchController;
  final FocusNode searchFocus;
  final VoidCallback onOpenSearch;
  final VoidCallback onCloseSearch;

  /// Nulo enquanto não há dados para filtrar.
  final VoidCallback? onOpenFilters;
  final List<String> suggestions;
  final ValueChanged<String> onSuggestionTap;
  final int activeFilterCount;

  /// Fundo do tema atrás da barra: a lista rolou por baixo dela.
  final bool solid;

  /// Vidro escuro com ícone branco; desligado, superfícies do tema.
  final bool onPhoto;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: _maxTextScale,
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : AppMotion.fast,
        decoration: BoxDecoration(
          color: colors.canvas.withValues(alpha: solid ? 1 : 0),
          border: Border(
            bottom: BorderSide(
              color: colors.outline.withValues(alpha: solid ? 0.4 : 0),
            ),
          ),
        ),
        padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
        child: NexaContentWidth(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final narrow = width < _narrowWidth;
              final margin = switch (width) {
                < _narrowWidth => AppSpacing.sm,
                < _tightWidth => AppSpacing.md,
                _ => AppSpacing.screenH,
              };
              return searching
                  ? _buildSearch(context, margin)
                  : _buildControls(
                      margin,
                      narrow ? _narrowControlGap : _controlGap,
                    );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildControls(double margin, double gap) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: margin, vertical: _gap),
      child: Row(
        children: [
          SpotlightGlassButton(
            icon: Icons.arrow_back_rounded,
            semanticLabel: 'Voltar',
            onTap: onBack,
            onPhoto: onPhoto,
          ),
          SizedBox(width: gap),
          Expanded(
            child: SpotlightSegmented(
              selected: segment,
              onChanged: onSegmentChanged,
              onPhoto: onPhoto,
            ),
          ),
          SizedBox(width: gap),
          SpotlightGlassButton(
            icon: Icons.search_rounded,
            semanticLabel: 'Buscar',
            onTap: onOpenSearch,
            onPhoto: onPhoto,
          ),
          SizedBox(width: gap),
          SpotlightGlassButton(
            icon: Icons.tune_rounded,
            semanticLabel: 'Filtros',
            onTap: onOpenFilters,
            onPhoto: onPhoto,
            badgeCount: activeFilterCount,
          ),
        ],
      ),
    );
  }

  Widget _buildSearch(BuildContext context, double margin) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(margin, _gap, margin - _gap, _gap),
          child: Row(
            children: [
              Expanded(
                child: SpotlightSearchField(
                  controller: searchController,
                  focusNode: searchFocus,
                  onPhoto: onPhoto,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              TextButton(
                onPressed: onCloseSearch,
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, _controlHeight),
                  padding: const EdgeInsets.symmetric(horizontal: _gap),
                  foregroundColor:
                      onPhoto ? AppColors.white : context.themeColors.onSurface,
                  textStyle: AppTypography.soraRegular(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: const Text(
                  'Cancelar',
                  semanticsLabel: 'Cancelar busca',
                  maxLines: 1,
                  softWrap: false,
                ),
              ),
            ],
          ),
        ),
        if (suggestions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: _gap),
            child: SizedBox(
              height: _controlHeight,
              child: ValueListenableBuilder<TextEditingValue>(
                valueListenable: searchController,
                builder: (context, value, _) => ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: EdgeInsets.symmetric(horizontal: margin),
                  itemCount: suggestions.length,
                  separatorBuilder: (_, __) => const SizedBox(width: _gap),
                  itemBuilder: (context, index) => _SuggestionChip(
                    label: suggestions[index],
                    selected: value.text.trim() == suggestions[index],
                    onPhoto: onPhoto,
                    onTap: () => onSuggestionTap(suggestions[index]),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _SuggestionChip extends StatelessWidget {
  const _SuggestionChip({
    required this.label,
    required this.selected,
    required this.onPhoto,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool onPhoto;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final idleFill = onPhoto
        ? AppColors.black.withValues(alpha: 0.72)
        : colors.surfaceRaised;
    final idleInk = onPhoto ? AppColors.white : colors.onSurface;
    final line = onPhoto
        ? AppColors.white.withValues(alpha: 0.16)
        : colors.outline.withValues(alpha: 0.5);
    final fill = onPhoto ? AppColors.onSurface : colors.onSurface;
    final ink = onPhoto ? AppColors.canvas : colors.canvas;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: selected ? fill : idleFill,
        shape: StadiumBorder(side: BorderSide(color: selected ? fill : line)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          borderRadius: AppRadii.pillAll,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Center(
              widthFactor: 1,
              child: Text(
                label,
                maxLines: 1,
                style: AppTypography.soraRegular(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: selected ? ink : idleInk,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
