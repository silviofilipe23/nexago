import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_tile.dart';

const String _description = 'Siga e saiba quando abrem inscrições';

/// Peça "Organizadores": larga e baixa. Sem menu: a tela só tem a lista com a
/// busca no topo, e os dois atalhos do desenho levariam ao mesmo lugar.
class HubMosaicExtraOrganizers extends StatelessWidget {
  const HubMosaicExtraOrganizers({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = HubMosaicPalette.of(context);
    return HubMosaicTile(
      name: 'Organizadores',
      semanticsLabel: 'Organizadores. $_description',
      height: HubMosaicMetrics.organizersTileHeight,
      accent: palette.blue,
      onTap: () => context.pushNamed(AppRouteNames.organizersDirectory),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            Icon(Icons.storefront_outlined, size: 22, color: palette.blue),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Organizadores',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.soraRegular(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: palette.ink,
                      letterSpacing: -0.3,
                      height: 18 / 14,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    _description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.soraRegular(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: palette.inkMuted,
                      letterSpacing: -0.2,
                      height: 16 / 12,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: palette.inkFaint,
            ),
          ],
        ),
      ),
    );
  }
}
