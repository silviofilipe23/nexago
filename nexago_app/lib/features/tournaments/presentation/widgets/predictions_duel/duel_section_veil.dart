import 'package:flutter/material.dart';

import '../predictions_ranking/ranking_palette.dart';

/// Escurece a foto da tela atrás do palco. Por cima do véu que a foto já tem,
/// deixa o alto (barra, título e legenda) e o pé legíveis com qualquer foto.
class DuelSectionVeil extends StatelessWidget {
  const DuelSectionVeil({super.key, required this.fadeTop});

  static const List<double> _stops = [0, 0.05, 0.24, 0.57, 0.82];
  static const List<double> _alphas = [0.60, 0.60, 0.34, 0.34, 1];

  /// No Focus a mesma foto continua acima da seção: o escuro nasce suave, sem
  /// uma linha reta no meio dela.
  final bool fadeTop;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: _stops,
        colors: [
          for (final (index, alpha) in _alphas.indexed)
            RankingPalette.ground.withValues(
              alpha: index == 0 && fadeTop ? 0 : alpha,
            ),
        ],
      ),
    ),
  );
}
