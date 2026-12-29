import 'package:flutter/cupertino.dart' show CupertinoRouteTransitionMixin;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../domain/arena_review_pulso_logic.dart';
import '../../arena_review_page.dart';
import '../agenda_review_island/agenda_review_art.dart';
import '../agenda_review_island/agenda_review_look.dart';
import '../arena_review_pulso/pulso_look.dart';
import 'arena_review_origin.dart';
import 'arena_review_widgets.dart';

const Duration _open = Duration(milliseconds: 460);

/// Quanto a tela leva para se recolher na ilha.
const Duration arenaReviewReturn = Duration(milliseconds: 340);

/// A página de `/booking/:bookingId/review`. Aberta pela ilha da Agenda (com
/// [ArenaReviewOrigin] no `extra`), ela cresce da cápsula; por link, push ou
/// detalhe da reserva, entra como qualquer tela.
Page<void> buildArenaReviewPage(BuildContext context, GoRouterState state) {
  final extra = state.extra;
  final origin = extra is ArenaReviewOrigin ? extra : null;
  final name = state.name ?? state.path;
  final arguments = <String, String>{
    ...state.pathParameters,
    ...state.uri.queryParameters,
  };
  final child = ArenaReviewPage(
    bookingId: state.pathParameters['bookingId']?.trim() ?? '',
    initialRating: parseArenaReviewRatingQuery(
      state.uri.queryParameters[arenaReviewRatingQuery],
    ),
    preloaded: origin?.review,
  );
  if (origin == null) {
    return MaterialPage<void>(
      key: state.pageKey,
      name: name,
      arguments: arguments,
      restorationId: state.pageKey.value,
      child: child,
    );
  }
  return CustomTransitionPage<void>(
    key: state.pageKey,
    name: name,
    arguments: arguments,
    restorationId: state.pageKey.value,
    transitionDuration: _open,
    reverseTransitionDuration: arenaReviewReturn,
    transitionsBuilder: (context, animation, secondary, child) =>
        _transition(context, origin, animation, secondary, child),
    child: child,
  );
}

Widget _transition(
  BuildContext context,
  ArenaReviewOrigin origin,
  Animation<double> animation,
  Animation<double> secondary,
  Widget child,
) {
  final route = ModalRoute.of(context);
  final still = MediaQuery.disableAnimationsOf(context);
  final grown = ArenaReviewGrowth(
    animation: animation,
    origin: origin,
    morphs: !still && MediaQuery.sizeOf(context) == origin.screen,
    child: child,
  );
  final isIos = Theme.of(context).platform == TargetPlatform.iOS;
  if (!isIos || route is! PageRoute<void>) return grown;
  // Só pelo voltar com o dedo na borda: a entrada é a da ilha, e o arrasto
  // recolhe a tela de volta para ela.
  return CupertinoRouteTransitionMixin.buildPageTransitions<void>(
    route,
    context,
    kAlwaysCompleteAnimation,
    secondary,
    grown,
  );
}

/// A tela nasce no lugar da ilha e cresce até ocupar tudo, enquanto a foto
/// pequena viaja até virar a foto do palco. Na volta, o caminho inverso.
class ArenaReviewGrowth extends StatelessWidget {
  const ArenaReviewGrowth({
    super.key,
    required this.animation,
    required this.origin,
    required this.morphs,
    required this.child,
  });

  final Animation<double> animation;
  final ArenaReviewOrigin origin;

  /// Desligado com "reduzir movimento", ou se a tela girou: só aparece e some.
  final bool morphs;
  final Widget child;

  static const double _scrim = 0.5;

  /// Trechos do tempo em que a janela cobre a ilha (na ida) e a devolve (na
  /// volta, mais longo: a ilha reaparece com a janela já pousada nela).
  static const Interval _cover = Interval(0, 0.1);
  static const Interval _giveBack = Interval(0, 0.35);

  /// Trechos do caminho em que o fundo da cápsula dá lugar à tela e a foto que
  /// viaja entrega para a do palco. No fim, com as duas quase no mesmo lugar:
  /// antes disso se via quem joga duplicado.
  static const Interval _uncover = Interval(0.7, 0.95);
  static const Interval _handOver = Interval(0.88, 1);

