import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import 'agenda_pass_palette.dart';

const kAgendaPassRadius = 28.0;

/// Raio dos dois recortes do picote.
const _notchRadius = 9.0;

/// O papel do passe: cantos redondos, dois recortes na altura do picote, a
/// sombra que solta o passe do baralho e a linha tracejada.
class AgendaPassPaper extends StatelessWidget {
  const AgendaPassPaper({
    super.key,
    required this.palette,
    required this.stubHeight,
    required this.child,
  });

  final AgendaPassPalette palette;

  /// Do picote até o pé do passe.
  final double stubHeight;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return CustomPaint(
      painter: _PaperPainter(
        palette: palette,
        stubHeight: stubHeight,
        shadow: AppColors.black.withValues(alpha: isDark ? 0.5 : 0.2),
      ),
      child: child,
    );
  }
}

class _PaperPainter extends CustomPainter {
  const _PaperPainter({
    required this.palette,
    required this.stubHeight,
    required this.shadow,
  });

  static const _shadowOffset = Offset(5, 0);
  static const _shadowSigma = 5.0;
  static const _perforationInset = 14.0;

  final AgendaPassPalette palette;
  final double stubHeight;
  final Color shadow;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final outline = RRect.fromRectAndRadius(
      rect,
      const Radius.circular(kAgendaPassRadius),
    );
    final tearY = size.height - stubHeight - 1;
    final paper = Path.combine(
      PathOperation.difference,
      Path()..addRRect(outline),
      Path()
        ..addOval(
          Rect.fromCircle(center: Offset(0, tearY), radius: _notchRadius),
        )
        ..addOval(
          Rect.fromCircle(
            center: Offset(size.width, tearY),
            radius: _notchRadius,
          ),
        ),
    );

    canvas.drawPath(
      paper.shift(_shadowOffset),
      Paint()
        ..color = shadow
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, _shadowSigma),
    );
    canvas.drawPath(paper, Paint()..color = palette.background);
    final sheen = palette.sheen;
    if (sheen != null) {
      canvas.drawPath(paper, Paint()..shader = sheen.createShader(rect));
    }
    _paintBorder(canvas, paper, outline);
    _paintPerforation(canvas, size.width, tearY);
  }

  void _paintBorder(Canvas canvas, Path paper, RRect outline) {
    final side = palette.border?.top;
    if (side == null || side.width <= 0) return;
    canvas
      ..save()
      ..clipPath(paper);
    _drawDashed(
      canvas,
      Path()..addRRect(outline.deflate(side.width / 2)),
      Paint()
        ..color = side.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = side.width,
      dash: 4,
      gap: 3,
    );
    canvas.restore();
  }

  void _paintPerforation(Canvas canvas, double width, double y) {
    _drawDashed(
      canvas,
      Path()
        ..moveTo(_perforationInset, y)
        ..lineTo(width - _perforationInset, y),
      Paint()
        ..color = palette.perforation
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
      dash: 6,
      gap: 4,
    );
  }

  void _drawDashed(
    Canvas canvas,
    Path path,
    Paint paint, {
    required double dash,
    required double gap,
  }) {
    for (final metric in path.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += dash + gap) {
        final end = (at + dash).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(at, end), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_PaperPainter old) =>
      old.palette.background != palette.background ||
      old.palette.sheen != palette.sheen ||
      old.palette.border != palette.border ||
      old.palette.perforation != palette.perforation ||
      old.stubHeight != stubHeight ||
      old.shadow != shadow;
}
