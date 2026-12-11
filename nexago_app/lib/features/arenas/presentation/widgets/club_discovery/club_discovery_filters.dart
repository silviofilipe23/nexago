import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/club_sessions_discovery_logic.dart';

/// Topo da tela "Clubinhos abertos": voltar, "JOGO ABERTO · CIDADE", o título
/// e o botão de filtros (pílula no tablet, ícone no celular), com quantos
/// filtros estão ligados. Sem [onOpenFilters] (nada para filtrar), o botão
/// some.
class ClubDiscoveryHeader extends StatelessWidget {
  const ClubDiscoveryHeader({
    super.key,
    required this.city,
    required this.wide,
    this.activeFilters = 0,
    this.onOpenFilters,
  });

  final String city;
  final bool wide;
  final int activeFilters;
  final VoidCallback? onOpenFilters;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final canPop = Navigator.of(context).canPop();
    final eyebrow =
        city.isEmpty ? 'JOGO ABERTO' : 'JOGO ABERTO · ${city.toUpperCase()}';
    final buttonSize = wide ? 44.0 : 40.0;
    final onFilters = onOpenFilters;

    return Row(
      children: [
        if (canPop) ...[
          _RoundButton(
            key: const Key('clubs-back'),
            size: buttonSize,
            tooltip: 'Voltar',
            onPressed: () => Navigator.of(context).maybePop(),
            child: Icon(
              Icons.chevron_left_rounded,
              size: wide ? 26 : 24,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                eyebrow,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.eyebrow.copyWith(
                  fontSize: wide ? 12 : 11,
                  color: colors.brandText,
                ),
              ),
              SizedBox(height: wide ? 4 : 2),
              Text(
                'Clubinhos abertos',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: wide ? 28 : 22,
                  height: wide ? 34 / 28 : 28 / 22,
                  fontWeight: FontWeight.w700,
                  letterSpacing: wide ? -0.3 : -0.2,
                  color: colors.onSurface,
                ),
              ),
            ],
          ),
        ),
        if (onFilters != null) ...[
          const SizedBox(width: 12),
          if (wide)
            _FilterPill(count: activeFilters, onPressed: onFilters)
          else
            Badge(
              isLabelVisible: activeFilters > 0,
              label: Text('$activeFilters'),
              backgroundColor: AppColors.brand,
              textColor: AppColors.black,
              child: _RoundButton(
                key: const Key('clubs-filters'),
                size: buttonSize,
                tooltip: 'Filtros',
                active: activeFilters > 0,
                onPressed: onFilters,
                child: Icon(
                  Icons.tune_rounded,
                  size: 20,
                  color: colors.brandText,
                ),
              ),
            ),
        ],
      ],
    );
  }
}

BorderSide _activeSide(BuildContext context, bool active) => BorderSide(
      color: active
          ? AppColors.brand.withValues(alpha: 0.5)
          : context.themeColors.onSurface.withValues(alpha: 0.1),
    );

Color _activeFill(BuildContext context, bool active) => active
    ? AppColors.brand.withValues(alpha: 0.16)
    : context.themeColors.surfaceCard;

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    super.key,
    required this.size,
    required this.tooltip,
    required this.onPressed,
    required this.child,
    this.active = false,
  });

  final double size;
  final String tooltip;
  final VoidCallback onPressed;
  final Widget child;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: _activeFill(context, active),
        shape: CircleBorder(side: _activeSide(context, active)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox.square(dimension: size, child: Center(child: child)),
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({required this.count, required this.onPressed});

  final int count;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final active = count > 0;
    return Material(
      key: const Key('clubs-filters'),
      color: _activeFill(context, active),
      shape: StadiumBorder(side: _activeSide(context, active)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.tune_rounded, size: 18, color: colors.brandText),
              const SizedBox(width: 6),
              Text(
                active ? 'Filtros · $count' : 'Filtros',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: colors.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Filtro por dia: chips que rolam no celular; no tablet, um seletor só com
/// a contagem de sessões ao lado.
class ClubDayFilterBar extends StatelessWidget {
  const ClubDayFilterBar({
    super.key,
    required this.days,
    required this.selectedDayKey,
    required this.wide,
    required this.countLabel,
    required this.onSelected,
  });

  final List<ClubDayOption> days;
  final String? selectedDayKey;
  final bool wide;
  final String countLabel;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    List<Widget> chips({required bool boxed}) => [
          for (var i = 0; i < days.length; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            ClubFilterChip(
              key: Key('clubs-day-${days[i].dayKey ?? 'all'}'),
              label: wide ? days[i].wideLabel : days[i].label,
              selected: days[i].dayKey == selectedDayKey,
              boxed: boxed,
              onTap: () => onSelected(days[i].dayKey),
            ),
          ],
        ];

    if (!wide) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: chips(boxed: true)),
      );
    }

    return Row(
      children: [
        Flexible(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: colors.surfaceCard,
                borderRadius: AppRadii.pillAll,
                border: Border.all(
                  color: colors.onSurface.withValues(alpha: 0.05),
                ),
              ),
              child: Row(children: chips(boxed: false)),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          countLabel,
          key: const Key('clubs-count'),
          style: AppTypography.monoMeta.copyWith(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: colors.onSurfaceMuted,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

/// Chip de escolha da tela (dia e painel de filtros): laranja quando
/// escolhido.
class ClubFilterChip extends StatelessWidget {
  const ClubFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.boxed = true,
  });

  final String label;
  final bool selected;

  /// Chip solto: fundo próprio mesmo sem seleção. Dentro do seletor do
  /// tablet, sem fundo.
  final bool boxed;

  /// Nulo desabilita o chip.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final enabled = onTap != null;
    final background = selected
        ? AppColors.brand
        : boxed
            ? colors.surfaceCard
            : Colors.transparent;
    return Semantics(
      selected: selected,
      button: true,
      enabled: enabled,
      child: Opacity(
        opacity: enabled ? 1 : 0.45,
        child: Material(
          color: background,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: selected && !boxed ? 16 : 12,
                vertical: 6,
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: selected ? AppColors.black : colors.onSurfaceMuted,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Um filtro ligado, como pílula que se desliga no "x".
class ClubActiveFilter {
  const ClubActiveFilter({
    required this.id,
    required this.label,
    required this.onClear,
  });

  final String id;
  final String label;
  final VoidCallback onClear;
}

/// Filtros ligados embaixo dos dias, com "Limpar" no fim.
class ClubActiveFiltersRow extends StatelessWidget {
  const ClubActiveFiltersRow({
    super.key,
    required this.filters,
    required this.onClearAll,
  });

  final List<ClubActiveFilter> filters;
  final VoidCallback onClearAll;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final f in filters) ...[
            Material(
              key: Key('clubs-active-${f.id}'),
              color: _activeFill(context, true),
              shape: StadiumBorder(side: _activeSide(context, true)),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: f.onClear,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 5, 8, 5),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        f.label,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: colors.onSurface,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.close_rounded,
                        size: 14,
                        semanticLabel: 'Tirar filtro',
                        color: colors.brandText,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
          ],
          TextButton(
            key: const Key('clubs-active-clear'),
            onPressed: onClearAll,
            style: TextButton.styleFrom(
              foregroundColor: colors.brandText,
              visualDensity: VisualDensity.compact,
              textStyle: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            child: const Text('Limpar'),
          ),
        ],
      ),
    );
  }
}
