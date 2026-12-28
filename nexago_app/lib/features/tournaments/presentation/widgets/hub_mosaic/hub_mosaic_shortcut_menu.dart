import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_shortcut.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_shortcut_menu_layout.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_tile_edge.dart';

/// O cartão com as linhas de atalho. Quem posiciona e anima é a rota
/// (`HubMosaicShortcutMenuRoute`).
class HubMosaicShortcutMenu extends StatelessWidget {
  const HubMosaicShortcutMenu({
    super.key,
    required this.name,
    required this.shortcuts,
    required this.onSelected,
    this.accent,
  });

  /// Nome do destino ("Ranking"): o menu se anuncia "Atalhos de Ranking".
  final String name;
  final List<HubMosaicShortcut> shortcuts;
  final ValueChanged<HubMosaicShortcut> onSelected;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final palette = HubMosaicPalette.of(context);
    const radius = HubMosaicMetrics.shortcutMenuRadius;
    return Semantics(
      container: true,
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: 'Atalhos de $name',
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: palette.isDark ? 0.45 : 0.18,
              ),
              blurRadius: 28,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: HubMosaicTileEdge(
          radius: radius,
          child: Material(
            color: palette.menu,
            clipBehavior: Clip.antiAlias,
            borderRadius: BorderRadius.circular(radius),
            // Só rola quando não cabe (celular deitado com fonte ampliada).
            child: SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final (index, shortcut) in shortcuts.indexed)
                    _ShortcutRow(
                      shortcut: shortcut,
                      accent: accent ?? palette.orange,
                      divided: index > 0,
                      onTap: () => onSelected(shortcut),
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

class _ShortcutRow extends StatelessWidget {
  const _ShortcutRow({
    required this.shortcut,
    required this.accent,
    required this.divided,
    required this.onTap,
  });

  final HubMosaicShortcut shortcut;
  final Color accent;
  final bool divided;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = HubMosaicPalette.of(context);
    final value = shortcut.value;
    final valueColor = shortcut.valueColor;
    return Semantics(
      container: true,
      button: true,
      label: shortcut.semanticsLabel,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        splashFactory: NoSplash.splashFactory,
        highlightColor: palette.ink.withValues(alpha: 0.08),
        child: Container(
          height: HubMosaicShortcutMenuLayout.rowHeight(
            MediaQuery.textScalerOf(context),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          foregroundDecoration: divided
              ? BoxDecoration(
                  border: Border(top: BorderSide(color: palette.hairline)),
                )
              : null,
          child: Row(
            children: [
              // O dado com cor própria ("2 jogos" ao vivo) puxa o ícone junto.
              Icon(shortcut.icon, size: 20, color: valueColor ?? accent),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  shortcut.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.soraRegular(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.3,
                    color: palette.ink,
                  ),
                ),
              ),
              if (value != null) ...[
                const SizedBox(width: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 96),
                  child: Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.mono(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                      color: valueColor ?? palette.ink.withValues(alpha: 0.85),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
