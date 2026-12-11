import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/club_sessions_discovery_logic.dart';

/// Topo da tela "Clubinhos abertos": voltar, "JOGO ABERTO · CIDADE", o título
/// e o filtro de arenas (pílula no tablet, ícone no celular). Sem
/// [onFilterArenas] (uma arena só), o filtro some.
class ClubDiscoveryHeader extends StatelessWidget {
  const ClubDiscoveryHeader({
    super.key,
    required this.city,
    required this.wide,
    required this.arenaFilterActive,
    this.onFilterArenas,
  });

  final String city;
  final bool wide;
  final bool arenaFilterActive;
  final VoidCallback? onFilterArenas;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final canPop = Navigator.of(context).canPop();
    final eyebrow =
        city.isEmpty ? 'JOGO ABERTO' : 'JOGO ABERTO · ${city.toUpperCase()}';
    final buttonSize = wide ? 44.0 : 40.0;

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
        if (onFilterArenas != null) ...[
          const SizedBox(width: 12),
          wide
              ? _FilterPill(
                  active: arenaFilterActive, onPressed: onFilterArenas!)
              : _RoundButton(
                  key: const Key('clubs-filter-arenas'),
                  size: buttonSize,
                  tooltip: 'Filtrar arenas',
                  active: arenaFilterActive,
                  onPressed: onFilterArenas!,
                  child: Icon(Icons.tune_rounded,
                      size: 20, color: colors.brandText),
                ),
        ],
      ],
    );
  }
}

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
    final colors = context.themeColors;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active
            ? AppColors.brand.withValues(alpha: 0.16)
            : colors.surfaceCard,
        shape: CircleBorder(
          side: BorderSide(
            color: active
                ? AppColors.brand.withValues(alpha: 0.5)
                : colors.onSurface.withValues(alpha: 0.1),
          ),
        ),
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
  const _FilterPill({required this.active, required this.onPressed});

  final bool active;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Material(
      key: const Key('clubs-filter-arenas'),
      color:
          active ? AppColors.brand.withValues(alpha: 0.16) : colors.surfaceCard,
      shape: StadiumBorder(
        side: BorderSide(
          color: active
              ? AppColors.brand.withValues(alpha: 0.5)
              : colors.onSurface.withValues(alpha: 0.1),
        ),
      ),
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
                'Filtrar arenas',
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
            _DayChip(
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

class _DayChip extends StatelessWidget {
  const _DayChip({
    super.key,
    required this.label,
    required this.selected,
    required this.boxed,
    required this.onTap,
  });

  final String label;
  final bool selected;

  /// Chip solto (celular): fundo próprio mesmo sem seleção.
  final bool boxed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final background = selected
        ? AppColors.brand
        : boxed
            ? colors.surfaceCard
            : Colors.transparent;
    return Semantics(
      selected: selected,
      button: true,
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
    );
  }
}

/// Escolha do bottom sheet de arenas. `arenaId` nulo é "Todas as arenas".
typedef ClubArenaPick = ({String? arenaId});

/// Lista as arenas com clubinho; devolve a escolhida, ou nulo se fechar.
Future<ClubArenaPick?> showClubArenaFilterSheet(
  BuildContext context, {
  required List<({String id, String name})> arenas,
  required String? selectedArenaId,
}) {
  return showModalBottomSheet<ClubArenaPick>(
    context: context,
    showDragHandle: true,
    backgroundColor: context.themeColors.surfaceSheet,
    builder: (sheetContext) {
      final colors = sheetContext.themeColors;
      Widget option(String? id, String name) {
        final selected = id == selectedArenaId;
        return ListTile(
          key: Key('clubs-arena-${id ?? 'all'}'),
          title: Text(
            name,
            style: TextStyle(
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: colors.onSurface,
            ),
          ),
          trailing: selected
              ? Icon(Icons.check_rounded, color: colors.brandText)
              : null,
          onTap: () => Navigator.of(sheetContext).pop((arenaId: id)),
        );
      }

      return SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                'Filtrar arenas',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: colors.onSurface,
                ),
              ),
            ),
            option(null, 'Todas as arenas'),
            for (final a in arenas) option(a.id, a.name),
          ],
        ),
      );
    },
  );
}
