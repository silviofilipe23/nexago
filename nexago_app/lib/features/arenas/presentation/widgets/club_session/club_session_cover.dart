import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../../core/theme/app_motion.dart';
import 'club_session_palette.dart';

const _fallbackArt = 'assets/images/sports/beach_tennis.webp';

/// A capa da arena no alto, de borda a borda: sobe mais devagar que a folha e
/// estica quando a tela é puxada para baixo.
class ClubSessionCover extends StatelessWidget {
  const ClubSessionCover({
    super.key,
    required this.scroll,
    required this.isLoading,
    this.coverUrl,
  });

  static const double _parallax = 0.4;
  static const double _stretch = 300;
  static const double _footShade = 170;
  static const double _topShade = 84;

  final ScrollController scroll;

  /// As arenas ainda não chegaram: fica só o fundo, para a arte reserva não
  /// piscar antes da foto.
  final bool isLoading;
  final String? coverUrl;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final url = coverUrl?.trim() ?? '';
    final cover = RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: ClubSessionStageColors.ground),
          if (url.isNotEmpty)
            CachedNetworkImage(
              imageUrl: url,
              fit: BoxFit.cover,
              fadeInDuration: AppMotion.base,
              placeholder: (_, _) => const SizedBox.shrink(),
              errorWidget: (_, _, _) => const _FallbackArt(),
              imageBuilder: (_, image) => DecoratedBox(
                position: DecorationPosition.foreground,
                // Foto de arena pode ser clara: o véu garante o texto branco.
                decoration: const BoxDecoration(color: Color(0x99020203)),
                child: Image(image: image, fit: BoxFit.cover),
              ),
            )
          else if (!isLoading)
            const _FallbackArt(),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                stops: [0, 0.44, 0.74],
                colors: [
                  Color(0xDB020203),
                  Color(0x9E020203),
                  Color(0x00020203),
                ],
              ),
            ),
          ),
          const Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: _topShade,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0.24, 1],
                  colors: [ClubSessionStageColors.ground, Color(0x00020203)],
                ),
              ),
            ),
          ),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: _footShade,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  stops: [0.34, 1],
                  colors: [ClubSessionStageColors.ground, Color(0x00020203)],
                ),
              ),
            ),
          ),
        ],
      ),
    );
    if (reduceMotion) return ClipRect(child: cover);
    return AnimatedBuilder(
      animation: scroll,
      child: cover,
      builder: (_, child) {
        final y = scroll.hasClients ? scroll.offset : 0.0;
        // Puxada para baixo, a capa cresce até o alto da tela em vez de
        // descolar dele.
        final pull = math.max(0.0, -y);
        return Transform.translate(
          offset: Offset(0, y > 0 ? y * _parallax : y),
          child: Transform.scale(
            alignment: Alignment.topCenter,
            scale: 1 + pull / _stretch,
            child: child,
          ),
        );
      },
    );
  }
}

/// A arte do beach tennis quando a arena não tem capa. A atleta mora à direita:
/// presa por esse lado, a arte não estica no tablet (o resto dela é escuro).
class _FallbackArt extends StatelessWidget {
  const _FallbackArt();

  static const double _width = 560;
  static const double _cutRight = 69;
  static const double _top = 20;
  static const double _gain = 1.7;

  @override
  Widget build(BuildContext context) => Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned(
            right: -_cutRight,
            top: _top,
            width: _width,
            child: ColorFiltered(
              colorFilter: const ColorFilter.matrix([
                _gain, 0, 0, 0, 0, //
                0, _gain, 0, 0, 0,
                0, 0, _gain, 0, 0,
                0, 0, 0, 1, 0,
              ]),
              child: Image.asset(_fallbackArt, fit: BoxFit.fitWidth),
            ),
          ),
        ],
      );
}
