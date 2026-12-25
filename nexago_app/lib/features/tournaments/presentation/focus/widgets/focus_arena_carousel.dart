import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../focus_palette.dart';

/// As quadras ao vivo lado a lado: uma inteira e a ponta da próxima, que é o que
/// conta que dá para arrastar. Com uma quadra só, o cartão ocupa a largura.
class FocusArenaCarousel extends StatelessWidget {
  const FocusArenaCarousel({
    super.key,
    required this.heightOf,
    required this.children,
  });

  /// Altura comum dos cartões, dada a largura de cada um.
  final double Function(double cardWidth) heightOf;

  /// Cada cartão com `key` própria: a ordem muda quando um jogo termina.
  final List<Widget> children;

  static const double _gap = 10;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (children.length == 1) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
            child: SizedBox(
              height: heightOf(width - AppSpacing.screenH * 2),
              child: children.single,
            ),
          );
        }
        // Em tela estreita a ponta encolhe para o placar não perder espaço.
        final peek = width < 360 ? 36.0 : 64.0;
        final viewport = width - AppSpacing.screenH - _gap;
        final fraction = math.min(1.0, (viewport - peek + _gap) / viewport);
        return _Pager(
          // Outra largura (girou, dobrou) pede outro controlador.
          key: ValueKey(fraction),
          height: heightOf(viewport * fraction - _gap),
          viewportFraction: fraction,
          gap: _gap,
          children: children,
        );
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
    required this.children,
  });

  final double height;
  final double viewportFraction;
  final double gap;
  final List<Widget> children;

  @override
  State<_Pager> createState() => _PagerState();
}

class _PagerState extends State<_Pager> {
  late final PageController _controller = PageController(
    viewportFraction: widget.viewportFraction,
  );
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.children.length;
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
              onPageChanged: (page) => setState(() => _page = page),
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
        _Dots(count: count, current: math.min(_page, count - 1)),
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
