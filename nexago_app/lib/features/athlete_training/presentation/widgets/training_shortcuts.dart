import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;

import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../professor_links/presentation/widgets/professor_links_ui.dart';
import 'training_hub_panel_widgets.dart';

/// Ação de um bloco da aba Mais, aberta ao segurar.
class TrainingShortcut {
  const TrainingShortcut({
    required this.id,
    required this.label,
    required this.icon,
    required this.onTap,
  });

  /// Vai na `Key` da linha: `training-shortcut-<id>`.
  final String id;
  final String label;
  final IconData icon;
  final VoidCallback onTap;
}

/// Com uma ação só, segurar não oferece nada além do toque: fica sem menu.
bool trainingHasShortcuts(List<TrainingShortcut> shortcuts) =>
    shortcuts.length >= 2;

/// Bloco do painel que abre [shortcuts] ao segurar. O leitor de tela recebe as
/// mesmas ações no próprio bloco.
class TrainingShortcutTile extends StatelessWidget {
  const TrainingShortcutTile({
    super.key,
    required this.title,
    required this.semanticLabel,
    required this.onTap,
    required this.child,
    this.shortcuts = const [],
    this.color,
    this.padding = const EdgeInsets.all(14),
    this.explicitChildren = false,
  });

  final String title;
  final String semanticLabel;
  final VoidCallback onTap;
  final List<TrainingShortcut> shortcuts;
  final Color? color;
  final EdgeInsets padding;
  final bool explicitChildren;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final hasMenu = trainingHasShortcuts(shortcuts);
    return TrainingPanelTile(
      color: color,
      padding: padding,
      semanticLabel: semanticLabel,
      explicitChildren: explicitChildren,
      onTap: onTap,
      // O InkWell já dá o háptico do toque longo.
      onLongPress: hasMenu ? () => _open(context) : null,
      semanticActions: hasMenu
          ? {
              for (final s in shortcuts)
                CustomSemanticsAction(label: s.label): s.onTap,
            }
          : null,
      child: child,
    );
  }

  Future<void> _open(BuildContext context) async {
    final navigator = Navigator.of(context, rootNavigator: true);
    final box = context.findRenderObject()! as RenderBox;
    final origin = box.localToGlobal(
      Offset.zero,
      ancestor: navigator.context.findRenderObject(),
    );
    final themes = InheritedTheme.capture(from: context, to: navigator.context);
    final colors = context.themeColors;
    // O menu fecha antes: a ação navega a partir da aba, não do diálogo.
    final chosen = await showGeneralDialog<TrainingShortcut>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Fechar atalhos',
      barrierColor: colors.canvas.withValues(alpha: 0.62),
      transitionDuration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : AppMotion.base,
      transitionBuilder: (_, _, _, page) => page,
      pageBuilder: (_, animation, _) => themes.wrap(
        _ShortcutsOverlay(
          title: title,
          shortcuts: shortcuts,
          origin: origin & box.size,
          animation: animation,
          preview: TrainingPanelTile(
            color: color,
            padding: padding,
            child: child,
          ),
        ),
      ),
    );
    chosen?.onTap();
  }
}

/// O bloco em destaque sobre o fundo desfocado, com a lista de ações.
class _ShortcutsOverlay extends StatelessWidget {
  const _ShortcutsOverlay({
    required this.title,
    required this.shortcuts,
    required this.origin,
    required this.animation,
    required this.preview,
  });

  final String title;
  final List<TrainingShortcut> shortcuts;
  final Rect origin;
  final Animation<double> animation;
  final Widget preview;

  static const double _margin = 16;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final size = MediaQuery.sizeOf(context);
    final safe = MediaQuery.paddingOf(context);
    final area = Rect.fromLTRB(
      safe.left + _margin,
      safe.top + _margin,
      size.width - safe.right - _margin,
      size.height - safe.bottom - _margin,
    );
    // Bloco cortado pela rolagem entra inteiro na tela, quando cabe.
    final top = math.max(
      area.top,
      math.min(origin.top, area.bottom - origin.height),
    );
    final tile = Rect.fromLTWH(origin.left, top, origin.width, origin.height);
    final alignRight = origin.center.dx > size.width / 2 + 1;
    final curve = CurvedAnimation(parent: animation, curve: AppMotion.curve);
    return Stack(
      children: [
        // Só visual: o toque passa e cai na barreira, que fecha.
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: curve,
              builder: (_, _) => BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: 14 * curve.value,
                  sigmaY: 14 * curve.value,
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
        Positioned.fromRect(
          rect: tile,
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: ScaleTransition(
                scale: Tween<double>(begin: 1, end: 1.03).animate(curve),
                child: preview,
              ),
            ),
          ),
        ),
        CustomSingleChildLayout(
          delegate: _MenuLayout(
            tile: tile,
            area: area,
            alignRight: alignRight,
            width: 262 * trainingPanelTextScale(context).clamp(1.0, 1.4),
          ),
          child: FadeTransition(
            opacity: curve,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.85, end: 1).animate(curve),
              alignment: alignRight ? Alignment.topRight : Alignment.topLeft,
              child: Semantics(
                container: true,
                scopesRoute: true,
                namesRoute: true,
                explicitChildNodes: true,
                label: 'Atalhos de $title',
                child: _menu(context, colors),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _menu(BuildContext context, AppThemeColors colors) {
    return Material(
      key: const Key('training-shortcuts-menu'),
      color: colors.surfaceSheet,
      elevation: 12,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadii.lgAll,
        side: BorderSide(color: ProfessorLinksStyle.line2(colors)),
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (i, s) in shortcuts.indexed) ...[
              if (i > 0)
                Divider(
                  height: 1,
                  thickness: 1,
                  color: ProfessorLinksStyle.line(colors),
                ),
              Semantics(
                button: true,
                child: InkWell(
                  key: Key('training-shortcut-${s.id}'),
                  onTap: () => Navigator.of(context).pop(s),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            s.label,
                            style: AppTypography.soraRegular(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              height: 1.3,
                              color: colors.onSurface,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Icon(s.icon, size: 20, color: colors.onSurface),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Embaixo do bloco; sem espaço, em cima; sem espaço nos dois, cobre o fim.
class _MenuLayout extends SingleChildLayoutDelegate {
  const _MenuLayout({
    required this.tile,
    required this.area,
    required this.alignRight,
    required this.width,
  });

  final Rect tile;
  final Rect area;
  final bool alignRight;
  final double width;

  static const double _gap = 14;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints.tightFor(
        width: math.min(width, area.width),
      ).copyWith(maxHeight: area.height);

  @override
  Offset getPositionForChild(Size size, Size child) {
    final left = alignRight ? tile.right - child.width : tile.left;
    final x = left.clamp(area.left, area.right - child.width).toDouble();
    final below = tile.bottom + _gap;
    if (below + child.height <= area.bottom) return Offset(x, below);
    final above = tile.top - _gap - child.height;
    if (above >= area.top) return Offset(x, above);
    return Offset(x, area.bottom - child.height);
  }

  @override
  bool shouldRelayout(_MenuLayout old) =>
      old.tile != tile ||
      old.area != area ||
      old.alignRight != alignRight ||
      old.width != width;
}
