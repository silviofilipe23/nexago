import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';

/// Quanto o segundo e o terceiro passe aparecem à direita do da frente.
const _firstPeek = 13.0;
const _secondPeek = 11.0;

/// Baralho dirigido pelo dedo: um [PageView] transparente recebe o gesto e a
/// página dele posiciona os passes de baixo. O da frente sai girando para a
/// esquerda e os de trás sobem um lugar.
class AgendaPassDeckStage extends StatelessWidget {
  const AgendaPassDeckStage({
    super.key,
    required this.controller,
    required this.cards,
    required this.current,
    required this.onPageChanged,
    required this.onTapCard,
    this.sideInset = 16,
  });

  static const _shrinkPerStep = 0.055;
  static const _exitTurn = 5 * math.pi / 180;

  /// O passe corre um pouco mais que o dedo, para sair da tela por inteiro.
  static const _exitRun = 1.13;

  final PageController controller;
  final List<Widget> cards;

  /// Passe da frente fora do gesto: só ele fala com o leitor de tela.
  final int current;
  final ValueChanged<int> onPageChanged;
  final ValueChanged<int> onTapCard;
  final double sideInset;

  double get _peekRoom => cards.length > 1 ? _firstPeek + _secondPeek : 0;

  @override
  Widget build(BuildContext context) {
    final cardInsets = EdgeInsets.only(
      left: sideInset,
      right: sideInset + _peekRoom,
    );
    return LayoutBuilder(
      builder: (context, constraints) => Stack(
        clipBehavior: Clip.none,
        fit: StackFit.expand,
        children: [
          AnimatedBuilder(
            animation: controller,
            builder: (context, _) => Stack(
              clipBehavior: Clip.none,
              fit: StackFit.expand,
              children: _layers(context, constraints.maxWidth, cardInsets),
            ),
          ),
          PageView.builder(
            controller: controller,
            itemCount: cards.length,
            onPageChanged: onPageChanged,
            itemBuilder: (context, index) => Padding(
              padding: cardInsets,
              // Quem lê a tela usa o próprio passe, embaixo.
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTap: () => onTapCard(index),
              ),
            ),
          ),
        ],
      ),
    );
  }

  double get _page {
    if (controller.positions.length != 1 ||
        !controller.position.haveDimensions) {
      return current.toDouble();
    }
    return controller.page ?? current.toDouble();
  }

  /// De trás para a frente. Só entram os que aparecem: o que está saindo, o
  /// da frente e os dois seguintes.
  List<Widget> _layers(BuildContext context, double width, EdgeInsets insets) {
    final page = _page;
    final veil = context.themeColors.canvas;
    final still = MediaQuery.disableAnimationsOf(context);
    return [
      for (var i = cards.length - 1; i >= 0; i--)
        if (i - page > -1 && i - page < 3)
          Padding(
            key: ValueKey('agenda-pass-layer-$i'),
            padding: insets,
            child: _placed(
              cards[i],
              offset: i - page,
              width: width,
              veil: veil,
              isFront: i == current,
              still: still,
            ),
          ),
    ];
  }

  Widget _placed(
    Widget card, {
    required double offset,
    required double width,
    required Color veil,
    required bool isFront,
    required bool still,
  }) {
    final near = math.min(offset, 1.0);
    final far = (offset - 1).clamp(0.0, 1.0);
    final leaving = offset < 0;
    final transform = leaving
        ? (Matrix4.translationValues(offset * width * _exitRun, 0, 0)
            ..rotateZ(still ? 0 : offset * _exitTurn))
        : (Matrix4.translationValues(
            _firstPeek * near + _secondPeek * far,
            0,
            0,
          )..scaleByDouble(
            1 - _shrinkPerStep * (near + far),
            1 - _shrinkPerStep * (near + far),
            1,
            1,
          ));
    final shade = leaving ? 0.0 : 0.06 * near + 0.2 * far;
    return Transform(
      transform: transform,
      alignment: Alignment.centerRight,
      child: ExcludeSemantics(
        excluding: !isFront,
        child: ColorFiltered(
          colorFilter: ColorFilter.mode(
            veil.withValues(alpha: shade),
            BlendMode.srcATop,
          ),
          child: card,
        ),
      ),
    );
  }
}
