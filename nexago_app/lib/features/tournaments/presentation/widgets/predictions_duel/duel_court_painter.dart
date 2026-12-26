import 'package:flutter/material.dart';

import 'duel_court_geometry.dart';
import 'duel_palette.dart';

/// A areia dos dois lados, a espessura embaixo e as linhas.
class DuelGroundPainter extends CustomPainter {
  const DuelGroundPainter({
    required this.geometry,
    required this.groundA,
    required this.groundB,
    required this.face,
  });

  static const double _overlap = 1;
  static const double _lineWidth = 2.5;
  static const Radius _faceCorner = Radius.circular(4);
  static const Color _shadow = Color(0xB3020203);
  static const double _shadowDrop = 18;
  static const double _shadowSigma = 15;

  final DuelCourtGeometry geometry;
  final Color groundA;
  final Color groundB;
  final Color face;

  @override
  void paint(Canvas canvas, Size size) {
    final court = geometry.courtHeight;
    _paintFace(canvas, court);
    // O lado B avança um ponto por baixo do A: assim não sobra fresta na divisa.
    canvas.drawPath(
      _band(geometry.netY - _overlap, court),
      Paint()..color = groundB,
    );
    canvas.drawPath(_band(0, geometry.netY), Paint()..color = groundA);
    _paintLines(canvas, court);
  }

  void _paintFace(Canvas canvas, double court) {
    final edge = geometry.edgeAt(court);
    final slab = RRect.fromLTRBAndCorners(
      edge,
      court,
      geometry.size.width - edge,
      geometry.size.height,
      bottomLeft: _faceCorner,
      bottomRight: _faceCorner,
    );
    canvas.drawRRect(
      slab.shift(const Offset(0, _shadowDrop)),
      Paint()
        ..color = _shadow
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, _shadowSigma),
    );
    canvas.drawRRect(slab, Paint()..color = face);
  }

  void _paintLines(Canvas canvas, double court) {
    final margin = geometry.lineMargin;
    canvas.drawPath(
      _band(margin, court - margin, inset: margin),
      Paint()
        ..color = DuelPalette.line
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = _lineWidth * geometry.widthScale,
    );
  }

  Path _band(double top, double bottom, {double inset = 0}) {
    final width = geometry.size.width;
    final left0 = geometry.edgeAt(top) + inset;
    final left1 = geometry.edgeAt(bottom) + inset;
    return Path()..addPolygon([
      Offset(left0, top),
      Offset(width - left0, top),
      Offset(width - left1, bottom),
      Offset(left1, bottom),
    ], true);
  }

  @override
  bool shouldRepaint(DuelGroundPainter old) =>
      old.geometry != geometry ||
      old.groundA != groundA ||
      old.groundB != groundB ||
      old.face != face;
}

/// A rede: postes, fita, malha e a corda de baixo.
class DuelNetPainter extends CustomPainter {
  const DuelNetPainter({required this.geometry, required this.tape});

  static const double _overhang = 5;
  static const double _post = 4;
  static const double _tape = 5;
  static const double _mesh = 21;
  static const double _rope = 2;
  static const double _meshStep = 7;
  static const double _meshStroke = 1.5;
  static const Color _postColor = Color(0xFF0B0B0C);
  static const Color _meshColor = Color(0x9E020203);
  static const Color _ropeColor = Color(0xB3F5F5F7);

  final DuelCourtGeometry geometry;
  final Color tape;

  @override
  void paint(Canvas canvas, Size size) {
    final k = geometry.netScale;
    final top = geometry.netY - geometry.netHeight;
    final left = geometry.edgeAt(geometry.netY) - _overhang * k;
    final right = geometry.size.width - left;
    final post = Paint()..color = _postColor;
    canvas
      ..drawRect(
        Rect.fromLTRB(left, top, left + _post * k, geometry.netY),
        post,
      )
      ..drawRect(
        Rect.fromLTRB(right - _post * k, top, right, geometry.netY),
        post,
      );

    final inner = Rect.fromLTRB(
      left + _post * k,
      top,
      right - _post * k,
      geometry.netY,
    );
    final meshTop = top + _tape * k;
    final meshBottom = meshTop + _mesh * k;
    _paintMesh(
      canvas,
      Rect.fromLTRB(inner.left, meshTop, inner.right, meshBottom),
    );
    canvas
      ..drawRect(
        Rect.fromLTRB(inner.left, top, inner.right, meshTop),
        Paint()..color = tape,
      )
      ..drawRect(
        Rect.fromLTWH(inner.left, meshBottom, inner.width, _rope * k),
        Paint()..color = _ropeColor,
      );
  }

  void _paintMesh(Canvas canvas, Rect mesh) {
    final k = geometry.netScale;
    if (k <= 0) return;
    final step = _meshStep * k;
    final stroke = _meshStroke * k;
    final cords = Path();
    for (var x = mesh.left; x < mesh.right; x += step) {
      cords.addRect(Rect.fromLTWH(x, mesh.top, stroke, mesh.height));
    }
    for (var y = mesh.top; y < mesh.bottom - stroke; y += step) {
      cords.addRect(Rect.fromLTWH(mesh.left, y, mesh.width, stroke));
    }
    canvas
      ..save()
      ..clipRect(mesh)
      ..drawPath(cords, Paint()..color = _meshColor)
      ..restore();
  }

  @override
  bool shouldRepaint(DuelNetPainter old) =>
      old.geometry != geometry || old.tape != tape;
}
