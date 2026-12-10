import 'package:flutter/material.dart';
import 'package:nexago_app/core/layout/nexa_breakpoints.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';

import '../../domain/match_ops/match_ops_providers.dart';

/// Seção da Central em que a partida aparece.
enum OrganizerMatchCenterSection { live, upcoming, finished }

/// Layout da Central de partidas no tablet: cabeçalho com as ações (Fila,
/// Programação e "…") no lugar da barra inferior do celular, filtro de status
/// segmentado com as categorias ao lado e as partidas em capas.
class OrganizerMatchCenterTabletLayout extends StatelessWidget {
  const OrganizerMatchCenterTabletLayout({
    super.key,
    required this.eyebrow,
    required this.filter,
    required this.totalCount,
    required this.liveCount,
    required this.onCourtCount,
    required this.onFilter,
    required this.categories,
    required this.selectedCategory,
    required this.onCategory,
    required this.sections,
    required this.cardBuilder,
    required this.onBack,
    required this.onQueue,
    required this.onSchedule,
    required this.onInsights,
  });

  final String eyebrow;
  final OrganizerMatchCenterFilter filter;
  final int totalCount;
  final int liveCount;
  final int onCourtCount;
  final ValueChanged<OrganizerMatchCenterFilter> onFilter;

  /// Categorias do filtro: id e rótulo, na ordem da tela.
  final List<(String, String)> categories;
  final String selectedCategory;
  final ValueChanged<String> onCategory;

  final OrganizerMatchCenterSections sections;
  final Widget Function(OrganizerMatchRow row, OrganizerMatchCenterSection)
      cardBuilder;

  final VoidCallback onBack;
  final VoidCallback onQueue;
  final VoidCallback onSchedule;
  final VoidCallback onInsights;

  /// Janela grande o bastante para este layout: a mesma regra da barra
  /// lateral (largura e altura de tablet). Celular, mesmo deitado, fica fora.
  static bool appliesTo(Size window) =>
      NexaBreakpoints.usesNavigationRail(window);

  static const double pagePadding = 24;
  static const double gap = 16;

  @override
  Widget build(BuildContext context) {
    final isEmpty = sections.live.isEmpty &&
        sections.upcoming.isEmpty &&
        sections.finished.isEmpty;

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            pagePadding,
            pagePadding,
            pagePadding,
            0,
          ),
          sliver: SliverList.list(
            children: [
              _Header(
                eyebrow: eyebrow,
                onBack: onBack,
                onQueue: onQueue,
                onSchedule: onSchedule,
                onInsights: onInsights,
              ),
              const SizedBox(height: gap),
              _FilterBar(
                filter: filter,
                totalCount: totalCount,
                liveCount: liveCount,
                onCourtCount: onCourtCount,
                onFilter: onFilter,
                categories: categories,
                selectedCategory: selectedCategory,
                onCategory: onCategory,
              ),
            ],
          ),
        ),
        ..._section(
          title: 'ACONTECENDO AGORA',
          trailing: '${sections.live.length} ao vivo',
          rows: sections.live,
          section: OrganizerMatchCenterSection.live,
        ),
        ..._section(
          title: 'A SEGUIR · PRÓXIMAS A ENTRAR',
          trailing: _plural(sections.upcoming.length, 'partida', 'partidas') +
              ' na fila',
          rows: sections.upcoming,
          section: OrganizerMatchCenterSection.upcoming,
        ),
        ..._section(
          title: 'ENCERRADAS',
          trailing:
              _plural(sections.finished.length, 'encerrada', 'encerradas'),
          rows: sections.finished,
          section: OrganizerMatchCenterSection.finished,
        ),
        if (isEmpty)
          const SliverPadding(
            padding: EdgeInsets.all(32),
            sliver: SliverToBoxAdapter(
              child: Center(child: Text('Nenhuma partida encontrada.')),
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: pagePadding)),
      ],
    );
  }

  static String _plural(int count, String one, String many) =>
      '$count ${count == 1 ? one : many}';

  List<Widget> _section({
    required String title,
    required String trailing,
    required List<OrganizerMatchRow> rows,
    required OrganizerMatchCenterSection section,
  }) {
    if (rows.isEmpty) return const [];
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(
          pagePadding + 4,
          gap,
          pagePadding + 4,
          gap,
        ),
        sliver: SliverToBoxAdapter(
          child: _SectionLabel(
            title: title,
            trailing: trailing,
            live: section == OrganizerMatchCenterSection.live,
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: pagePadding),
        sliver: SliverList.separated(
          itemCount: rows.length,
          separatorBuilder: (_, __) => const SizedBox(height: gap),
          itemBuilder: (context, i) => cardBuilder(rows[i], section),
        ),
      ),
    ];
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.eyebrow,
    required this.onBack,
    required this.onQueue,
    required this.onSchedule,
    required this.onInsights,
  });

  final String eyebrow;
  final VoidCallback onBack;
  final VoidCallback onQueue;
  final VoidCallback onSchedule;
  final VoidCallback onInsights;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Row(
      children: [
        _CircleButton(
          icon: Icons.chevron_left_rounded,
          tooltip: 'Voltar',
          onPressed: onBack,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                eyebrow.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.3,
                  height: 16 / 12,
                  color: colors.brandText,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Central de partidas',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.soraRegular(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                  height: 34 / 28,
                  color: colors.onSurface,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        _PillButton(
          icon: Icons.format_list_bulleted_rounded,
          label: 'Fila',
          onPressed: onQueue,
        ),
        const SizedBox(width: 8),
        _PillButton(
          icon: Icons.calendar_month_rounded,
          label: 'Programação',
          onPressed: onSchedule,
          prominent: true,
        ),
        const SizedBox(width: 8),
        _CircleButton(
          icon: Icons.more_horiz_rounded,
          tooltip: 'Mais opções',
          onPressed: onInsights,
        ),
      ],
    );
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  static const double size = 44;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: colors.surfaceCard,
        shape: CircleBorder(
          side: BorderSide(color: colors.onSurface.withValues(alpha: 0.10)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(icon, size: 22, color: colors.onSurface),
          ),
        ),
      ),
    );
  }
}

