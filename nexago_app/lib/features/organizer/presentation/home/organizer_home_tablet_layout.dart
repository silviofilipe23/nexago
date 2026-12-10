import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexago_app/core/layout/nexa_bottom_nav_bar.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/features/organizer/domain/tournament_staff/my_tournament_staff_providers.dart';

import '../staff/my_staff_tournaments_section.dart';
import 'organizer_home_events.dart';

/// Qual montagem de "Seus eventos" cabe no espaço da tela.
enum OrganizerHomeLayoutMode {
  /// Celular (e qualquer janela sem barra lateral): coluna única.
  compact,

  /// Tablet em pé: tudo numa coluna, cards em duas colunas e "Torneios que eu
  /// opero" no fim.
  tabletPortrait,

  /// Tablet deitado: eventos à esquerda (8/12) e "Torneios que eu opero" numa
  /// coluna à direita (4/12).
  tabletLandscape;

  /// Largura do conteúdo (já sem a barra lateral) a partir da qual os dois
  /// cards por linha e os três indicadores cabem: iPad mini em pé dá 656.
  static const double tabletMinWidth = 600;

  /// A partir daqui cabe a coluna lateral: iPad 11" e 13" deitados (1.106 e
  /// 1.278). Em pé (até 936) a coluna de 8/12 apertaria cards e indicadores.
  static const double landscapeMinWidth = 1000;

  /// [hasRail]: a casca está com a barra lateral, ou seja, a janela é de
  /// tablet (larga E alta). Celular deitado é largo, mas segue compacto.
  static OrganizerHomeLayoutMode resolve({
    required double width,
    required bool hasRail,
  }) {
    if (!hasRail || width < tabletMinWidth) return compact;
    if (width < landscapeMinWidth) return tabletPortrait;
    return tabletLandscape;
  }
}

/// "Seus eventos" no tablet: indicadores, filtro com busca, cards em duas
/// colunas e "Torneios que eu opero" em lista agrupada — ao lado dos eventos
/// no tablet deitado ([sideColumn]) ou embaixo deles no tablet em pé. Sem
/// torneios como staff, os eventos ocupam a largura toda.
///
/// Só monta a tela: dados, filtro e navegação vêm da `OrganizerHomePage`, a
/// mesma que monta o layout do celular.
class OrganizerHomeTabletLayout extends ConsumerWidget {
  const OrganizerHomeTabletLayout({
    super.key,
    required this.sideColumn,
    required this.banners,
    required this.activeCount,
    required this.closedCount,
    required this.totalEnrolled,
    required this.revenueLabel,
    required this.filter,
    required this.onFilterChanged,
    required this.searchController,
    required this.onSearchChanged,
    required this.cards,
    required this.emptyMessage,
    required this.onOpenPublicProfile,
    required this.onOpenSettings,
  });

  /// Tablet deitado: "Torneios que eu opero" vira coluna à direita.
  final bool sideColumn;

  /// Rascunhos guardados no aparelho, em cima dos indicadores.
  final List<Widget> banners;
  final int activeCount;
  final int closedCount;
  final int totalEnrolled;
  final String revenueLabel;
  final OrganizerEventFilter filter;
  final ValueChanged<OrganizerEventFilter> onFilterChanged;
  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final List<Widget> cards;
  final String emptyMessage;
  final VoidCallback onOpenPublicProfile;
  final VoidCallback onOpenSettings;

  static const double _pagePadding = 24;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasStaffTournaments =
        (ref.watch(myTournamentStaffEntriesProvider).valueOrNull ?? const [])
            .isNotEmpty;
    // Deitado o respiro é maior; em pé as seções ficam mais juntas.
    final sectionGap = sideColumn ? 24.0 : 16.0;
    final bottomClearance = nexaBottomNavBarHeight(context) +
        MediaQuery.viewPaddingOf(context).bottom +
        _pagePadding;

