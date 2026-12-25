import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/ranking_movement.dart';

/// A variação da última etapa: ▲n verde, ▼n vermelho, traço para quem ficou
/// no lugar (ou estreou agora) e nada quando a etapa não é conhecida.
///
/// Só desenho: quem o usa põe [rankingStageChangeSpoken] no rótulo da linha.
class RankingMovementIndicator extends StatelessWidget {
  const RankingMovementIndicator({
    super.key,
    required this.change,
    this.showSteady = true,
  });

  final RankingStageChange change;

  /// Falso no palco e na barra da posição, onde o traço seria só ruído.
  final bool showSteady;

  static const _glyphSize = 10.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final movement = change.movement;
    if (movement == null || movement == 0) {
      final known = movement == 0 || change.debut;
      if (!known || !showSteady) return const SizedBox.shrink();
      return CustomPaint(
        key: const Key('ranking-movement-steady'),
        size: const Size.square(_glyphSize),
        painter: _GlyphPainter(_Glyph.dash, colors.onSurfaceMuted),
      );
    }
    final up = movement > 0;
    final color = up ? colors.win : colors.live;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CustomPaint(
          key: Key(up ? 'ranking-movement-up' : 'ranking-movement-down'),
          size: const Size.square(_glyphSize),
          painter: _GlyphPainter(up ? _Glyph.up : _Glyph.down, color),
        ),
        const SizedBox(width: 4),
        Text(
          '${movement.abs()}',
          maxLines: 1,
          softWrap: false,
          style: AppTypography.mono(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            color: color,
            height: 1.2,
          ),
        ),
      ],
    );
  }
}

enum _Glyph { up, down, dash }

/// Triângulo desenhado, e não o caractere ▲: a fonte da plataforma mudaria o
/// tamanho e a linha de base.
class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.glyph, this.color);

  final _Glyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final paint = Paint()..color = color;
    switch (glyph) {
      case _Glyph.up:
        canvas.drawPath(
          Path()
            ..moveTo(w * .5, h * .15)
            ..lineTo(w * .9, h * .85)
            ..lineTo(w * .1, h * .85)
            ..close(),
          paint,
        );
      case _Glyph.down:
        canvas.drawPath(
          Path()
            ..moveTo(w * .5, h * .85)
            ..lineTo(w * .1, h * .15)
            ..lineTo(w * .9, h * .15)
            ..close(),
          paint,
        );
      case _Glyph.dash:
        canvas.drawLine(
          Offset(w * .1, h * .5),
          Offset(w * .9, h * .5),
          paint
            ..strokeWidth = 2
            ..strokeCap = StrokeCap.round,
        );
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph || old.color != color;
}
