import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme_colors.dart';
import 'nexa_bottom_nav_models.dart';

/// Barra lateral NexaGO: as mesmas abas da [NexaBottomNavBar], empilhadas à
/// esquerda quando a janela é larga (tablet). Quem decide é o
/// `NexaShellScaffold`; as telas não montam esta barra direto.
class NexaNavigationRail extends StatelessWidget {
  const NexaNavigationRail({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
    this.centerAction,
    this.selectedColor = AppColors.brand,
    this.unselectedColor,
    this.uppercaseLabels = false,
    this.destinationsBuilder,
  });

  final List<NexaBottomNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;

  /// Ação de destaque (ex.: Criar do organizador): fica no topo, acima das
  /// abas, como o botão de criar das barras laterais do Material.
  final NexaBottomNavAction? centerAction;
  final Color selectedColor;
  final Color? unselectedColor;
  final bool uppercaseLabels;

  /// Embrulha só a coluna das abas (sem a ação), que tem altura igual por
  /// aba — o tour da Início recorta a fatia de cada uma a partir dela.
  final Widget Function(Widget destinations)? destinationsBuilder;

  static const double width = 88;

  /// Folga no topo, além da área segura: no iPadOS 26 os botões da janela
  /// (fechar/minimizar/ampliar) ficam no canto de cima à esquerda, em cima
  /// da primeira aba, e o Flutter não recebe essa região como área segura.
  static const double topGap = 44;
  static const double destinationHeight = 68;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final muted = unselectedColor ?? colors.onSurfaceMuted;
    final action = centerAction;

    Widget destinations = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < items.length; i++)
          _RailDestination(
            item: items[i],
            selected: i == currentIndex,
            selectedColor: selectedColor,
            unselectedColor: muted,
            uppercase: uppercaseLabels,
            onTap: () => onTap(i),
          ),
      ],
    );
    final builder = destinationsBuilder;
    if (builder != null) destinations = builder(destinations);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.canvas,
        border: Border(
          right: BorderSide(color: colors.outline.withValues(alpha: 0.18)),
        ),
      ),
      child: SafeArea(
        right: false,
        child: SizedBox(
          width: width,
          // Janela baixa (iPad deitado com teclado, Split View): as abas
          // rolam em vez de estourar.
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(top: topGap, bottom: 16),
            child: Column(
              children: [
                if (action != null) ...[
                  _RailAction(action: action, uppercase: uppercaseLabels),
                  const SizedBox(height: 16),
                ],
                destinations,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RailDestination extends StatelessWidget {
  const _RailDestination({
    required this.item,
    required this.selected,
    required this.selectedColor,
    required this.unselectedColor,
    required this.uppercase,
    required this.onTap,
  });

  final NexaBottomNavItem item;
  final bool selected;
  final Color selectedColor;
  final Color unselectedColor;
  final bool uppercase;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? selectedColor : unselectedColor;
    final badge = item.badge;
    final icon = Icon(
      selected ? item.selectedIcon ?? item.icon : item.icon,
      color: color,
      size: 24,
    );

    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: item.label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          width: NexaNavigationRail.width,
          height: NexaNavigationRail.destinationHeight,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 56,
                height: 32,
                decoration: BoxDecoration(
                  color: selected
                      ? selectedColor.withValues(alpha: 0.16)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                alignment: Alignment.center,
                child: badge == null
                    ? icon
                    : Badge(label: Text(badge), child: icon),
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                // O rótulo já está no `Semantics` da aba (sem caixa alta).
                child: ExcludeSemantics(
                  child: Text(
                    uppercase ? item.label.toUpperCase() : item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: color,
                      fontSize: 11,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      letterSpacing: uppercase ? 0.3 : 0,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RailAction extends StatelessWidget {
  const _RailAction({required this.action, required this.uppercase});

  final NexaBottomNavAction action;
  final bool uppercase;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: action.label,
      child: InkWell(
        onTap: action.onPressed,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.brand,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(action.icon, color: AppColors.white),
              ),
              const SizedBox(height: 4),
              ExcludeSemantics(
                child: Text(
                  uppercase ? action.label.toUpperCase() : action.label,
                  style: TextStyle(
                    color: context.themeColors.brandText,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
