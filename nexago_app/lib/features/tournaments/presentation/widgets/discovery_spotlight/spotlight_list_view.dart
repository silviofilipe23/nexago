import 'package:flutter/material.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/ui/app_status_views.dart';
import '../../../domain/discovery_spotlight_models.dart';
import 'spotlight_list_hero.dart';
import 'spotlight_my_cards_strip.dart';
import 'spotlight_row_tile.dart';

/// Modo lista da tela "Torneios e ligas": capa e título no topo, o que é do
/// atleta primeiro e depois as seções. Rola por baixo da barra da página.
class SpotlightListView extends StatelessWidget {
  const SpotlightListView({
    super.key,
    required this.sections,
    required this.summaryLabel,
    required this.onOpenRow,
    required this.onOpenMine,
    required this.onRefresh,
    required this.topInset,
    this.bottomInset = 0,
    this.controller,
    this.heroCoverUrl,
    this.heroSport = '',
    this.leaguesError,
  });

  final SpotlightListSections sections;
  final String summaryLabel;
  final ValueChanged<SpotlightRow> onOpenRow;
  final ValueChanged<SpotlightMyCard> onOpenMine;
  final Future<void> Function() onRefresh;

  /// Altura da barra superior, com a área segura de cima.
  final double topInset;

  /// Espaço do botão redondo flutuante + área segura de baixo.
  final double bottomInset;
  final ScrollController? controller;
  final String? heroCoverUrl;
  final String heroSport;

  /// Falha ao carregar as ligas: vira um aviso antes das seções. O detalhe
  /// técnico não vai para a tela.
  final Object? leaguesError;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Material(
      color: colors.canvas,
      child: RefreshIndicator(
        onRefresh: onRefresh,
        color: AppColors.brand,
        backgroundColor: colors.surfaceRaised,
        edgeOffset: topInset,
        child: CustomScrollView(
          controller: controller,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          slivers: [
            SliverToBoxAdapter(
              child: SpotlightListHero(
                topInset: topInset,
                summaryLabel: summaryLabel,
                coverUrl: heroCoverUrl,
                sport: heroSport,
              ),
            ),
            if (leaguesError != null)
              const SliverToBoxAdapter(
                child: AppInlineErrorView(
                  message: 'Não foi possível carregar as ligas.',
                ),
              ),
            if (sections.mine.isNotEmpty) ..._mineSlivers(),
            ..._rowSlivers('Ao vivo agora', sections.live),
            ..._rowSlivers('Ligas', sections.leagues),
            ..._rowSlivers('Próximos torneios', sections.upcoming),
            ..._rowSlivers('Concluídos', sections.completed),
            SliverToBoxAdapter(
              child: SizedBox(height: bottomInset + AppSpacing.xxl),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _mineSlivers() => [
        const SliverNexaContentWidth(
          sliver: SliverToBoxAdapter(
            child: _SectionTitle('Seus torneios', top: 20, bottom: 12),
          ),
        ),
        SliverNexaContentWidth(
          sliver: SliverToBoxAdapter(
            child:
                SpotlightMyCardsStrip(cards: sections.mine, onOpen: onOpenMine),
          ),
        ),
      ];

  List<Widget> _rowSlivers(String title, List<SpotlightRow> rows) {
    if (rows.isEmpty) return const [];
    return [
      SliverNexaContentWidth(
        sliver: SliverToBoxAdapter(
          child: _SectionTitle(title, top: AppSpacing.sectionGap, bottom: 4),
        ),
      ),
      SliverNexaContentWidth(
        sliver: SliverList.builder(
          itemCount: rows.length,
          itemBuilder: (context, index) {
            final row = rows[index];
            return SpotlightRowTile(
              key: ValueKey('spotlight-row-${row.id}'),
              row: row,
              onTap: () => onOpenRow(row),
            );
          },
        ),
      ),
    ];
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title, {required this.top, required this.bottom});

  final String title;
  final double top;
  final double bottom;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.screenH,
        top,
        AppSpacing.screenH,
        bottom,
      ),
      child: Semantics(
        header: true,
        child: Text(
          title,
          style: AppTypography.soraRegular(
            fontSize: 18,
            letterSpacing: -0.2,
            height: 24 / 18,
            color: context.themeColors.onSurface,
          ),
        ),
      ),
    );
  }
}
