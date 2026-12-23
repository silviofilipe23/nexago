import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'podium_stage_metrics.dart';

/// Um bloco com volume: tampo em trapézio, sombra de quem está em cima, face
/// em gradiente e o recorte que aponta para o painel.
///
/// [lit] mistura as cores apagadas (0) com as acesas (1).
class PodiumBlockPainter extends CustomPainter {
  const PodiumBlockPainter({
    required this.face,
    required this.faceLit,
    required this.top,
    required this.topLit,
    required this.edge,
    required this.contactShadow,
    required this.contactWidths,
    required this.bevelLeft,
    required this.bevelRight,
    this.contactScale = 1,
    this.lit = 0,
    this.notch,
  });

  static const double _contactTop = 7;
  static const double _contactHeight = 8;
  static const double _contactSigma = 3;

  final (Color, Color) face;
  final (Color, Color) faceLit;
  final Color top;
  final Color topLit;
  final Color edge;
  final Color contactShadow;

  /// Centro (fração da largura) e largura de cada grupo apoiado no tampo.
  final List<(double, double)> contactWidths;
  final double contactScale;
  final double bevelLeft;
  final double bevelRight;
  final double lit;

  /// Cor do que vem embaixo; nulo = sem recorte.
  final Color? notch;

  @override
  void paint(Canvas canvas, Size size) {
    const lid = PodiumStageMetrics.lidHeight;
    final faceRect = Rect.fromLTRB(0, lid, size.width, size.height);

    canvas.drawRect(
      faceRect,
      Paint()
        ..shader = ui.Gradient.linear(faceRect.topLeft, faceRect.bottomLeft, [
          Color.lerp(face.$1, faceLit.$1, lit)!,
          Color.lerp(face.$2, faceLit.$2, lit)!,
        ]),
    );

    final lidPath = Path()
      ..moveTo(bevelLeft, 0)
      ..lineTo(size.width - bevelRight, 0)
      ..lineTo(size.width, lid)
      ..lineTo(0, lid)
      ..close();
    canvas.drawPath(lidPath, Paint()..color = Color.lerp(top, topLit, lit)!);
    _paintContact(canvas, size, lidPath);
    canvas.drawRect(
      Rect.fromLTWH(0, lid, size.width, 1),
      Paint()..color = edge,
    );

    final notch = this.notch;
    if (notch != null && lit > 0) {
      paintPodiumNotch(canvas, size, notch.withValues(alpha: notch.a * lit));
    }
  }

  void _paintContact(Canvas canvas, Size size, Path lidPath) {
    if (contactWidths.isEmpty) return;
    final paint = Paint()
      ..color = contactShadow
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, _contactSigma);
    canvas
      ..save()
      ..clipPath(lidPath);
    for (final (center, width) in contactWidths) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(
              center * size.width,
              _contactTop + _contactHeight / 2,
            ),
            width: width * contactScale,
            height: _contactHeight,
          ),
          const Radius.circular(_contactHeight / 2),
        ),
        paint,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(PodiumBlockPainter old) =>
      old.lit != lit ||
      old.face != face ||
      old.faceLit != faceLit ||
      old.top != top ||
      old.topLit != topLit ||
      old.edge != edge ||
      old.contactShadow != contactShadow ||
      old.contactScale != contactScale ||
      old.contactWidths.length != contactWidths.length ||
      old.contactWidths.indexed.any((e) => e.$2 != contactWidths[e.$1]) ||
      old.bevelLeft != bevelLeft ||
      old.bevelRight != bevelRight ||
      old.notch != notch;
}

/// Triângulo no meio da base, na cor do que vem embaixo.
void paintPodiumNotch(Canvas canvas, Size size, Color color) {
  const halfWidth = PodiumStageMetrics.notchWidth / 2;
  final center = size.width / 2;
  canvas.drawPath(
    Path()
      ..moveTo(center, size.height - PodiumStageMetrics.notchHeight)
      ..lineTo(center + halfWidth, size.height)
      ..lineTo(center - halfWidth, size.height)
      ..close(),
    Paint()..color = color,
  );
}
