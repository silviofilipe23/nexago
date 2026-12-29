import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../tournament_cover_image.dart';

/// De onde sai a luz do lugar vazio: a capa do torneio ou, sem ela, a arte do
/// esporte.
@immutable
class SpotCover {
  const SpotCover({required this.url, required this.sport});

  final String? url;
  final String sport;

  bool get hasPhoto => (url?.trim() ?? '').isNotEmpty;
}

/// Um recorte bem de perto da capa, tingido de laranja: é luz, não foto.
///
/// Sem rede ou sem arte sobra o degradê, da mesma cor.
class SpotLight extends StatelessWidget {
  const SpotLight({super.key, required this.cover, required this.size});

  final SpotCover cover;
  final double size;

  static const Color _tint = Color(0xFFFF9340);

  /// O quanto se aproxima, e para onde se olha, em cada fonte.
  static const double _photoZoom = 3.7;
  static const Alignment _photoFocus = Alignment(0.59, -0.49);
  static const double _artZoom = 4.67;
  static const Alignment _artFocus = Alignment(0.74, 0.43);

  /// Decodifica uma vez só para todos os lugares da tela.
  static const int cacheWidth = 900;

  @override
  Widget build(BuildContext context) {
    final side = size * (cover.hasPhoto ? _photoZoom : _artZoom);
    return ClipOval(
      child: SizedBox.square(
        dimension: size,
        child: ColorFiltered(
          colorFilter: const ColorFilter.mode(_tint, BlendMode.modulate),
          child: OverflowBox(
            minWidth: side,
            maxWidth: side,
            minHeight: side,
            maxHeight: side,
            alignment: cover.hasPhoto ? _photoFocus : _artFocus,
            child: TournamentCoverImage(
              coverUrl: cover.url,
              sport: cover.sport,
              artAlignment: Alignment.centerRight,
              memCacheWidth: cacheWidth,
              placeholder: (_) => const _Glow(),
            ),
          ),
        ),
      ),
    );
  }
}

/// Claro de propósito: a cor vem do tingimento por cima.
class _Glow extends StatelessWidget {
  const _Glow();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        // Só o miolo aparece: o recorte olha a arte bem de perto.
        stops: [0.52, 0.78],
        colors: [Color(0xFFFFE0B8), Color(0xFF8A3A1C)],
      ),
    ),
  );
}

/// A capa pequena do cabeçalho.
class SpotCoverThumb extends StatelessWidget {
  const SpotCoverThumb({super.key, required this.cover});

  final SpotCover cover;

  static const double _size = 44;
  static const double _radius = 12;
  static const int cacheWidth = 160;

  @override
  Widget build(BuildContext context) => Container(
    width: _size,
    height: _size,
    foregroundDecoration: BoxDecoration(
      borderRadius: BorderRadius.circular(_radius),
      border: Border.all(color: const Color(0x29FFFFFF)),
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(_radius),
      child: TournamentCoverImage(
        coverUrl: cover.url,
        sport: cover.sport,
        memCacheWidth: cacheWidth,
        placeholder: (_) => const ColoredBox(color: Color(0xFFC4500F)),
      ),
    ),
  );
}

/// A foto de perfil; enquanto ela não chega, ou se não chegar, [fallback].
class SpotPortrait extends StatelessWidget {
  const SpotPortrait({
    super.key,
    required this.url,
    required this.size,
    required this.fallback,
  });

  final String url;
  final double size;
  final Widget fallback;

  static const int cacheWidth = 480;

  @override
  Widget build(BuildContext context) => ClipOval(
    child: CachedNetworkImage(
      imageUrl: url,
      width: size,
      height: size,
      fit: BoxFit.cover,
      memCacheWidth: cacheWidth,
      placeholder: (_, _) => fallback,
      errorWidget: (_, _, _) => fallback,
    ),
  );
}
