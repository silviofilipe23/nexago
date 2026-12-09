import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';

import '../../../../../core/theme/app_colors.dart';

/// Abas do perfil da arena (modelo A do canvas "Detalhes da arena").
enum ArenaDetailTab {
  book('Reservar'),
  play('Jogar'),
  about('Sobre'),
  reviews('Avaliações');

  const ArenaDetailTab(this.label);

  final String label;
}

/// Medidas comuns às abas.
abstract final class ArenaDetailTabLayout {
  /// Margem lateral do conteúdo.
  static const double side = 20;

  /// Vão entre seções e acima da primeira (Sobre, Jogar, Avaliações).
  static const double sectionGap = 14;

  /// Folga abaixo do fim do conteúdo, antes da barra de reserva.
  static const double bottomGap = 32;

  /// Teto da escala de fonte nas barras de altura fixa (compacta e abas).
  static const double maxBarTextScale = 1.3;
}

/// Título de seção + conteúdo, no vão das abas.
class ArenaDetailTabSection extends StatelessWidget {
  const ArenaDetailTabSection({
    super.key,
    required this.title,
    required this.child,
  });

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: context.themeColors.onSurface,
                  letterSpacing: -0.3,
                ),
          ),
        ),
        const SizedBox(height: 12),
        child,
      ],
    );
  }
}

/// Barra das abas, grudada embaixo do cabeçalho compacto.
class ArenaDetailTabBarDelegate extends SliverPersistentHeaderDelegate {
  ArenaDetailTabBarDelegate({required this.controller, required this.onTap});

  static const double height = 49;

  final TabController controller;
  final ValueChanged<int> onTap;

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final colors = context.themeColors;
    // Estilo a partir do tema: um TextStyle solto perde a Sora na aba.
    final base = Theme.of(context).textTheme.titleSmall ?? const TextStyle();
    return Material(
      color: colors.canvas,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: colors.outline.withValues(alpha: 0.35)),
          ),
        ),
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: ArenaDetailTabLayout.maxBarTextScale,
          child: TabBar(
            controller: controller,
            onTap: onTap,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            labelPadding: EdgeInsets.zero,
            dividerColor: Colors.transparent,
            indicatorSize: TabBarIndicatorSize.tab,
            indicator: const UnderlineTabIndicator(
              borderSide: BorderSide(color: AppColors.brand, width: 2),
            ),
            labelColor: colors.onSurface,
            unselectedLabelColor: colors.onSurfaceMuted,
            labelStyle:
                base.copyWith(fontSize: 14, fontWeight: FontWeight.w800),
            unselectedLabelStyle:
                base.copyWith(fontSize: 14, fontWeight: FontWeight.w600),
            tabs: [
              for (final tab in ArenaDetailTab.values)
                Tab(
                  height: height - 1,
                  // Quatro abas de largura igual: "Avaliações" encolhe em vez
                  // de quebrar em duas linhas em tela estreita.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(tab.label, maxLines: 1),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(ArenaDetailTabBarDelegate oldDelegate) =>
      oldDelegate.controller != controller || oldDelegate.onTap != onTap;
}
