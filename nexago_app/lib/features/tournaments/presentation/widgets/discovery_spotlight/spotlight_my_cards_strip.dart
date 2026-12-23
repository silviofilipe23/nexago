import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_spacing.dart';
import '../../../domain/discovery_spotlight_models.dart';
import 'spotlight_my_card.dart';

/// Faixa horizontal de "Seus torneios": dois cards à vista, o resto rola.
class SpotlightMyCardsStrip extends StatelessWidget {
  const SpotlightMyCardsStrip({
    super.key,
    required this.cards,
    required this.onOpen,
  });

  static const double _gap = 12;
  static const double _baseHeight = 220;

  /// Abaixo disto (em 1x) "Inscrições abertas" não cabe no selo; o segundo card
  /// então aparece cortado e convida a rolar.
  static const double _minWidth = 160;
  static const double _maxWidth = 220;

  /// Altura somada dos textos do card em 1x: o card cresce com o texto.
  static const double _textHeight = 96;

  final List<SpotlightMyCard> cards;
  final ValueChanged<SpotlightMyCard> onOpen;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    // Mede num tamanho de corpo: o scaler do app tem piso em pontos.
    final textScale = math.max(1.0, scaler.scale(14) / 14);
    final extra = (textScale - 1) * _textHeight;
    final minWidth = _minWidth * textScale;
    final height = _baseHeight + extra;

    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxWidth - AppSpacing.screenH * 2;
        final double width = cards.length == 1
            ? available
            : ((available - _gap) / 2).clamp(
                minWidth,
                math.max<double>(minWidth, _maxWidth),
              );
        return SizedBox(
          height: height,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
            itemCount: cards.length,
            separatorBuilder: (_, __) => const SizedBox(width: _gap),
            itemBuilder: (context, index) {
              final card = cards[index];
              return SpotlightMyCardTile(
                key: ValueKey('spotlight-mine-${card.id}'),
                card: card,
                width: width,
                height: height,
                onTap: () => onOpen(card),
              );
            },
          ),
        );
      },
    );
  }
}
