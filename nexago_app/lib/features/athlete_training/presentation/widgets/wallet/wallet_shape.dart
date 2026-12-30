import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'wallet_look.dart';

/// O lado do papel em que passa o picote.
enum WalletCut { top, bottom, left, right }

/// Um pedaço de ingresso: quinas redondas de um lado e, do outro, o picote,
/// com um recorte em cada ponta e furinhos no meio.
class WalletCutClipper extends CustomClipper<Path> {
  const WalletCutClipper(
    this.cut, {
    this.radius = WalletLook.radius,
    this.notch = WalletLook.notch,
  });

  final WalletCut cut;
  final double radius;
  final double notch;

  static const double _dot = 2.8;
  static const double _pitch = 14;

  @override
  Path getClip(Size size) {
    final isSide = cut == WalletCut.left || cut == WalletCut.right;
    final path = _bottomCut(isSide ? size.flipped : size);
    final Size(:width, :height) = size;
    return switch (cut) {
      WalletCut.bottom => path,
      WalletCut.top => path.transform(_matrix(1, 0, 0, -1, 0, height)),
      WalletCut.right => path.transform(_matrix(0, 1, 1, 0, 0, 0)),
      WalletCut.left => path.transform(_matrix(0, 1, -1, 0, width, 0)),
    };
  }

  /// O papel com o picote embaixo; os outros lados são este, virado.
  Path _bottomCut(Size size) {
    final Size(width: w, height: h) = size;
    final corner = Radius.circular(radius);
    final bite = Radius.circular(notch);
    final path = Path()
      ..moveTo(0, radius)
      ..arcToPoint(Offset(radius, 0), radius: corner)
      ..lineTo(w - radius, 0)
      ..arcToPoint(Offset(w, radius), radius: corner)
      ..lineTo(w, h - notch)
      ..arcToPoint(Offset(w - notch, h), radius: bite, clockwise: false);
    final room = w - 2 * (notch + _dot);
    final count = math.max(0, (room / _pitch).floor());
    final first = (w - (count - 1) * _pitch) / 2;
    for (var i = count - 1; i >= 0; i--) {
      final x = first + i * _pitch;
      path
        ..lineTo(x + _dot, h)
        ..arcToPoint(
          Offset(x - _dot, h),
          radius: const Radius.circular(_dot),
          clockwise: false,
        );
    }
    return path
      ..lineTo(notch, h)
      ..arcToPoint(Offset(0, h - notch), radius: bite, clockwise: false)
      ..close();
  }

  static Float64List _matrix(
    double a,
    double b,
    double c,
    double d,
    double x,
    double y,
  ) => Matrix4(a, b, 0, 0, c, d, 0, 0, 0, 0, 1, 0, x, y, 0, 1).storage;

  @override
  bool shouldReclip(WalletCutClipper old) =>
      old.cut != cut || old.radius != radius || old.notch != notch;
}

/// O contorno tracejado de quem ainda vai ser confirmado.
class WalletDashedEdge extends CustomPainter {
  const WalletDashedEdge({
    required this.color,
    this.radius = WalletLook.radius,
    this.stroke = 1.5,
  });

  final Color color;
  final double radius;
  final double stroke;

  static const double _dash = 5;
  static const double _gap = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final outline = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(stroke / 2),
          Radius.circular(radius),
        ),
      );
    canvas.drawPath(
      walletDashed(outline, _dash, _gap),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
  }

  @override
  bool shouldRepaint(WalletDashedEdge old) =>
      old.color != color || old.radius != radius || old.stroke != stroke;
}

Path walletDashed(Path source, double dash, double gap) {
  final out = Path();
  for (final metric in source.computeMetrics()) {
    for (var at = 0.0; at < metric.length; at += dash + gap) {
      out.addPath(metric.extractPath(at, at + dash), Offset.zero);
    }
  }
  return out;
}
