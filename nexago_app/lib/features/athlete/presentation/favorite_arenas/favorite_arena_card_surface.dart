import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../domain/favorite_arenas/favorite_arenas_pile_layout.dart';
import '../widgets/arena_search/arena_search_highlight.dart';
import 'favorite_arenas_style.dart';

/// Altura do cartão aberto em tela 3x. A pilha monta todas as capas de uma
/// vez: no tamanho original elas pesariam na memória.
const int _coverCacheHeight = 1200;

typedef FavoriteArenaCoverBuilder = Widget Function(String url);

/// A foto de capa. Num provider para os testes trocarem a imagem de rede.
final favoriteArenaCoverProvider = Provider<FavoriteArenaCoverBuilder>(
  (ref) => (url) => CachedNetworkImage(
        imageUrl: url,
        fit: BoxFit.cover,
        alignment: favoriteArenaCoverAlignment,
        memCacheHeight: _coverCacheHeight,
        errorWidget: (_, _, _) => const SizedBox.shrink(),
      ),
);

/// O nome fica à esquerda, sob o véu: a foto mostra mais o lado direito.
const Alignment favoriteArenaCoverAlignment = Alignment(0.72, 0);

/// O fundo do cartão: foto (ou a quadra em linha, sem capa), véus e aresta.
/// Muda com a [pose]: a mesma imagem vai de faixa a cartão aberto.
class FavoriteArenaCardSurface extends StatelessWidget {
  const FavoriteArenaCardSurface({
    super.key,
    required this.arenaId,
    required this.cover,
    required this.muted,
    required this.pose,
    required this.textExtent,
    required this.headExtent,
    required this.footExtent,
  });

  final String arenaId;

  /// Nulo sem capa.
  final Widget? cover;

  /// Sem vaga: a foto apaga e perde a cor.
  final bool muted;
  final FavoritePilePose pose;

  /// Até onde o nome vai (0 a 1 da largura): o véu fica cheio até ali.
  final double textExtent;

  /// Altura do véu de cima e do pé cheio com o cartão aberto.
  final double headExtent;
  final double footExtent;

  static const double _photoMinHeight = 324;

  static Color colorOf(String arenaId, {required bool hasCover}) =>
      hasCover ? FavoriteCardColors.base : arenaSearchTintColor(arenaId);

  @override
  Widget build(BuildContext context) {
    final o = pose.openness;
    final hasCover = cover != null;
    final base = colorOf(arenaId, hasCover: hasCover);
    final artHeight = math.max(_photoMinHeight, pose.height - 12 - 90 * o);
    final footOpacity = hasCover ? 1 - pose.compactness : o;
    final footHeight = 104 + (footExtent - 104) * o;
    Widget? art = cover;
    if (art != null && muted) {
      art = ColorFiltered(colorFilter: _quiet, child: art);
    }

    return Stack(
      children: [
        Positioned.fill(child: ColoredBox(color: base)),
        Positioned(
          left: 0,
          right: 0,
          top: -52 * (1 - o),
          height: artHeight,
          child: art ?? CustomPaint(painter: _CourtPainter(base, o)),
        ),
        if (hasCover) ...[
          Positioned.fill(child: _sideScrim(1 - 0.9 * o)),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: headExtent,
            child: _scrim(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              color: FavoriteCardColors.scrim,
              alphas: [0.78 * o, 0.62 * o, 0],
              stops: const [0, 0.5, 1],
            ),
          ),
        ],
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: footHeight,
          child: _scrim(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            color: base,
            alphas: [footOpacity, footOpacity, 0],
            stops: const [0, 0.62, 1],
          ),
        ),
      ],
    );
  }

  Widget _sideScrim(double opacity) {
    final solid = textExtent.clamp(0.52, 0.94);
    return _scrim(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      color: FavoriteCardColors.scrim,
      alphas: [0.8 * opacity, 0.66 * opacity, 0.12 * opacity],
      stops: [0, solid, math.max(0.86, math.min(1, solid + 0.12))],
    );
  }

  static Widget _scrim({
    required Alignment begin,
    required Alignment end,
    required Color color,
    required List<double> alphas,
    required List<double> stops,
  }) =>
      DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: begin,
            end: end,
            colors: [for (final a in alphas) color.withValues(alpha: a)],
            stops: stops,
          ),
        ),
      );

  /// Tons de cinza a 85% e brilho a 55%, numa matriz só.
  static final ColorFilter _quiet = () {
    const gray = 0.85;
    const light = 0.55;
    const r = 0.2126, g = 0.7152, b = 0.0722;
    List<double> row(double keepR, double keepG, double keepB) => [
          for (final (weight, keep) in [(r, keepR), (g, keepG), (b, keepB)])
            light * (gray * weight + (1 - gray) * keep),
          0,
          0,
        ];
    return ColorFilter.matrix([
      ...row(1, 0, 0),
      ...row(0, 1, 0),
      ...row(0, 0, 1),
      0, 0, 0, 1, 0, //
    ]);
  }();
}

/// Arena sem capa: a quadra vista de cima, em linha, no tom da cor chapada.
class _CourtPainter extends CustomPainter {
  const _CourtPainter(this.tint, this.openness);

  final Color tint;
  final double openness;

  @override
  void paint(Canvas canvas, Size size) {
    final line = HSLColor.fromColor(tint)
        .withSaturation(0.45)
        .withLightness(0.65)
        .toColor();
    // Com o cartão aberto a quadra vai para o meio e cresce um pouco.
    canvas
      ..save()
      ..translate(size.width - 98 - 60 * openness, 134 + 30 * openness)
      ..scale(1 + 0.1 * openness)
      ..rotate(-20 * math.pi / 180);
    final court = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: 192, height: 96),
      const Radius.circular(2),
    );
    canvas
      ..drawRRect(court, Paint()..color = line.withValues(alpha: 0.07))
      ..drawRRect(
        court,
        Paint()
          ..color = line.withValues(alpha: 0.38)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      )
      ..drawLine(
        const Offset(0, -60),
        const Offset(0, 60),
        Paint()
          ..color = line.withValues(alpha: 0.75)
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_CourtPainter old) =>
      old.tint != tint || old.openness != openness;
}

/// A aresta do cartão: um fio de luz em cima e o contorno quase apagado.
class FavoriteArenaCardEdge extends CustomPainter {
  const FavoriteArenaCardEdge();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(0.5);
    final shape =
        RRect.fromRectAndRadius(rect, const Radius.circular(AppRadii.xl));
    Paint stroke() => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas
      ..drawRRect(
        shape,
        stroke()..color = AppColors.white.withValues(alpha: 0.07),
      )
      ..drawRRect(
        shape,
        stroke()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppColors.white.withValues(alpha: 0.3),
              AppColors.white.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromLTWH(0, 0, size.width, 20)),
      );
  }

  @override
  bool shouldRepaint(FavoriteArenaCardEdge old) => false;
}
