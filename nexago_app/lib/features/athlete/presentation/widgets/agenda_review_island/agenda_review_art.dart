import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../../core/sports/sport_catalog.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../domain/arena_review_pulso_logic.dart';
import '../arena_review_pulso/pulso_look.dart';
import '../arena_review_pulso/pulso_tone.dart';

/// A imagem da ilha, no tamanho que o pai der: a capa da arena ou, sem capa, o
/// laranja queimado com o ícone do esporte. Com nota, toma a mesma luz de
/// humor da tela de avaliar, para uma virar a outra sem emenda.
class AgendaReviewArt extends StatelessWidget {
  const AgendaReviewArt({
    super.key,
    required this.coverUrl,
    required this.sport,
    required this.rating,
    this.loading = false,
    this.iconAlignment = const Alignment(0, -0.83),
  });

  final String? coverUrl;
  final String sport;
  final int? rating;

  /// Ainda não se sabe se a arena tem capa: fica o escuro, sem mostrar o
  /// ícone para logo trocá-lo pela foto.
  final bool loading;
  final Alignment iconAlignment;

  /// Um pouco maior que o corte justo: em 104 pontos, quem joga precisa
  /// ocupar mais o quadro.
  static const double _zoom = 1.07;

  /// O corte da tela de avaliar: quem joga costuma estar à direita na capa.
  static const Alignment _focus = Alignment(0.8, 0);

  /// Pequena, a capa precisa de mais luz para se ler.
  static const PulsoTone _bright = PulsoTone(
    matrix: [
      1.5, 0, 0, 0, 0, //
      0, 1.5, 0, 0, 0, //
      0, 0, 1.5, 0, 0, //
      0, 0, 0, 1, 0, //
    ],
    tint: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [AppColors.white, AppColors.white],
      stops: [0, 1],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final rated = rating != null;
    final url = coverUrl;
    return TweenAnimationBuilder<PulsoTone>(
      tween: PulsoToneTween(
        end: rated ? PulsoTone.of(arenaPulsoMoodOf(rating)) : _bright,
      ),
      duration: PulsoMotion.of(context, PulsoMotion.word),
      builder: (context, tone, _) => Stack(
        fit: StackFit.expand,
        children: [
          if (url != null)
            ClipRect(
              child: Transform.scale(
                scale: _zoom,
                child: _cover(context, url, tone),
              ),
            )
          else if (!loading)
            _fallback(tone),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: tone.tint,
              backgroundBlendMode: BlendMode.multiply,
            ),
          ),
        ],
      ),
    );
  }

  Widget _cover(BuildContext context, String url, PulsoTone tone) =>
      CachedNetworkImage(
        imageUrl: url,
        fadeInDuration: PulsoMotion.of(context, AppMotion.base),
        fadeOutDuration: Duration.zero,
        placeholder: (_, _) => const SizedBox.shrink(),
        errorWidget: (_, _, _) => _fallback(tone),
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

  /// O laranja já é claro: só perde a cor quando há nota.
  Widget _fallback(PulsoTone tone) {
    final art = _Fallback(sport: sport, iconAlignment: iconAlignment);
    return rating == null
        ? art
        : ColorFiltered(colorFilter: tone.filter, child: art);
  }
}

/// A borda direita da imagem some no vidro da ilha. [edge] é o que resta dela
/// na ponta (0 some, 1 inteira).
class AgendaReviewPhotoFade extends StatelessWidget {
  const AgendaReviewPhotoFade({super.key, required this.child, this.edge = 0});

  final Widget child;
  final double edge;

  /// A última coluna fica vazia: com a ilha ampliada sob o dedo, a máscara não
  /// alcança o pixel quebrado da borda e ele aparecia como um risco.
  static const double _seam = 1;

  @override
  Widget build(BuildContext context) => ShaderMask(
    blendMode: BlendMode.dstIn,
    shaderCallback: (rect) => LinearGradient(
      colors: [
        AppColors.black,
        AppColors.black,
        AppColors.black.withValues(alpha: edge),
      ],
      stops: const [0, 0.72, 1],
    ).createShader(rect),
    child: Padding(
      padding: EdgeInsets.only(right: edge < 1 ? _seam : 0),
      child: child,
    ),
  );
}

class _Fallback extends StatelessWidget {
  const _Fallback({required this.sport, required this.iconAlignment});

  final String sport;
  final Alignment iconAlignment;

  static const double _iconShare = 0.46;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment(0.34, -1),
        end: Alignment(-0.34, 1),
        colors: [Color(0xFFE0692A), Color(0xFF7A3A1C), Color(0xFF1E1210)],
        stops: [0, 0.46, 1],
      ),
    ),
    child: LayoutBuilder(
      builder: (context, box) => Align(
        alignment: iconAlignment,
        child: Icon(
          agendaReviewSportIcon(sport),
          size: box.biggest.shortestSide * _iconShare,
          color: const Color(0xCCFFC9A3),
        ),
      ),
    ),
  );
}

/// Ícone do esporte da reserva; sem esporte conhecido, a arena.
IconData agendaReviewSportIcon(String sport) => switch (SportCatalog.resolve(
  sport,
)?.code) {
  'beachVolleyball' || 'indoorVolleyball' => Icons.sports_volleyball_outlined,
  'beachTennis' || 'tennis' || 'padel' => Icons.sports_tennis_outlined,
  'footvolley' || 'football' => Icons.sports_soccer_outlined,
  'basketball' => Icons.sports_basketball_outlined,
  _ => Icons.stadium_outlined,
};
