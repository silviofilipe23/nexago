import 'package:flutter/material.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_palette.dart';

/// O "⋯" da peça: o mesmo menu do toque longo, para quem não descobre o gesto
/// e para o leitor de tela. Vai direto num `Stack` que ocupa a peça.
class HubMosaicTileMoreButton extends StatelessWidget {
  const HubMosaicTileMoreButton({
    super.key,
    required this.name,
    required this.onTap,
    this.color,
  });

  final String name;
  final VoidCallback onTap;
  final Color? color;

  /// Peça baixa (Organizadores): o botão fica no meio da altura.
  static const double _shortTileHeight = 72;

  @override
  Widget build(BuildContext context) {
    const size = HubMosaicMetrics.moreButtonSize;
    return LayoutBuilder(
      builder: (context, constraints) => Align(
        alignment: constraints.maxHeight <= _shortTileHeight
            ? Alignment.centerRight
            : Alignment.topRight,
        child: Semantics(
          container: true,
          button: true,
          label: 'Atalhos de $name',
          onTap: onTap,
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: onTap,
            child: SizedBox.square(
              dimension: size,
              child: Icon(
                Icons.more_horiz_rounded,
                size: 20,
                color: color ?? HubMosaicPalette.of(context).inkMuted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
