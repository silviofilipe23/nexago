import 'package:flutter/material.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_tile_edge.dart';

/// Pílula de vidro da doca: encolhe de leve sob o dedo, como as peças.
class HubMosaicDockButton extends StatefulWidget {
  const HubMosaicDockButton({
    super.key,
    required this.semanticsLabel,
    required this.onTap,
    required this.padding,
    required this.child,
  });

  final String semanticsLabel;
  final VoidCallback onTap;
  final EdgeInsets padding;
  final Widget child;

  @override
  State<HubMosaicDockButton> createState() => _HubMosaicDockButtonState();
}

class _HubMosaicDockButtonState extends State<HubMosaicDockButton> {
  bool _pressed = false;

  void _setPressed(bool value) => setState(() => _pressed = value);

  @override
  Widget build(BuildContext context) {
    final palette = HubMosaicPalette.of(context);
    const radius = HubMosaicMetrics.dockHeight / 2;
    return Semantics(
      container: true,
      button: true,
      label: widget.semanticsLabel,
      onTap: widget.onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTapDown: (_) => _setPressed(true),
        onTapUp: (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _pressed ? 0.95 : 1,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: palette.glass,
              borderRadius: BorderRadius.circular(radius),
            ),
            child: HubMosaicTileEdge(
              radius: radius,
              child: Padding(padding: widget.padding, child: widget.child),
            ),
          ),
        ),
      ),
    );
  }
}
