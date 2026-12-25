import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../domain/public_professor.dart';
import 'find_professor_card.dart';
import 'find_professor_style.dart';

/// Baralho de professores: uma carta por vez, a próxima espiando à direita.
/// A que sai gira de leve; a que entra cresce até a frente.
///
/// [index] manda: quando muda por fora (setas, trilha) o baralho anda até lá.
class FindProfessorDeck extends StatefulWidget {
  const FindProfessorDeck({
    super.key,
    required this.professors,
    required this.index,
    required this.requested,
    required this.sendingUid,
    required this.onIndexChanged,
    required this.onOpen,
    required this.onContact,
  });

  final List<PublicProfessor> professors;
  final int index;

  /// `professorUid` de quem já recebeu o pedido.
  final Set<String> requested;
  final String? sendingUid;
  final ValueChanged<int> onIndexChanged;
  final ValueChanged<PublicProfessor> onOpen;
  final ValueChanged<PublicProfessor> onContact;

  @override
  State<FindProfessorDeck> createState() => _FindProfessorDeckState();
}

class _FindProfessorDeckState extends State<FindProfessorDeck> {
  PageController? _controller;
  double _fraction = 0;
  late int _shown = widget.index;

  /// Andando por comando: as cartas do caminho não viram a atual.
  bool _driving = false;
  int _move = 0;

  @override
  void didUpdateWidget(FindProfessorDeck old) {
    super.didUpdateWidget(old);
    if (widget.index == _shown) return;
    _shown = widget.index;
    WidgetsBinding.instance.addPostFrameCallback((_) => _travel());
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _travel() async {
    final controller = _controller;
    if (!mounted || controller == null || !controller.hasClients) return;
    final move = ++_move;
    _driving = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      controller.jumpToPage(_shown);
    } else {
      await controller.animateToPage(
        _shown,
        duration: AppMotion.slow,
        curve: AppMotion.curve,
      );
    }
    if (move == _move) _driving = false;
  }

  void _report(int index) {
    if (_driving || index == _shown) return;
    _shown = index;
    widget.onIndexChanged(index);
  }

  /// Dedo no meio de uma viagem: ela para, e a carta que ficou é a atual.
  bool _onScrollEnd(ScrollEndNotification notification) {
    if (notification.depth != 0) return false;
    scheduleMicrotask(() {
      final controller = _controller;
      if (!mounted || controller == null || !controller.hasClients) return;
      _report((controller.page ?? _shown).round());
    });
    return false;
  }

  PageController _controllerFor(double fraction) {
    final current = _controller;
    if (current != null && _fraction == fraction) return current;
    if (current != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => current.dispose());
    }
    _fraction = fraction;
    return _controller = PageController(
      initialPage: _shown,
      viewportFraction: fraction,
      keepPage: false,
    );
  }

  double _offsetOf(PageController controller, int i) {
    final ready = controller.hasClients && controller.position.haveDimensions;
    return i - (ready ? controller.page! : _shown.toDouble());
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        final cardWidth = FindProfessorMetrics.cardWidth(width);
        final step = cardWidth + FindProfessorMetrics.cardGap;
        final controller = _controllerFor(step / width);
        final pages = NotificationListener<ScrollEndNotification>(
          onNotification: _onScrollEnd,
          child: PageView.builder(
            key: ValueKey(_fraction),
            controller: controller,
            clipBehavior: Clip.none,
            itemCount: widget.professors.length,
            onPageChanged: _report,
            itemBuilder: (_, i) => _slot(controller, i, box, cardWidth),
          ),
        );
        if (still) return pages;
        return TweenAnimationBuilder<double>(
          tween: Tween(begin: 1, end: 0),
          duration: AppMotion.slow,
          curve: AppMotion.curve,
          builder: (_, t, child) => Opacity(
            opacity: 1 - t,
            child: Transform.translate(
              offset: Offset(80 * t, 0),
              child:
                  Transform.rotate(angle: t * 3 * math.pi / 180, child: child),
            ),
          ),
          child: pages,
        );
      },
    );
  }

  Widget _slot(
    PageController controller,
    int i,
    BoxConstraints box,
    double cardWidth,
  ) {
    final p = widget.professors[i];
    final current = i == widget.index;
    final step = cardWidth + FindProfessorMetrics.cardGap;
    final centered = FindProfessorMetrics.centered(box.maxWidth);
    // O PageView centraliza a página; no celular a carta encosta na margem.
    final rest = centered
        ? FindProfessorMetrics.cardGap / 2
        : FindProfessorMetrics.margin - (box.maxWidth - step) / 2;
    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) {
        final d = _offsetOf(controller, i);
        final leaving = d.clamp(-1.0, 0.0);
        final scale =
            1 - (centered ? d.abs() : math.max(0.0, d)).clamp(0.0, 1.0) * 0.06;
        return Transform.translate(
          offset: Offset(rest + (centered ? 0 : leaving * 32), 0),
          child: Transform.rotate(
            angle: centered ? 0 : leaving * 7 * math.pi / 180,
            alignment: Alignment.bottomCenter,
            child: Transform.scale(
              scale: scale,
              alignment: centered ? Alignment.center : Alignment.centerLeft,
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  borderRadius:
                      BorderRadius.circular(FindProfessorMetrics.cardRadius),
                  color: context.themeColors.canvas.withValues(
                    alpha: 0.4 * d.abs().clamp(0.0, 1.0),
                  ),
                ),
                child: child,
              ),
            ),
          ),
        );
      },
      child: ExcludeSemantics(
        excluding: !current,
        child: FindProfessorCard(
          key: Key('find-professor-${p.professorUid}'),
          professor: p,
          current: current,
          requested: widget.requested.contains(p.professorUid),
          sending: widget.sendingUid == p.professorUid,
          onOpen:
              current ? () => widget.onOpen(p) : () => widget.onIndexChanged(i),
          onContact:
              widget.sendingUid == null ? () => widget.onContact(p) : null,
          motion: controller,
          offset: () => _offsetOf(controller, i),
        ),
      ),
    ).framed(cardWidth, box.maxHeight, centered: centered);
  }
}

extension on Widget {
  Widget framed(double width, double height, {required bool centered}) => Align(
        alignment: centered ? Alignment.centerLeft : Alignment.topLeft,
        child: SizedBox(
          width: width,
          height: FindProfessorMetrics.cardHeight(height),
          child: this,
        ),
      );
}

/// Moldura do esqueleto, do vazio e do erro, no lugar da carta da frente.
/// [wide] ocupa também o espaço da que espia.
class FindProfessorDeckFrame extends StatelessWidget {
  const FindProfessorDeckFrame({
    super.key,
    required this.child,
    this.wide = false,
  });

  final Widget child;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, box) {
        final centered = FindProfessorMetrics.centered(box.maxWidth);
        return Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: FindProfessorMetrics.margin,
          ),
          child: Align(
            alignment: centered ? Alignment.center : Alignment.topLeft,
            child: SizedBox(
              width: wide && !centered
                  ? double.infinity
                  : FindProfessorMetrics.cardWidth(box.maxWidth),
              height: FindProfessorMetrics.cardHeight(box.maxHeight),
              child: child,
            ),
          ),
        );
      },
    );
  }
}
