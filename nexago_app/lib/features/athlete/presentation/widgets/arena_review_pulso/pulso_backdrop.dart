import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../../core/theme/app_motion.dart';
import '../../../domain/arena_review_pulso_logic.dart';
import 'pulso_beams.dart';
import 'pulso_look.dart';
import 'pulso_tone.dart';

/// Fundo do palco: a capa da arena banhada na luz da nota, o véu que segura o
/// texto e os refletores. Sem capa, ficam as luzes sobre o escuro quente.
class PulsoBackdrop extends StatelessWidget {
  const PulsoBackdrop({
    super.key,
    required this.metrics,
    required this.stage,
    required this.rating,
    required this.coverUrl,
    required this.invite,
  });

  final ArenaPulsoMetrics metrics;
  final ArenaPulsoStage stage;
  final int? rating;
  final String? coverUrl;

  /// Tempo do convite da abertura, em ms.
  final Animation<double> invite;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: ExcludeSemantics(
          child: RepaintBoundary(
            child: ColoredBox(
              color: PulsoLook.ground,
              child: Stack(
                fit: StackFit.expand,
                clipBehavior: Clip.hardEdge,
                children: [
                  AnimatedPositioned(
                    duration: PulsoMotion.of(context, PulsoMotion.stage),
                    curve: PulsoMotion.ease,
                    left: 0,
                    right: 0,
                    top: metrics.photoTop(stage),
                    height: metrics.photoHeight(stage),
                    child: _Photo(
                      coverUrl: coverUrl,
                      mood: arenaPulsoMoodOf(rating),
                      dimmed: stage == ArenaPulsoStage.write,
                    ),
                  ),
                  PulsoBeams(
                    metrics: metrics,
                    stage: stage,
                    rating: rating,
                    invite: invite,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

class _Photo extends StatelessWidget {
  const _Photo({
    required this.coverUrl,
    required this.mood,
    required this.dimmed,
  });

  final String? coverUrl;
  final ArenaPulsoMood mood;

  /// Comentário aberto: a foto recua para o texto.
  final bool dimmed;

  /// O corte do desenho: quem joga costuma estar à direita na capa.
  static const Alignment _focus = Alignment(0.8, 0);
  static const double _dim = 0.6;

  static const _warmGround = BoxDecoration(
    gradient: RadialGradient(
      center: Alignment(0.23, 0.31),
      radius: 0.95,
      colors: [Color(0xFF3A2415), Color(0xFF0B0806), PulsoLook.ground],
      stops: [0, 0.7, 1],
    ),
  );

  static final _veil = BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        PulsoLook.shade(0.55),
        PulsoLook.shade(0),
        PulsoLook.shade(0),
        PulsoLook.shade(0.62),
        PulsoLook.shade(0.93),
        PulsoLook.ground,
      ],
      stops: const [0, 0.2, 0.51, 0.7, 0.87, 0.99],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<PulsoTone>(
      tween: PulsoToneTween(end: PulsoTone.of(mood)),
      duration: PulsoMotion.of(context, PulsoMotion.rise),
      builder: (context, tone, _) => Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(decoration: _warmGround),
          if (coverUrl case final url?) _cover(context, url, tone),
          // Multiplica direto no que já foi pintado, sem camada extra.
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: tone.tint,
              backgroundBlendMode: BlendMode.multiply,
            ),
          ),
          DecoratedBox(decoration: _veil),
          AnimatedOpacity(
            opacity: dimmed ? _dim : 0,
            duration: PulsoMotion.of(context, PulsoMotion.rise),
            child: const ColoredBox(color: PulsoLook.ground),
          ),
        ],
      ),
    );
  }

  Widget _cover(BuildContext context, String url, PulsoTone tone) =>
      CachedNetworkImage(
        imageUrl: url,
        fadeInDuration: PulsoMotion.of(context, AppMotion.slow),
        fadeOutDuration: Duration.zero,
        placeholder: (_, _) => const SizedBox.shrink(),
        errorWidget: (_, _, _) => const SizedBox.shrink(),
        imageBuilder: (_, image) => DecoratedBox(
          decoration: BoxDecoration(
            image: DecorationImage(
              image: image,
              fit: BoxFit.cover,
              alignment: _focus,
              colorFilter: tone.filter,
            ),
          ),
        ),
      );
}
