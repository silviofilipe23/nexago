import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_shortcut.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_shortcut_menu_route.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_tile_edge.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_tile_more_button.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_tile_press.dart';

/// Casca de toda peça do mosaico do Hub: fundo, canto, toque, toque longo
/// com o menu de atalhos e o botão "⋯".
///
/// CONTRATO (construtor congelado; o miolo é da fatia "casca"):
/// - [child] é empilhado ocupando a peça inteira. Ele deixa livre o quadrado
///   de `HubMosaicMetrics.moreButtonSize` no canto superior direito quando
///   há atalhos.
/// - Região tocável dentro de [child] (setas e arrasto da faixa de torneios)
///   ganha do toque da peça.
/// - [name] é o nome do destino ("Ranking"); o menu se anuncia como
///   "Atalhos de Ranking".
/// - [semanticsLabel] é a peça lida como um botão só ("Ranking. Número 12 na
///   temporada, 1.840 pontos").
/// - [backdrop] é pintado sob [child] (foto com véu). Sem ele, usa [gradient]
///   ou [color]; sem nenhum, o degradê padrão da paleta.
/// - Menos de dois [shortcuts]: sem menu, sem "⋯", toque longo não faz nada.
class HubMosaicTile extends StatefulWidget {
  const HubMosaicTile({
    super.key,
    required this.name,
    required this.semanticsLabel,
    required this.onTap,
    required this.child,
    this.height,
    this.color,
    this.gradient,
    this.backdrop,
    this.shortcuts = const <HubMosaicShortcut>[],
    this.accent,
    this.moreColor,
  });

  final String name;
  final String semanticsLabel;
  final VoidCallback onTap;
  final Widget child;

  /// Altura fixa da peça; `null` deixa o pai decidir.
  final double? height;

  final Color? color;
  final Gradient? gradient;
  final Widget? backdrop;

  final List<HubMosaicShortcut> shortcuts;

  /// Cor dos ícones das linhas do menu de atalhos.
  final Color? accent;

  /// Cor do "⋯" (peça laranja e peça dourada usam tinta escura).
  final Color? moreColor;

  bool get hasShortcuts => shortcuts.length >= 2;

  @override
  State<HubMosaicTile> createState() => _HubMosaicTileState();
}

class _HubMosaicTileState extends State<HubMosaicTile>
    with SingleTickerProviderStateMixin {
  final GlobalKey _pictureKey = GlobalKey();
  late final HubMosaicTilePress _press = HubMosaicTilePress(this);

  /// Do instante em que o menu abre até ele sair por inteiro. A peça some da
  /// grade nesse tempo: quem está na tela é a foto dela, levantada.
  bool _opening = false;
  bool _lifted = false;

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _press.reduceMotion = MediaQuery.disableAnimationsOf(context);
  }

  Future<void> _openMenu() async {
    if (_opening || !widget.hasShortcuts) return;
    _opening = true;
    _press.hold();
    unawaited(HapticFeedback.lightImpact());
    // A foto só pode sair de um quadro já pintado.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;

    final navigator = Navigator.of(context, rootNavigator: true);
    final route = _buildRoute(navigator);
    if (route == null) {
      _settle();
      return;
    }
    setState(() => _lifted = true);
    unawaited(route.completed.whenComplete(_settle));
    final action = await navigator.push(route);
    if (mounted) action?.call();
  }

  HubMosaicShortcutMenuRoute? _buildRoute(NavigatorState navigator) {
    final box = context.findRenderObject();
    final stage = navigator.context.findRenderObject();
    if (box is! RenderBox || stage is! RenderBox) return null;
    final picture = _takePicture();
    if (picture == null) return null;
    return HubMosaicShortcutMenuRoute(
      name: widget.name,
      shortcuts: List.unmodifiable(widget.shortcuts),
      onOpenTile: widget.onTap,
      tileRect: box.localToGlobal(Offset.zero, ancestor: stage) & box.size,
      screen: stage.size,
      picture: picture,
      fromScale: _press.scale,
      accent: widget.accent,
      themes: InheritedTheme.capture(from: context, to: navigator.context),
      reduceMotion: MediaQuery.disableAnimationsOf(context),
    );
  }

  ui.Image? _takePicture() {
    final boundary = _pictureKey.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary || !boundary.hasSize) return null;
    return boundary.toImageSync(
      pixelRatio:
          MediaQuery.devicePixelRatioOf(context) * HubMosaicMetrics.liftedScale,
    );
  }

  void _settle() {
    if (!mounted) return;
    _opening = false;
    _press.reset();
    if (_lifted) setState(() => _lifted = false);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _press,
      builder: (context, child) =>
          Transform.scale(scale: _press.scale, child: child),
      child: Opacity(
        opacity: _lifted ? 0 : 1,
        child: RepaintBoundary(
          key: _pictureKey,
          child: SizedBox(
            height: widget.height,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Semantics(
                  container: true,
                  button: true,
                  label: widget.semanticsLabel,
                  onTap: widget.onTap,
                  excludeSemantics: true,
                  child: RawGestureDetector(
                    behavior: HitTestBehavior.opaque,
                    excludeFromSemantics: true,
                    gestures: _gestures,
                    child: _surface(context),
                  ),
                ),
                if (widget.hasShortcuts)
                  HubMosaicTileMoreButton(
                    name: widget.name,
                    color: widget.moreColor,
                    onTap: _openMenu,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _surface(BuildContext context) {
    final color = widget.color;
    final backdrop = widget.backdrop;
    const radius = HubMosaicMetrics.tileRadius;
    return HubMosaicTileEdge(
      radius: radius,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            gradient: color == null
                ? (widget.gradient ?? HubMosaicPalette.of(context).tileGradient)
                : null,
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [if (backdrop != null) backdrop, widget.child],
          ),
        ),
      ),
    );
  }

  /// Toque e toque longo disputam a arena com a rolagem da lista: se o dedo
  /// arrasta, a lista ganha e os dois desistem. Região tocável dentro do
  /// `child` entra na arena antes e ganha do toque da peça.
  Map<Type, GestureRecognizerFactory> get _gestures => {
        TapGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
          TapGestureRecognizer.new,
          (tap) => tap
            ..onTapDown = ((_) => _press.down())
            ..onTapUp = ((_) => _press.up())
            ..onTapCancel = _press.up
            ..onTap = widget.onTap,
        ),
        if (widget.hasShortcuts)
          LongPressGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
            () => LongPressGestureRecognizer(
                duration: HubMosaicMetrics.longPress),
            (press) => press.onLongPress = _openMenu,
          ),
      };
}