    final events = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final banner in banners) ...[banner, const SizedBox(height: 16)],
        _KpiStrip(
          activeCount: activeCount,
          closedCount: closedCount,
          totalEnrolled: totalEnrolled,
          revenueLabel: revenueLabel,
          shortLabels: !sideColumn,
          gap: sideColumn ? 16 : 12,
        ),
        SizedBox(height: sectionGap),
        Row(
          children: [
            _FilterSegments(selected: filter, onChanged: onFilterChanged),
            const Spacer(),
            const SizedBox(width: 12),
            SizedBox(
              width: sideColumn ? 256 : 224,
              child: _SearchField(
                controller: searchController,
                onChanged: onSearchChanged,
              ),
            ),
          ],
        ),
        SizedBox(height: sectionGap),
        if (cards.isEmpty)
          _EmptyEvents(message: emptyMessage)
        else
          _TwoColumnGrid(gap: sideColumn ? 16 : 12, children: cards),
      ],
    );

    const staff = MyStaffTournamentsSection(insetGrouped: true);
    return ListView(
      padding: EdgeInsets.fromLTRB(
        _pagePadding,
        12,
        _pagePadding,
        bottomClearance,
      ),
      children: [
        _Header(
          onOpenPublicProfile: onOpenPublicProfile,
          onOpenSettings: onOpenSettings,
        ),
        SizedBox(height: sectionGap),
        if (!hasStaffTournaments)
          events
        else if (sideColumn)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 8, child: events),
              const SizedBox(width: 24),
              const Expanded(flex: 4, child: staff),
            ],
          )
        else ...[
          events,
          const SizedBox(height: 20),
          staff,
        ],
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.onOpenPublicProfile,
    required this.onOpenSettings,
  });

  final VoidCallback onOpenPublicProfile;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final ring = BorderSide(color: colors.onSurface.withValues(alpha: 0.10));
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'MODO ORGANIZADOR',
                style: AppTypography.mono(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: colors.brandText,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Seus eventos',
                style: AppTypography.soraRegular(
                  fontSize: 36,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  height: 1.15,
                  color: colors.onSurface,
                ),
              ),
            ],
          ),
        ),
        Material(
          color: colors.surfaceCard,
          shape: StadiumBorder(side: ring),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onOpenPublicProfile,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 4, 14, 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: colors.surfaceRaised,
                    child: Icon(
                      Icons.storefront_outlined,
                      size: 20,
                      color: colors.brandText,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Perfil público',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: colors.onSurface,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: colors.onSurfaceMuted,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Tooltip(
          message: 'Configurações da conta',
          child: Material(
            color: colors.surfaceCard,
            shape: CircleBorder(side: ring),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onOpenSettings,
              child: const SizedBox(
                width: 44,
                height: 44,
                child: Icon(Icons.tune_rounded, size: 22),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _KpiStrip extends StatelessWidget {
  const _KpiStrip({
    required this.activeCount,
    required this.closedCount,
    required this.totalEnrolled,
    required this.revenueLabel,
    required this.shortLabels,
    required this.gap,
  });

  final int activeCount;
  final int closedCount;
  final int totalEnrolled;
  final String revenueLabel;

  /// Tablet em pé: "ATIVOS" no lugar de "EVENTOS ATIVOS".
  final bool shortLabels;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _KpiTile(
              label: shortLabels ? 'ATIVOS' : 'EVENTOS ATIVOS',
              icon: Icons.emoji_events_rounded,
              iconColor: colors.brandText,
              value: '$activeCount',
              caption: closedCount == 0
                  ? null
                  : '$closedCount encerrado${closedCount == 1 ? '' : 's'}',
            ),
          ),
          SizedBox(width: gap),
          Expanded(
            child: _KpiTile(
              label: 'INSCRITOS',
              icon: Icons.group_add_outlined,
              iconColor: colors.onSurfaceMuted,
              value: '$totalEnrolled',
              caption: 'no total',
            ),
          ),
          SizedBox(width: gap),
          Expanded(
            child: _KpiTile(
              label: 'ARRECADADO',
              icon: Icons.payments_outlined,
              iconColor: colors.win,
              iconBackground: colors.win.withValues(alpha: 0.16),
              value: revenueLabel,
              valueColor: colors.win,
            ),
          ),
        ],
      ),
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.label,
    required this.icon,
    required this.iconColor,
    required this.value,
    this.iconBackground,
    this.valueColor,
    this.caption,
  });

  final String label;
  final IconData icon;
  final Color iconColor;
  final Color? iconBackground;
  final String value;
  final Color? valueColor;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final caption = this.caption;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.onSurface.withValues(alpha: 0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.mono(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.3,
                    color: colors.onSurfaceMuted,
                  ),
                ),
              ),
              CircleAvatar(
                radius: 16,
                backgroundColor: iconBackground ?? colors.surfaceRaised,
                child: Icon(icon, size: 18, color: iconColor),
              ),
            ],
          ),
          const Spacer(),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // Valor grande encolhe em vez de cortar ("R$ 12,5 mil").
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    style: AppTypography.soraRegular(
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                      height: 1.1,
                      color: valueColor ?? colors.onSurface,
                    ),
                  ),
                ),
              ),
              if (caption != null) ...[
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    caption,
                    style:
                        TextStyle(fontSize: 13, color: colors.onSurfaceMuted),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _FilterSegments extends StatelessWidget {
  const _FilterSegments({required this.selected, required this.onChanged});

  final OrganizerEventFilter selected;
  final ValueChanged<OrganizerEventFilter> onChanged;

  static const _labels = {
    OrganizerEventFilter.all: 'Tudo',
    OrganizerEventFilter.leagues: 'Ligas',
    OrganizerEventFilter.tournaments: 'Torneios',
  };

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Container(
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
          for (final entry in _labels.entries)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: _Segment(
                label: entry.value,
                selected: entry.key == selected,
                onTap: () => onChanged(entry.key),
              ),
            ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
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
        color: selected ? AppColors.brand : Colors.transparent,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: selected ? AppColors.black : colors.onSurfaceMuted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: BorderSide(color: color, width: width),
        );
    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      style: TextStyle(fontSize: 14, color: colors.onSurface),
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: colors.surfaceCard,
        hintText: 'Buscar evento',
        hintStyle: TextStyle(fontSize: 14, color: colors.onSurfaceMuted),
        prefixIcon: Icon(
          Icons.search_rounded,
          size: 20,
          color: colors.onSurfaceMuted,
        ),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Limpar busca',
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: () {
                  controller.clear();
                  onChanged('');
                },
              ),
        contentPadding: const EdgeInsets.symmetric(vertical: 10),
        enabledBorder: border(colors.onSurface.withValues(alpha: 0.10), 1),
        focusedBorder: border(AppColors.brand, 2),
      ),
    );
  }
}

/// Dois cards por linha, da mesma altura, para os botões ficarem alinhados.
class _TwoColumnGrid extends StatelessWidget {
  const _TwoColumnGrid({required this.gap, required this.children});

  final double gap;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i += 2) ...[
          if (i > 0) SizedBox(height: gap),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: children[i]),
                SizedBox(width: gap),
                Expanded(
                  child: i + 1 < children.length
                      ? children[i + 1]
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _EmptyEvents extends StatelessWidget {
  const _EmptyEvents({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.onSurface.withValues(alpha: 0.05)),
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 14,
          height: 1.45,
          color: colors.onSurfaceMuted,
        ),
      ),
    );
  }
}
