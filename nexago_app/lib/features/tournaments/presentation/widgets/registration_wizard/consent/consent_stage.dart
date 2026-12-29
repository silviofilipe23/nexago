import 'package:flutter/material.dart';

import '../../../../../../core/theme/app_colors.dart';
import '../../../../../../core/theme/app_theme_colors.dart';
import '../../../../../athlete/presentation/jogar/widgets/jogar_look.dart';
import '../../../../domain/tournament_cover_art.dart';
import '../../tournament_cover_image.dart';
import 'consent_look.dart';

/// O alto da tela: a capa atrás de [child] (cabeçalho e faixa), passando por
/// baixo do primeiro aceite. No escuro ela se desfaz no próprio fundo e o
/// clarão laranja desce até os aceites; no claro termina reta, atrás do cartão.
class ConsentStageBackdrop extends StatelessWidget {
  const ConsentStageBackdrop({
    super.key,
    required this.coverUrl,
    required this.sport,
    required this.top,
    required this.inset,
    required this.given,
    required this.child,
  });

  final String? coverUrl;
  final String sport;
  final double top;
  final double inset;
  final int given;
  final Widget child;

  /// Quanto a capa avança por baixo do primeiro aceite.
  static const double _overlap = 56;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: 0,
          top: 0,
          right: 0,
          bottom: -_overlap,
          child: ConsentStage(
            coverUrl: coverUrl,
            sport: sport,
            top: top,
            inset: inset,
            given: given,
          ),
        ),
        if (colors.isDark)
          Positioned(
            left: 0,
            top: 0,
            right: 0,
            height: ConsentGlow.height,
            child: ExcludeSemantics(
              child: ConsentGlow(top: top, given: given),
            ),
          ),
        child,
      ],
    );
  }
}

/// A capa do torneio de borda a borda no alto da tela, sempre à direita, e os
/// véus que dão base ao texto por cima dela. Sem capa, entra a arte do
/// esporte; sem arte, fica só o fundo escuro.
///
/// Clareia um pouco a cada aceite ([given]).
class ConsentStage extends StatelessWidget {
  const ConsentStage({
    super.key,
    required this.coverUrl,
    required this.sport,
    required this.top,
    required this.inset,
    required this.given,
  });

  final String? coverUrl;
  final String sport;

  /// Onde começa a linha do voltar.
  final double top;

  /// Folga lateral até a coluna de leitura (tablet).
  final double inset;
  final int given;

  /// As medidas do desenho: tela de 390 com a linha do voltar em 59.
  static const double _designWidth = 390;
  static const double _designTop = 59;

  /// A foto cresce com a tela só até aqui.
  static const double _maxGrowth = 1.6;

  static const List<double> _shade = [0.2, 0.1, 0];

