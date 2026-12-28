import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/features/class_directory/application/class_directory_providers.dart';
import 'package:nexago_app/features/class_directory/domain/class_directory.dart';
import 'package:nexago_app/features/class_directory/domain/class_directory_logic.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/compete_hub/compete_hub_menu_card.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_badge.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_extra_layout.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_extra_prepared_route.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_shortcut.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_tile.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_tile_title.dart';

/// Peça "Aulas e treinos" do mosaico do Hub: a foto do destino com o nome por
/// cima e o selo NOVO.
class HubMosaicClassesTile extends ConsumerWidget {
  const HubMosaicClassesTile(
      {super.key, this.density = HubMosaicDensity.regular});

  static const Key tileKey = Key('compete-hub-classes');

  final HubMosaicDensity density;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = HubMosaicPalette.of(context);
    return HubMosaicTile(
      key: tileKey,
      name: 'Aulas e treinos',
      semanticsLabel: 'Aulas e treinos, novo. Arenas, CTs e professores',
      height: HubMosaicMetrics.mediaHeight(density),
      accent: palette.lilac,
      moreColor: palette.onPhoto,
      backdrop: const _ClassesPhoto(),
      onTap: () => context.pushNamed(AppRouteNames.classDirectory),
      shortcuts: [
        HubMosaicShortcut(
          label: 'Professores',
          icon: Icons.person_outline_rounded,
          onTap: () => _openKind(context, ClassProviderKind.professor),
        ),
        HubMosaicShortcut(
          label: 'Arenas',
          icon: Icons.place_outlined,
          onTap: () => _openKind(context, ClassProviderKind.arena),
        ),
        HubMosaicShortcut(
          label: 'CTs',
          icon: Icons.school_outlined,
          onTap: () => _openKind(context, ClassProviderKind.center),
        ),
      ],
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          HubMosaicMetrics.tilePadH,
          HubMosaicMetrics.tilePadTop,
          HubMosaicMetrics.tilePadH,
          12,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Padding(
              padding: const EdgeInsets.only(right: hubMosaicTitleMoreInset),
              child: HubMosaicTileTitle(
                icon: Icons.school_outlined,
                label: 'Aulas e treinos',
                // Sobre a foto, o lilás claro vale nos dois temas.
                iconColor: AppColors.squad,
                textColor: palette.onPhoto,
              ),
            ),
            const HubMosaicBadge(),
          ],
        ),
      ),
    );
  }

  /// O segmento Arenas/CTs/Professores da tela, já escolhido.
  static void _openKind(BuildContext context, ClassProviderKind kind) =>
      openHubMosaicPreparedRoute<DirectoryFilters>(
        context,
        routeName: AppRouteNames.classDirectory,
        provider: classDirectoryFiltersProvider,
        prepare: (container) => container
            .read(classDirectoryFiltersProvider.notifier)
            .state = DirectoryFilters(kind: kind),
      );
}

class _ClassesPhoto extends StatelessWidget {
  const _ClassesPhoto();

  /// Cor de baixo da arte: aparece até ela decodificar.
  static const Color _base = Color(0xFF1A0F08);

  /// Escuro no topo (nome) e de leve no pé; a cena fica limpa no meio.
  static const LinearGradient _veil = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color(0xD60A0604),
      Color(0x990A0604),
      Color(0x000A0604),
      Color(0x590A0604),
    ],
    stops: [0, 0.32, 0.62, 1],
  );

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: const BoxDecoration(gradient: _veil),
        child: ColoredBox(
          color: _base,
          child: Image(
            image: _provider(context, constraints.maxWidth),
            fit: BoxFit.cover,
            // Arte em retrato numa peça baixa: enquadra os jogadores.
            alignment: const Alignment(0, -0.1),
            excludeFromSemantics: true,
          ),
        ),
      ),
    );
  }

  /// Decodifica na largura exibida, não nos 1024 px do arquivo.
  static ImageProvider _provider(BuildContext context, double width) {
    const base = AssetImage(CompeteHubArt.classes);
    if (!width.isFinite || width <= 0) return base;
    return ResizeImage(
      base,
      width: (width * MediaQuery.devicePixelRatioOf(context)).round(),
      allowUpscaling: false,
    );
  }
}
