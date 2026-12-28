import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_motion.dart';
import 'club_session_metrics.dart';
import 'club_session_palette.dart';

/// De onde vem a luz da folha: laranja com vaga para entrar, verde quando você
/// está na lista, as cores das fichas quando lotou, nenhuma quando encerrou.
enum ClubSessionGlow { join, inList, full, none }

/// A folha que sobe sobre a capa, com cantos grandes, fio de luz e luz ambiente.
class ClubSessionSheetSurface extends StatelessWidget {
  const ClubSessionSheetSurface({
    super.key,
    required this.glow,
    required this.child,
  });

  static const _corners = BorderRadius.vertical(
    top: Radius.circular(ClubSessionMetrics.sheetCorner),
  );
  static const double _glowHeight = 220;

  final ClubSessionGlow glow;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = ClubSessionPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.sheetBottom,
        borderRadius: _corners,
        boxShadow: [
          BoxShadow(
            color: palette.sheetShadow,
            offset: const Offset(0, -8),
            blurRadius: 26,
            spreadRadius: -6,
          ),
        ],
      ),
      child: CustomPaint(
        painter: ClubSessionSheetPainter(
          top: palette.sheetTop,
          bottom: palette.sheetBottom,
          edge: palette.sheetEdge,
        ),
        child: Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: _glowHeight,
              child: IgnorePointer(
                child: ClipRRect(
                  borderRadius: _corners,
                  child: AnimatedSwitcher(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : AppMotion.slow,
                    layoutBuilder: (current, previous) => Stack(
                      fit: StackFit.expand,
                      children: [...previous, ?current],
                    ),
                    child: RepaintBoundary(
                      key: ValueKey(glow),
                      child: CustomPaint(
                        painter: _GlowPainter(_lightsOf(glow, palette)),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            child,
          ],
        ),
      ),
    );
  }

  static List<_Light> _lightsOf(
    ClubSessionGlow glow,
    ClubSessionPalette palette,
  ) {
    const radii = Size(330, 170);
    return switch (glow) {
      ClubSessionGlow.none => const [],
      ClubSessionGlow.join => [_Light(palette.glowJoin, 0.78, radii)],
      ClubSessionGlow.inList => [_Light(palette.glowIn, 0.78, radii)],
      ClubSessionGlow.full => [
          for (final (i, x) in const [0.08, 0.5, 0.94].indexed)
            _Light(palette.glowFull[i], x, const Size(210, 150)),
        ],
    };
  }
}

@immutable
class _Light {
  const _Light(this.color, this.x, this.radii);

  final Color color;

  /// Posição na largura, de 0 a 1.
  final double x;
  final Size radii;

  @override
  bool operator ==(Object other) =>
      other is _Light &&
      other.color == color &&
      other.x == x &&
      other.radii == radii;

  @override
  int get hashCode => Object.hash(color, x, radii);
}

class _GlowPainter extends CustomPainter {
  const _GlowPainter(this.lights);

  final List<_Light> lights;

  @override
  void paint(Canvas canvas, Size size) {
    for (final light in lights) {
      final (:width, :height) = (
        width: light.radii.width,
        height: light.radii.height,
      );
      canvas.save();
      canvas.translate(light.x * size.width, 0);
      canvas.scale(1, height / width);
      canvas.drawCircle(
        Offset.zero,
        width,
        Paint()
          ..shader = ui.Gradient.radial(
            Offset.zero,
            width,
            [
              light.color,
              light.color.withValues(alpha: light.color.a * 0.27),
              light.color.withValues(alpha: 0),
            ],
            const [0, 0.6, 1],
          ),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_GlowPainter old) {
    if (old.lights.length != lights.length) return true;
    for (var i = 0; i < lights.length; i++) {
      if (old.lights[i] != lights[i]) return true;
    }
    return false;
  }
}

/// O degradê vale só para o alto da folha, qualquer que seja a altura dela.
class ClubSessionSheetPainter extends CustomPainter {
  const ClubSessionSheetPainter({
    required this.top,
    required this.bottom,
    required this.edge,
    this.fadeHeight = 480,
  });

  final Color top;
  final Color bottom;
  final Color edge;
  final double fadeHeight;

  @override
  void paint(Canvas canvas, Size size) {
    const corner = Radius.circular(ClubSessionMetrics.sheetCorner);
    final shape = RRect.fromRectAndCorners(
      Offset.zero & size,
      topLeft: corner,
      topRight: corner,
    );
    canvas.drawRRect(
      shape,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, fadeHeight),
          [top, bottom],
        ),
    );
    canvas.drawRRect(
      shape.deflate(0.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = ui.Gradient.linear(
          Offset.zero,
          const Offset(0, ClubSessionMetrics.sheetCorner),
          [edge, edge.withValues(alpha: 0)],
        ),
    );
  }

  @override
  bool shouldRepaint(ClubSessionSheetPainter old) =>
      old.top != top ||
      old.bottom != bottom ||
      old.edge != edge ||
      old.fadeHeight != fadeHeight;
}