  @override
  Widget build(BuildContext context) {
    final url = coverUrl?.trim() ?? '';
    final art = TournamentCoverArt.assetFor(sport);
    final drop = top - _designTop;
    return ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final growth = (constraints.maxWidth / _designWidth).clamp(
            0.0,
            _maxGrowth,
          );
          return ClipRect(
            child: ColoredBox(
              color: JogarLook.ground,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (url.isNotEmpty)
                    Positioned(
                      top: -8 + drop,
                      right: -76 * growth,
                      width: 280 * growth,
                      height: 420 * growth,
                      child: TournamentCoverImage(
                        coverUrl: url,
                        sport: sport,
                        artAlignment: const Alignment(0.9, 0),
                        memCacheWidth:
                            (280 *
                                    growth *
                                    MediaQuery.devicePixelRatioOf(context))
                                .round(),
                        placeholder: (_) => const SizedBox.expand(),
                      ),
                    )
                  else if (art != null)
                    Positioned(
                      top: -6 + drop,
                      right: -14 * growth,
                      width: 492 * growth,
                      height: 328 * growth,
                      child: Image.asset(art, fit: BoxFit.cover),
                    ),
                  CustomPaint(
                    painter: _VeilPainter(
                      drop: drop,
                      inset: inset,
                      growth: growth,
                      wideArt: url.isEmpty,
                    ),
                  ),
                  AnimatedOpacity(
                    opacity: _shade[given],
                    duration: ConsentLook.motion(context, ConsentLook.swap),
                    child: const ColoredBox(color: JogarLook.ground),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Os véus: da esquerda (título), de cima (relógio), de baixo (a foto vira o
/// fundo) e atrás da linha do voltar.
class _VeilPainter extends CustomPainter {
  const _VeilPainter({
    required this.drop,
    required this.inset,
    required this.growth,
    required this.wideArt,
  });

  final double drop;
  final double inset;
  final double growth;

  /// A arte do esporte é deitada: entra mais pela esquerda que a capa e
  /// começa abaixo do alto da tela.
  final bool wideArt;

  static Color _veil(double alpha) => JogarLook.ground.withValues(alpha: alpha);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    void band(
      List<(double, double)> stops,
      double length, {
      bool down = false,
    }) => canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: down ? Alignment.topCenter : Alignment.centerLeft,
          end: down ? Alignment.bottomCenter : Alignment.centerRight,
          colors: [for (final (_, alpha) in stops) _veil(alpha)],
          stops: [for (final (at, _) in stops) (at / length).clamp(0.0, 1.0)],
        ).createShader(rect),
    );

    // Contados da direita, onde a foto está presa.
    double x(double design) =>
        size.width - (ConsentStage._designWidth - design) * growth;
    band([
      (x(wideArt ? 120 : 186), 1),
      (x(228), 0.74),
      (x(264), 0.42),
      (x(292), 0.06),
      (x(320), 0),
    ], size.width);

    if (wideArt) {
      band([(50 + drop, 1), (104 + drop, 0)], size.height, down: true);
    }
    band(
      [
        (0, 0.55),
        (70 + drop, 0.10),
        (150 + drop, 0),
        (192 + drop, 0.22),
        (240 + drop, 0.78),
        (292 + drop, 1),
      ],
      size.height,
      down: true,
    );

    void pool(Offset center, Size radii, List<(double, double)> stops) => canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..scale(1, radii.height / radii.width)
      ..drawCircle(
        Offset.zero,
        radii.width,
        Paint()
          ..shader =
              RadialGradient(
                colors: [for (final (_, alpha) in stops) _veil(alpha)],
                stops: [for (final (at, _) in stops) at],
              ).createShader(
                Rect.fromCircle(center: Offset.zero, radius: radii.width),
              ),
      )
      ..restore();

    pool(Offset(inset + 286, 94 + drop), const Size(96, 30), const [
      (0, 0.62),
      (0.55, 0.56),
      (1, 0),
    ]);
    pool(Offset(inset + 200, 82 + drop), const Size(190, 44), const [
      (0, 0.60),
      (0.6, 0.50),
      (1, 0),
    ]);
  }

  @override
  bool shouldRepaint(_VeilPainter old) =>
      old.drop != drop ||
      old.inset != inset ||
      old.growth != growth ||
      old.wideArt != wideArt;
}

/// O clarão laranja que desce da capa e cresce a cada aceite. Só no escuro: no
/// claro ele sujaria o fundo.
class ConsentGlow extends StatelessWidget {
  const ConsentGlow({super.key, required this.top, required this.given});

  final double top;
  final int given;

  static const double height = 700;
  static const List<double> _strength = [0.45, 0.72, 1];

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: _strength[given]),
    duration: ConsentLook.motion(context, ConsentLook.swap),
    builder: (context, strength, _) => CustomPaint(
      size: Size.infinite,
      painter: _GlowPainter(top: top, strength: strength),
    ),
  );
}

class _GlowPainter extends CustomPainter {
  const _GlowPainter({required this.top, required this.strength});

  final double top;
  final double strength;

  static const double _radius = 340;

  @override
  void paint(Canvas canvas, Size size) {
    Color brand(double alpha) =>
        AppColors.brand.withValues(alpha: alpha * strength);
    canvas
      ..save()
      ..translate(size.width - 60, top + 131)
      ..scale(1, 300 / _radius)
      ..drawCircle(
        Offset.zero,
        _radius,
        Paint()
          ..blendMode = BlendMode.screen
          ..shader = RadialGradient(
            colors: [brand(0.30), brand(0.08), brand(0)],
            stops: const [0, 0.6, 1],
          ).createShader(Rect.fromCircle(center: Offset.zero, radius: _radius)),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_GlowPainter old) =>
      old.top != top || old.strength != strength;
}
