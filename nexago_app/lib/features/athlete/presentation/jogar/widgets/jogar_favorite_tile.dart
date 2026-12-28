import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../arenas/domain/arena_list_item.dart';
import '../../../domain/sport_art_catalog.dart';
import 'jogar_look.dart';
import 'jogar_pressable.dart';

const double _minHeight = 88;
const double _wideMinHeight = 112;

/// Uma arena favorita: a capa dela com o nome embaixo. Sem capa, a arte do
/// primeiro esporte da arena. Sempre escuro, como toda foto do hub.
class JogarFavoriteTile extends StatelessWidget {
  const JogarFavoriteTile({
    super.key,
    required this.arena,
    required this.fallbackArt,
    required this.onTap,
    this.wide = false,
  });

  final ArenaListItem arena;
  final String fallbackArt;
  final VoidCallback onTap;

  /// Tablet: ladrilho mais largo, então mais alto e com a arte menos próxima.
  final bool wide;

  @override
  Widget build(BuildContext context) => JogarPressable(
        semanticLabel: arena.name,
        onTap: onTap,
        radius: JogarLook.tileRadius,
        edge: JogarEdgeLight(
          radius: BorderRadius.circular(JogarLook.tileRadius),
          top: AppColors.white.withValues(alpha: 0.13),
          bottom: AppColors.white.withValues(alpha: 0.05),
        ),
        background: _Photo(
          url: arena.coverUrl?.trim() ?? '',
          art: _artOf(arena) ?? fallbackArt,
          wide: wide,
        ),
        child: Container(
          constraints: BoxConstraints(
            minHeight: wide ? _wideMinHeight : _minHeight,
          ),
          alignment: Alignment.bottomLeft,
          padding: const EdgeInsets.fromLTRB(14, 11, 10, 11),
          child: Text(
            arena.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.titleS.copyWith(
              letterSpacing: -0.1,
              height: 1.28,
              color: JogarLook.onPhoto,
            ),
          ),
        ),
      );

  static String? _artOf(ArenaListItem arena) {
    for (final sport in arena.courtTypes) {
      final art = SportArtCatalog.assetFor(sport);
      if (art != null) return art;
    }
    return null;
  }
}

class _Photo extends StatelessWidget {
  const _Photo({required this.url, required this.art, required this.wide});

  final String url;
  final String art;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final fallback = _SportArt(asset: art, zoom: wide ? 1.15 : 1.6);
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: JogarLook.ground),
        if (url.isEmpty)
          fallback
        else
          CachedNetworkImage(
            imageUrl: url,
            fit: BoxFit.cover,
            placeholder: (_, _) => fallback,
            errorWidget: (_, _, _) => fallback,
          ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [
                JogarLook.ground.withValues(alpha: 0.92),
                JogarLook.ground.withValues(alpha: 0.72),
                JogarLook.ground.withValues(alpha: 0),
              ],
              stops: const [0, 0.34, 0.82],
            ),
          ),
        ),
      ],
    );
  }
}

/// A arte do esporte aproximada do atleta, que fica à direita dela.
class _SportArt extends StatelessWidget {
  const _SportArt({required this.asset, required this.zoom});

  final String asset;
  final double zoom;

  static const Alignment _focus = Alignment(1, -0.2);
  static const int _pixels = 900;

  /// Clareia a arte em 1,35×: no tamanho do ladrilho a silhueta sumiria.
  static const Color _lift = Color(0xFF424242);

  @override
  Widget build(BuildContext context) => ClipRect(
        child: Transform.scale(
          scale: zoom,
          alignment: _focus,
          child: Image.asset(
            asset,
            fit: BoxFit.cover,
            alignment: _focus,
            cacheWidth: _pixels,
            color: _lift,
            colorBlendMode: BlendMode.colorDodge,
            excludeFromSemantics: true,
          ),
        ),
      );
}
