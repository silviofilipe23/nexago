import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/groups_deck/groups_deck_atoms.dart'
    show GroupsDeckTextScale;
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_shortcut.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_shortcut_menu.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_shortcut_menu_layout.dart';

/// A cena do toque longo: o fundo escurece e desfoca, a peça se levanta e o
/// menu brota colado nela.
///
/// É uma rota (e não um `OverlayEntry`) para o voltar do Android fechar e
/// para a barra de abas nativa do iOS sair da frente, como em toda folha do
/// app (ver `nexaPopupRouteDepth`). Devolve o que a pessoa escolheu, para
/// quem abriu navegar depois que o menu saiu.
///
/// A peça levantada é uma foto dela ([picture]): a peça de verdade tem estado
/// (a faixa de torneios na página 3) que uma segunda cópia perderia.
class HubMosaicShortcutMenuRoute extends PopupRoute<VoidCallback> {
  HubMosaicShortcutMenuRoute({
    required this.name,
    required this.shortcuts,
    required this.onOpenTile,
    required this.tileRect,
    required this.screen,
    required this.picture,
    required this.fromScale,
    required this.accent,
    required this.themes,
    required this.reduceMotion,
  });

  final String name;
  final List<HubMosaicShortcut> shortcuts;

  /// Tocar na peça levantada abre o destino dela, como no iPhone.
  final VoidCallback onOpenTile;

  /// Onde a peça está, em coordenadas do navegador, sem a escala do toque.
  final Rect tileRect;
  final Size screen;

  /// Foto da peça. A rota passa a ser dona dela e a descarta no fim.
  final ui.Image picture;
  final double fromScale;
  final Color? accent;
  final CapturedThemes themes;
  final bool reduceMotion;

  static const Duration _lift = Duration(milliseconds: 340);
  static const Duration _drop = Duration(milliseconds: 220);

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => true;

  @override
  String get barrierLabel => 'Fechar atalhos';

  @override
  Duration get transitionDuration => reduceMotion ? Duration.zero : _lift;

  @override
  Duration get reverseTransitionDuration =>
      reduceMotion ? Duration.zero : _drop;

  @override
  void dispose() {
    picture.dispose();
    super.dispose();
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return themes.wrap(
      GroupsDeckTextScale(
        child: _LiftedScene(route: this, animation: animation),
      ),
    );
  }
}

class _LiftedScene extends StatelessWidget {
  const _LiftedScene({required this.route, required this.animation});

  final HubMosaicShortcutMenuRoute route;
  final Animation<double> animation;

  /// Passa do ponto e assenta, como mola.
  static const Curve _spring = Cubic(0.3, 1.7, 0.5, 1);
  static const Curve _sprout = Cubic(0.3, 1.4, 0.5, 1);

  void _close(BuildContext context, [VoidCallback? action]) {
    // Só a rota do topo se fecha: um segundo toque durante a saída não pode
    // desempilhar a tela de baixo.
    if (route.isCurrent) Navigator.of(context).pop(action);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screen = constraints.biggest;
        // Girou ou redimensionou a janela: a foto não corresponde mais.
        if (screen != route.screen) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) _close(context);
          });
        }
        final layout = HubMosaicShortcutMenuLayout.resolve(
          screen: screen,
          safeArea: MediaQuery.viewPaddingOf(context),
          tile: route.tileRect,
          menuHeight: route.shortcuts.length *
              HubMosaicShortcutMenuLayout.rowHeight(
                MediaQuery.textScalerOf(context),
              ),
        );
        final picture = GestureDetector(
          key: const Key('hub-mosaic-lifted-tile'),
          onTap: () => _close(context, route.onOpenTile),
          excludeFromSemantics: true,
          child: ExcludeSemantics(
            child: RawImage(image: route.picture, fit: BoxFit.fill),
          ),
        );
        final menu = HubMosaicShortcutMenu(
          name: route.name,
          shortcuts: route.shortcuts,
          accent: route.accent,
          onSelected: (shortcut) => _close(context, shortcut.onTap),
        );
        return AnimatedBuilder(
          animation: animation,
          builder: (context, _) => _frame(context, layout, picture, menu),
        );
      },
    );
  }

  Widget _frame(
    BuildContext context,
    HubMosaicShortcutMenuLayout layout,
    Widget picture,
    Widget menu,
  ) {
    final t = animation.value;
    final leaving = animation.status == AnimationStatus.reverse;
    final move = Curves.easeOutCubic.transform(t);
    final scaleFrom = leaving ? 1.0 : route.fromScale;
    final scaleT = leaving ? move : _spring.transform(t);
    final scale =
        scaleFrom + (HubMosaicMetrics.liftedScale - scaleFrom) * scaleT;
    final tile = Rect.lerp(route.tileRect, layout.tile, move) ?? layout.tile;

    return Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(child: _Backdrop(strength: move)),
        Positioned.fromRect(
          rect: tile,
          child: Transform.scale(
            scale: scale,
            child: _LiftShadow(strength: move, child: picture),
          ),
        ),
        Positioned.fromRect(
          rect: layout.menu,
          child: Opacity(
            opacity: move,
            child: Transform.scale(
              scale: leaving ? 1 : 0.82 + 0.18 * _sprout.transform(t),
              alignment: layout.menuOrigin,
              child: menu,
            ),
          ),
        ),
      ],
    );
  }
}

class _Backdrop extends StatelessWidget {
  const _Backdrop({required this.strength});

  final double strength;

  static const double _blur = 16;
  static const Color _darkVeil = Color(0x94020203);
  static const Color _lightVeil = Color(0x5C16161A);

  @override
  Widget build(BuildContext context) {
    final veil = HubMosaicPalette.of(context).isDark ? _darkVeil : _lightVeil;
    return BackdropFilter(
      enabled: strength > 0,
      filter: ui.ImageFilter.blur(
        sigmaX: _blur * strength,
        sigmaY: _blur * strength,
      ),
      child: ColoredBox(color: veil.withValues(alpha: veil.a * strength)),
    );
  }
}

class _LiftShadow extends StatelessWidget {
  const _LiftShadow({required this.strength, required this.child});

  final double strength;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final alpha = HubMosaicPalette.of(context).isDark ? 0.75 : 0.3;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(HubMosaicMetrics.tileRadius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: alpha * strength),
            blurRadius: 60,
            offset: Offset(0, 28 * strength),
          ),
        ],
      ),
      child: child,
    );
  }
}
