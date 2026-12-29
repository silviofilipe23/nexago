import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../agenda_review_island/agenda_review_look.dart';
import '../arena_review_pulso/pulso_look.dart' show PulsoMotion;
import 'agenda_pendency_stack.dart';

/// Margem lateral da pilha e da ilha.
const double kAgendaNextSideMargin = 16;

/// Quanto a coluna da Agenda precisa de altura para o passe ainda se ler. Em
/// tela mais baixa que isso, a tela rola.
class AgendaNextHeights {
  const AgendaNextHeights({
    required this.topInset,
    required this.peekHeight,
    required this.textScale,
    required this.hasPendencies,
  });

  factory AgendaNextHeights.of(
    BuildContext context, {
    required double peekHeight,
    required bool hasPendencies,
  }) => AgendaNextHeights(
    topInset: MediaQuery.paddingOf(context).top,
    peekHeight: peekHeight,
    textScale: MediaQuery.textScalerOf(
      context,
    ).scale(1).clamp(1.0, _maxTextScale),
    hasPendencies: hasPendencies,
  );

  /// Menor passe que ainda se lê, com a fonte no tamanho padrão. Cresce com a
  /// fonte, até [_maxTextScale].
  static const double _minPass = 200;
  static const double _maxTextScale = 1.5;

  /// Tudo o que cerca o passe na coluna (topo, pilha, indicadores, ações e
  /// respiros).
  static const double _chrome = 250;

  final double topInset;

  /// Folha fechada, espiando embaixo.
  final double peekHeight;
  final double textScale;
  final bool hasPendencies;

  /// [_chrome] já conta com a pilha; a ilha só pesa no que passa dela.
  double withIsland(double island) {
    final stack = hasPendencies ? kAgendaPendencyStackHeight : 0.0;
    return topInset +
        _chrome +
        math.max(0, stack + island - kAgendaPendencyStackHeight) +
        _minPass * textScale +
        peekHeight;
  }
}

/// O topo, a pilha, a ilha e o passe, na altura da tela ou na mínima.
class AgendaNextColumn extends StatelessWidget {
  const AgendaNextColumn({
    super.key,
    required this.screenHeight,
    required this.heights,
    required this.islandExtent,
    required this.header,
    required this.island,
    required this.pass,
  });

  final double screenHeight;
  final AgendaNextHeights heights;
  final double islandExtent;
  final Widget header;
  final Widget island;
  final Widget pass;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    // A ilha e a altura mínima da coluna mudam juntas: em tela baixa, uma sem
    // a outra espremeria o passe no caminho.
    tween: Tween(end: islandExtent),
    duration: PulsoMotion.of(context, AgendaReviewLook.morph),
    curve: PulsoMotion.ease,
    builder: (context, islandHeight, _) => SizedBox(
      height: math.max(screenHeight, heights.withIsland(islandHeight)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: heights.topInset + 6),
          header,
          const SizedBox(height: 6),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: kAgendaNextSideMargin),
            child: AgendaPendencyStack(),
          ),
          Container(
            height: islandHeight,
            padding: const EdgeInsets.symmetric(
              horizontal: kAgendaNextSideMargin,
            ),
            child: island,
          ),
          const SizedBox(height: 6),
          Expanded(child: pass),
          SizedBox(height: heights.peekHeight + 12),
        ],
      ),
    ),
  );
}
