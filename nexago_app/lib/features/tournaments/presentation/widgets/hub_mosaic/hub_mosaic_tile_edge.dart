import 'package:flutter/material.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_palette.dart';

/// Borda de luz da peça, da doca e do menu: um fio de 1 px que, no escuro,
/// pega um pouco mais de luz em cima. Pinta por cima do conteúdo para a foto
/// também ter borda.
class HubMosaicTileEdge extends StatelessWidget {
  const HubMosaicTileEdge({
    super.key,
    required this.radius,
    required this.child,
  });

  final double radius;
  final Widget child;

  static const Color _topLight = Color(0x2EFFFFFF);
  static const Color _sideLight = Color(0x0FFFFFFF);

  @override
  Widget build(BuildContext context) {
    final palette = HubMosaicPalette.of(context);
    return CustomPaint(
      foregroundPainter: _EdgePainter(
        radius: radius,
        top: palette.isDark ? _topLight : palette.hairline,
        side: palette.isDark ? _sideLight : palette.hairline,
      ),
      child: child,
    );
  }
}

class _EdgePainter extends CustomPainter {
  const _EdgePainter({
    required this.radius,
    required this.top,
    required this.side,
  });

  final double radius;
  final Color top;
  final Color side;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        rect.deflate(0.5),
        Radius.circular((radius - 0.5).clamp(0, size.shortestSide / 2)),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, side],
          stops: [0, (radius / size.height).clamp(0.0, 1.0)],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_EdgePainter old) =>
      old.radius != radius || old.top != top || old.side != side;
}
