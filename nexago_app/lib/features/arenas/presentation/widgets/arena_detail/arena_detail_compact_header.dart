import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';

import 'arena_detail_tabs.dart';
import '../../../domain/arena_detail_hours_logic.dart';

/// Cor do coração cheio, a mesma da galeria do topo.
const Color _favoriteRed = Color(0xFFE53935);

/// Barra compacta do perfil da arena: voltar, nome + "Aberta agora" e
/// favoritar. Aparece quando a foto do topo sai da tela.
class ArenaDetailCompactBar extends StatelessWidget {
  const ArenaDetailCompactBar({
    super.key,
    required this.name,
    required this.onBack,
    required this.isFavorite,
    required this.isFavoritePending,
    required this.onToggleFavorite,
    this.openStatus,
    this.showTitle = true,
  });

  static const double height = 60;

  final String name;
  final ArenaOpenStatus? openStatus;
  final VoidCallback onBack;
  final bool isFavorite;
  final bool isFavoritePending;
  final VoidCallback onToggleFavorite;

  /// Nome e status só depois que o nome do topo sumiu (sem repetir na tela).
  final bool showTitle;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final theme = Theme.of(context);
    final status = openStatus;
    // Altura fixa: com fonte de acessibilidade muito grande, nome e status
    // estourariam os 60 px. Limita a escala só aqui.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: ArenaDetailTabLayout.maxBarTextScale,
      child: ColoredBox(
        color: colors.canvas,
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: height,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  _BarButton(
                    tooltip: 'Voltar',
                    onTap: onBack,
                    child:
                        Icon(Icons.arrow_back_rounded, color: colors.onSurface),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AnimatedOpacity(
                      opacity: showTitle ? 1 : 0,
                      duration: const Duration(milliseconds: 160),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: colors.onSurface,
                              letterSpacing: -0.3,
                            ),
                          ),
                          if (status != null)
                            Text(
                              status.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: status.isOpen
                                    ? colors.win
                                    : colors.onSurfaceMuted,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  _BarButton(
                    tooltip: isFavorite
                        ? 'Remover dos favoritos'
                        : 'Favoritar arena',
                    onTap: isFavoritePending ? null : onToggleFavorite,
                    child: isFavoritePending
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: colors.onSurface,
                            ),
                          )
                        : Icon(
                            isFavorite ? Icons.favorite : Icons.favorite_border,
                            color: isFavorite ? _favoriteRed : colors.onSurface,
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BarButton extends StatelessWidget {
  const _BarButton({
    required this.tooltip,
    required this.onTap,
    required this.child,
  });

  final String tooltip;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: context.themeColors.surfaceRaised,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(width: 44, height: 44, child: Center(child: child)),
        ),
      ),
    );
  }
}

/// Topo que encolhe: a galeria rola para cima e a [compactBar] surge por
/// cima dela no fim do caminho, ficando grudada no alto.
class ArenaDetailCollapsingHeaderDelegate
    extends SliverPersistentHeaderDelegate {
  ArenaDetailCollapsingHeaderDelegate({
    required this.hero,
    required this.heroHeight,
    required this.compactBar,
    required this.topInset,
  });

  /// Fração do encolhimento a partir da qual a barra compacta começa a surgir.
  static const double _fadeStart = 0.6;

  final Widget hero;
  final double heroHeight;
  final Widget compactBar;
  final double topInset;

  @override
  double get maxExtent => heroHeight;

  @override
  double get minExtent => topInset + ArenaDetailCompactBar.height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final range = maxExtent - minExtent;
    final progress = range <= 0 ? 1.0 : (shrinkOffset / range).clamp(0.0, 1.0);
    final barOpacity =
        ((progress - _fadeStart) / (1 - _fadeStart)).clamp(0.0, 1.0);
    final barActive = barOpacity > 0.5;
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            top: -shrinkOffset,
            left: 0,
            right: 0,
            height: heroHeight,
            child: IgnorePointer(
              ignoring: barActive,
              child: ExcludeSemantics(excluding: barActive, child: hero),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(
              ignoring: !barActive,
              child: ExcludeSemantics(
                excluding: !barActive,
                child: Opacity(opacity: barOpacity, child: compactBar),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(ArenaDetailCollapsingHeaderDelegate oldDelegate) =>
      oldDelegate.hero != hero ||
      oldDelegate.heroHeight != heroHeight ||
      oldDelegate.compactBar != compactBar ||
      oldDelegate.topInset != topInset;
}
