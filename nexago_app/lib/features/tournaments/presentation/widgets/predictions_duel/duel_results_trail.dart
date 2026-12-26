import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../domain/predictions/duel/prediction_duel_view.dart';
import '../predictions_ranking/ranking_palette.dart';
import 'duel_palette.dart';

/// Um traço por jogo conferido, em ordem de jogo: alto e verde quando acertei.
/// Decorativo: o resumo em texto está sempre ao lado.
class DuelResultsTrail extends StatelessWidget {
  const DuelResultsTrail({super.key, required this.trail});

  static const double height = 24;

  final List<PredictionDuelVerdict> trail;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: const Size(double.infinity, height),
      painter: _TrailPainter(trail),
    ),
  );
}

class _TrailPainter extends CustomPainter {
  const _TrailPainter(this.trail);

  static const double _gap = 4;
  static const double _radius = 4;

  /// Com muitos jogos o vão encolhe junto com o traço.
  static const double _maxGapShare = 0.3;

  /// Com poucos jogos o traço não vira uma faixa.
  static const double _maxSlot = 40;

  final List<PredictionDuelVerdict> trail;

  @override
  void paint(Canvas canvas, Size size) {
    if (trail.isEmpty) return;
    final slot = math.min(_maxSlot, (size.width + _gap) / trail.length);
    final width = slot - math.min(_gap, slot * _maxGapShare);
    for (final (index, verdict) in trail.indexed) {
      final (color, height) = _markOf(verdict);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(slot * index, size.height - height, width, height),
          Radius.circular(math.min(_radius, math.min(width, height) / 2)),
        ),
        Paint()..color = color,
      );
    }
  }

  static (Color, double) _markOf(PredictionDuelVerdict verdict) =>
      switch (verdict) {
        PredictionDuelVerdict.hit => (
          RankingPalette.up,
          DuelResultsTrail.height,
        ),
        PredictionDuelVerdict.miss => (DuelPalette.missMark, 10),
        PredictionDuelVerdict.noPick => (DuelPalette.noPickMark, 4),
      };

  @override
  bool? hitTest(Offset position) => false;

  @override
  bool shouldRepaint(_TrailPainter old) => old.trail != trail;
}
