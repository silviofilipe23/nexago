import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../focus_palette.dart';

/// As quadras ao vivo lado a lado: uma inteira e a ponta da próxima, que é o que
/// conta que dá para arrastar. Com uma quadra só, o cartão ocupa a largura.
///
/// Quem fica na tela é a PARTIDA, não a posição: jogos entram e saem da lista o
/// dia todo, e o cartão que a pessoa está lendo não pode virar outro.
class FocusArenaCarousel extends StatefulWidget {
  const FocusArenaCarousel({
    super.key,
    required this.heightOf,
    required this.children,
  });

  /// Altura comum dos cartões, dada a largura de cada um.
  final double Function(double cardWidth) heightOf;

  /// Cada cartão com `key` própria: é por ela que a partida é reencontrada.
  final List<Widget> children;

  static const double _gap = 10;

  @override
  State<FocusArenaCarousel> createState() => _FocusArenaCarouselState();
}

class _FocusArenaCarouselState extends State<FocusArenaCarousel>
    with AutomaticKeepAliveClientMixin {
  /// O cartão na tela. Mora aqui, e não no paginador, porque o paginador é
  /// refeito quando a largura muda ou quando sobra uma quadra só.
  late Key? _visible = widget.children.first.key;

  /// Rolar a fila até o fim e voltar não perde a página.
  @override
  bool get wantKeepAlive => true;

  @override
  void didUpdateWidget(FocusArenaCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    _visible = _survivor(oldWidget.children, widget.children);
  }

  /// O cartão visível, se continua na lista; se saiu, o vizinho mais próximo,
  /// primeiro para a frente, que é quem ocupa o lugar dele.
  Key? _survivor(List<Widget> before, List<Widget> after) {
    final alive = {for (final child in after) child.key};
    if (alive.contains(_visible)) return _visible;
    final at = before.indexWhere((child) => child.key == _visible);
    if (at < 0) return after.first.key;
    return [
          ...before.skip(at + 1),
          ...before.take(at).toList().reversed,
        ].map((child) => child.key).where(alive.contains).firstOrNull ??
        after[math.min(at, after.length - 1)].key;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final children = widget.children;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (children.length == 1) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
            child: SizedBox(
              height: widget.heightOf(width - AppSpacing.screenH * 2),
              child: children.single,
            ),
          );
        }
        const gap = FocusArenaCarousel._gap;
        // Em tela estreita a ponta encolhe para o placar não perder espaço.
        final peek = width < 360 ? 36.0 : 64.0;
        final viewport = width - AppSpacing.screenH - gap;
        final fraction = math.min(1.0, (viewport - peek + gap) / viewport);
        final page = children.indexWhere((child) => child.key == _visible);
        final pager = _Pager(
          // Outra largura (girou, dobrou) pede outro controlador.
          key: ValueKey(fraction),
          height: widget.heightOf(viewport * fraction - gap),
          viewportFraction: fraction,
          gap: gap,
          page: math.max(0, page),
          onPage: (page) => _visible = widget.children[page].key,
          children: children,
        );
        // Numa coluna mais estreita que a janela (tablet), o vizinho pintado
        // fora dela não responderia ao toque: ele termina onde a coluna termina.
        return width < MediaQuery.sizeOf(context).width
            ? ClipRect(child: pager)
            : pager;
      },
    );
  }
}

class _Pager extends StatefulWidget {
  const _Pager({
    super.key,
    required this.height,
    required this.viewportFraction,
    required this.gap,
    required this.page,
    required this.onPage,
    required this.children,
  });

  final double height;
  final double viewportFraction;
  final double gap;

  /// Onde está, na lista atual, o cartão que a pessoa está vendo.
  final int page;
  final ValueChanged<int> onPage;
  final List<Widget> children;

  @override
  State<_Pager> createState() => _PagerState();
}

class _PagerState extends State<_Pager> {
  late final PageController _controller = PageController(
    initialPage: widget.page,
    viewportFraction: widget.viewportFraction,
  )..addListener(_onScroll);
  late int _page = widget.page;

  /// Lê a página do controlador em vez de `onPageChanged`: aquele só avisa
  /// quando o ÍNDICE muda, e aqui o índice também muda sem arrasto.
  void _onScroll() {
    final page = (_controller.page ?? 0).round().clamp(
      0,
      widget.children.length - 1,
    );
    if (page == _page) return;
    widget.onPage(page);
    setState(() => _page = page);
  }

  @override
  void didUpdateWidget(_Pager oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.page == _page &&
        widget.children.length == oldWidget.children.length) {
      return;
    }
    final moved = widget.page - _page;
    _page = widget.page;
    if (!_controller.hasClients) return;
    final position = _controller.position;
    if (!position.hasViewportDimension) return;
    // Acompanha a partida ANTES deste layout. `jumpToPage` avisaria os ouvintes
    // no meio do build, e depois do quadro a pessoa veria o cartão errado
    // piscar. No meio de um arrasto, desloca sem soltar o dedo dela.
    final extent = position.viewportDimension * widget.viewportFraction;
    final end = widget.children.length * extent - position.viewportDimension;
    final target = position.isScrollingNotifier.value
        ? position.pixels + moved * extent
        : _page * extent;
    position.correctPixels(target.clamp(0.0, math.max(0.0, end)));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.only(left: AppSpacing.screenH, right: widget.gap),
          child: SizedBox(
            height: widget.height,
            child: PageView(
              controller: _controller,
              padEnds: false,
              // As pontas dos vizinhos vão até a borda da tela.
              clipBehavior: Clip.none,
              allowImplicitScrolling: true,
              children: [
                for (final child in widget.children)
                  Padding(
                    key: ValueKey(('page', child.key)),
                    padding: EdgeInsets.only(right: widget.gap),
                    child: child,
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _Dots(count: widget.children.length, current: _page),
      ],
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.current});

  final int count;
  final int current;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        height: 6,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            children: [
              for (var i = 0; i < count; i++)
                AnimatedContainer(
                  key: ValueKey('focus-arena-dot-$i'),
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : AppMotion.base,
                  curve: AppMotion.curve,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == current ? 20 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: i == current
                        ? AppColors.onSurface
                        : FocusPalette.dash,
                    borderRadius: AppRadii.pillAll,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
