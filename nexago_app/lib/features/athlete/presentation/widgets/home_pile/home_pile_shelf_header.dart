import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'home_pile_shelf_controller.dart';
import 'home_pile_shelf_data.dart';
import 'home_pile_shelf_labels.dart';
import 'home_pile_shelf_metrics.dart';
import 'home_pile_shelf_parts.dart';
import 'home_pile_shelf_peek.dart';

/// A alça, a linha recolhida e a seta que gira.
class HomePileShelfHeader extends StatelessWidget {
  const HomePileShelfHeader({
    super.key,
    required this.controller,
    required this.content,
    required this.metrics,
    required this.inset,
  });

  final HomePileShelfController controller;
  final HomePileShelfContent content;
  final HomePileShelfMetrics metrics;
  final double inset;

  @override
  Widget build(BuildContext context) {
    final tones = HomePileShelfTones.of(context);
    return Stack(
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: metrics.peekHeight,
          child: HomePileShelfFade(
            controller: controller,
            whenOpen: false,
            child: Semantics(
              button: true,
              label:
                  'Abrir prateleira. ${homePileShelfPeekLine(content).spoken}',
              onTap: controller.open,
              excludeSemantics: true,
              child: GestureDetector(
                key: const Key('home-shelf-peek'),
                behavior: HitTestBehavior.opaque,
                onTap: controller.open,
                child: Padding(
                  padding: EdgeInsets.only(
                    top: HomePileShelfMetrics.peekTop,
                    left: inset,
                    right: inset + _arrowBox - 6,
                  ),
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: HomePileShelfPeek(content: content),
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          top: 7,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: Center(
              child: Container(
                width: 36,
                height: 5,
                decoration: BoxDecoration(
                  color: tones.ink.withValues(alpha: 0.34),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          top: HomePileShelfMetrics.chipsTop,
          right: inset - 12,
          child: _Arrow(controller: controller, color: tones.muted),
        ),
      ],
    );
  }
}

const double _arrowBox = 32;

class _Arrow extends StatelessWidget {
  const _Arrow({required this.controller, required this.color});

  final HomePileShelfController controller;
  final Color color;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: controller.isOpen,
    // Recolhida, a linha inteira já é o botão para o leitor de tela.
    builder: (context, isOpen, child) => ExcludeSemantics(
      excluding: !isOpen,
      child: Semantics(
        button: true,
        label: 'Fechar prateleira',
        onTap: controller.close,
        child: child,
      ),
    ),
    child: GestureDetector(
      key: const Key('home-shelf-toggle'),
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: controller.toggle,
      child: SizedBox.square(
        dimension: HomePileShelfMetrics.chipHeight,
        child: AnimatedBuilder(
          animation: controller.progress,
          builder: (context, child) => Transform.rotate(
            angle: controller.progress.value * math.pi,
            child: child,
          ),
          child: Icon(Icons.keyboard_arrow_up_rounded, size: 24, color: color),
        ),
      ),
    ),
  );
}

/// Troca a linha recolhida pelo conteúdo no meio do caminho; só o lado à
/// vista recebe toque e leitor de tela.
class HomePileShelfFade extends StatelessWidget {
  const HomePileShelfFade({
    super.key,
    required this.controller,
    required this.whenOpen,
    required this.child,
  });

  final HomePileShelfController controller;
  final bool whenOpen;
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<double>(
    valueListenable: controller.progress,
    builder: (context, progress, child) {
      final isActive = (progress > 0.5) == whenOpen;
      final opacity = whenOpen ? progress * 2 - 0.7 : 1 - progress * 2.4;
      return IgnorePointer(
        ignoring: !isActive,
        child: ExcludeSemantics(
          excluding: !isActive,
          child: Opacity(opacity: opacity.clamp(0.0, 1.0), child: child),
        ),
      );
    },
    child: child,
  );
}
