import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_palette.dart';

/// Selo NOVO das peças do mosaico: laranja cheio com tinta escura, igual nos
/// dois temas. Não cresce com a letra do sistema: divide a linha com o nome.
class HubMosaicBadge extends StatelessWidget {
  const HubMosaicBadge({super.key, this.label = 'NOVO'});

  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = HubMosaicPalette.of(context);
    return Container(
      height: 18,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: palette.brandFill,
        borderRadius: BorderRadius.circular(6),
      ),
      // `widthFactor`: o selo tem a largura do texto, mesmo com espaço sobrando.
      child: Center(
        widthFactor: 1,
        child: Text(
          label,
          maxLines: 1,
          textScaler: TextScaler.noScaling,
          style: AppTypography.mono(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            color: palette.onBrand,
            letterSpacing: 0.4,
            height: 1,
          ),
        ),
      ),
    );
  }
}