  /// O escuro sob o texto: o do carimbo da ilha vira o do pé do palco.
  static final LinearGradient _islandVeil = _veil(
    const [0, 0.26, 0.62, 1],
    0.62,
    0.62,
  );
  static final LinearGradient _stageVeil = _veil(
    const [0, 0.51, 0.78, 0.99],
    0.8,
    1,
  );

  static LinearGradient _veil(List<double> stops, double low, double foot) =>
      LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: stops,
        colors: [
          PulsoLook.shade(0),
          PulsoLook.shade(0),
          PulsoLook.shade(low),
          PulsoLook.shade(foot),
        ],
      );

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: animation,
    child: child,
    builder: (context, child) {
      final value = animation.value;
      final t = morphs ? _eased(context, value) : 1.0;
      // A mesma árvore do começo ao fim: a tela não pode perder o estado.
      return Stack(
        fit: StackFit.expand,
        children: [
          IgnorePointer(
            child: ColoredBox(
              color: PulsoLook.shade(morphs ? _scrim * value : 0),
            ),
          ),
          Opacity(
            opacity: morphs ? _presence(value) : value,
            child: ClipRRect(
              clipBehavior: t < 1 ? Clip.antiAlias : Clip.none,
              clipper: _Window(origin, t),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  child!,
                  if (t < 1) IgnorePointer(child: _capsuleOver(context, t)),
                ],
              ),
            ),
          ),
        ],
      );
    },
  );

  double _presence(double value) =>
      (animation.status == AnimationStatus.reverse ? _giveBack : _cover)
          .transform(value);

  /// Sai rápido e pousa devagar nos dois sentidos; com o dedo na borda, segue
  /// o dedo.
  double _eased(BuildContext context, double value) {
    final route = ModalRoute.of(context);
    if (route is PageRoute && route.popGestureInProgress) return value;
    return animation.status == AnimationStatus.reverse
        ? 1 - PulsoMotion.ease.transform(1 - value)
        : PulsoMotion.ease.transform(value);
  }

  Widget _capsuleOver(BuildContext context, double t) => Stack(
    fit: StackFit.expand,
    children: [
      Opacity(
        opacity: 1 - _uncover.transform(t),
        child: ColoredBox(
          color: Color.lerp(AgendaReviewLook.ground, PulsoLook.ground, t)!,
        ),
      ),
      Positioned.fromRect(
        rect: Rect.lerp(_islandPhoto, _stagePhoto(context), t)!,
        child: Opacity(
          opacity: 1 - _handOver.transform(t),
          child: AgendaReviewPhotoFade(
            edge: t,
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                gradient: LinearGradient.lerp(_islandVeil, _stageVeil, t),
              ),
              child: AgendaReviewArt(
                coverUrl: origin.review.coverUrl,
                sport: origin.review.sport,
                rating: origin.rating,
              ),
            ),
          ),
        ),
      ),
    ],
  );

  Rect get _islandPhoto => Rect.fromLTWH(
    origin.island.left,
    origin.island.top,
    origin.photoWidth,
    origin.island.height,
  );

  /// Onde o palco põe a foto com a nota já marcada.
  Rect _stagePhoto(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final stage = ArenaPulsoMetrics(
      width: size.width,
      height: size.height,
      safeTop: 0,
      safeBottom: 0,
      keyboard: 0,
      textScale: 1,
    );
    return Rect.fromLTWH(
      0,
      stage.photoTop(ArenaPulsoStage.rate),
      size.width,
      stage.photoHeight(ArenaPulsoStage.rate),
    );
  }
}

/// A janela que vai da cápsula à tela inteira.
class _Window extends CustomClipper<RRect> {
  const _Window(this.origin, this.t);

  final ArenaReviewOrigin origin;
  final double t;

  @override
  RRect getClip(Size size) => RRect.fromRectAndRadius(
    Rect.lerp(origin.island, Offset.zero & size, t)!,
    Radius.circular(origin.radius * (1 - t)),
  );

  @override
  bool shouldReclip(_Window old) => old.t != t || old.origin != origin;
}
