import 'package:flutter/widgets.dart';

import '../predictions_ranking/ranking_metrics.dart';
import '../predictions_ranking/ranking_palette.dart';
import 'duel_results_geometry.dart';

RRect _sheetShape(Size size, double top) => RRect.fromLTRBAndCorners(
  0,
  top,
  size.width,
  size.height,
  topLeft: const Radius.circular(RankingMetrics.sheetCorner),
  topRight: const Radius.circular(RankingMetrics.sheetCorner),
);

/// Recorta a rolagem no contorno da folha. O recorte vale para o toque: acima
/// da folha o dedo chega ao palco.
class DuelResultsClipper extends CustomClipper<RRect> {
  const DuelResultsClipper({required Listenable scroll, required this.top})
    : super(reclip: scroll);

  final ValueGetter<double> top;

  @override
  RRect getClip(Size size) => _sheetShape(size, top());

  /// O leitor de tela também precisa alcançar o palco.
  @override
  Rect getApproximateClipRect(Size size) => getClip(size).outerRect;

  @override
  bool shouldReclip(DuelResultsClipper oldClipper) => true;
}

/// O véu sobre o palco, que escurece com a abertura, e o fio de luz no alto da
/// folha.
class DuelResultsBackdrop extends CustomPainter {
  const DuelResultsBackdrop({
    required Listenable scroll,
    required this.offset,
    required this.geometry,
  }) : super(repaint: scroll);

  static const double _maxVeil = 0.6;
  static const Color _edge = Color(0x14FFFFFF);

  /// O véu nasce suave: no Modo Focus a foto continua acima da seção, e um véu
  /// de borda reta faria um degrau.
  static const double _fade = 40;

  final ValueGetter<double> offset;
  final DuelResultsGeometry geometry;

  @override
  void paint(Canvas canvas, Size size) {
    final offset = this.offset();
    final veil = geometry.progressAt(offset) * _maxVeil;
    if (veil > 0) {
      final color = RankingPalette.ground.withValues(alpha: veil);
      canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color.withValues(alpha: 0), color],
          ).createShader(Rect.fromLTWH(0, 0, size.width, _fade)),
      );
    }
    canvas.drawRRect(
      _sheetShape(size, geometry.sheetTopAt(offset) - 1),
      Paint()..color = _edge,
    );
  }

  @override
  bool? hitTest(Offset position) => false;

  @override
  bool shouldRepaint(DuelResultsBackdrop old) => true;
}