class _PillButton extends StatelessWidget {
  const _PillButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.prominent = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final bool prominent;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final fg = prominent ? AppColors.black : colors.onSurface;
    return Material(
      color: prominent ? AppColors.brand : colors.surfaceCard,
      shape: StadiumBorder(
        side: prominent
            ? BorderSide.none
            : BorderSide(color: colors.onSurface.withValues(alpha: 0.10)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: prominent ? fg : colors.onSurfaceMuted,
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  height: 20 / 14,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.filter,
    required this.totalCount,
    required this.liveCount,
    required this.onCourtCount,
    required this.onFilter,
    required this.categories,
    required this.selectedCategory,
    required this.onCategory,
  });

  final OrganizerMatchCenterFilter filter;
  final int totalCount;
  final int liveCount;
  final int onCourtCount;
  final ValueChanged<OrganizerMatchCenterFilter> onFilter;
  final List<(String, String)> categories;
  final String selectedCategory;
  final ValueChanged<String> onCategory;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: ShapeDecoration(
            color: colors.surfaceCard,
            shape: StadiumBorder(
              side: BorderSide(color: colors.onSurface.withValues(alpha: 0.05)),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _StatusTab(
                label: 'Tudo',
                count: totalCount,
                selected: filter == OrganizerMatchCenterFilter.all,
                onTap: () => onFilter(OrganizerMatchCenterFilter.all),
              ),
              const SizedBox(width: 4),
              _StatusTab(
                label: 'Ao vivo',
                count: liveCount,
                dotColor: colors.live,
                selected: filter == OrganizerMatchCenterFilter.live,
                onTap: () => onFilter(OrganizerMatchCenterFilter.live),
              ),
              const SizedBox(width: 4),
              _StatusTab(
                label: 'Em quadra',
                count: onCourtCount,
                dotColor: colors.brandText,
                selected: filter == OrganizerMatchCenterFilter.onCourt,
                onTap: () => onFilter(OrganizerMatchCenterFilter.onCourt),
              ),
            ],
          ),
        ),
        if (categories.isNotEmpty) ...[
          const SizedBox(width: 12),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                reverse: true,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _CategoryChip(
                      label: 'Todas',
                      selected: selectedCategory.isEmpty,
                      onTap: () => onCategory(''),
                    ),
                    for (final (id, label) in categories) ...[
                      const SizedBox(width: 8),
                      _CategoryChip(
                        label: label,
                        selected: selectedCategory == id,
                        onTap: () => onCategory(id),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _StatusTab extends StatelessWidget {
  const _StatusTab({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
    this.dotColor,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final fg = selected ? AppColors.black : colors.onSurfaceMuted;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? AppColors.brand : Colors.transparent,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (dotColor != null) ...[
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: dotColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    height: 20 / 14,
                    color: fg,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '$count',
                  style: AppTypography.mono(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.3,
                    height: 16 / 12,
                    color: fg,
                  ).copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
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
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? colors.surfaceRaised : colors.surfaceCard,
        shape: StadiumBorder(
          side: BorderSide(
            color: selected
                ? colors.brandText.withValues(alpha: 0.4)
                : colors.onSurface.withValues(alpha: 0.10),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3,
                height: 16 / 12,
                color: selected ? colors.brandText : colors.onSurfaceMuted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({
    required this.title,
    required this.trailing,
    required this.live,
  });

  final String title;
  final String trailing;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.3,
              height: 16 / 12,
              color: colors.onSurfaceMuted,
            ),
          ),
        ),
        if (live) ...[
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: colors.live,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
        ],
        Text(
          trailing,
          style: AppTypography.mono(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.3,
            height: 16 / 12,
            color: colors.onSurfaceMuted,
          ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
        ),
      ],
    );
  }
}
