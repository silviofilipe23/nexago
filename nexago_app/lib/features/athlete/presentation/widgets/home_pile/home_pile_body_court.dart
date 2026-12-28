import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/sports/sport_catalog.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_typography.dart';

/// Um lugar na quadra: o atleta, um parceiro ou a vaga aberta.
@immutable
class HomePileCourtSpot {
  const HomePileCourtSpot.viewer(this.initials)
    : isViewer = true,
      isOpen = false;

  /// Sem iniciais conhecidas, desenha uma pessoa.
  const HomePileCourtSpot.player([this.initials = ''])
    : isViewer = false,
      isOpen = false;

  const HomePileCourtSpot.open()
    : initials = '',
      isViewer = false,
      isOpen = true;

  final String initials;
  final bool isViewer;
  final bool isOpen;

  @override
  bool operator ==(Object other) =>
      other is HomePileCourtSpot &&
      other.initials == initials &&
      other.isViewer == isViewer &&
      other.isOpen == isOpen;

  @override
  int get hashCode => Object.hash(initials, isViewer, isOpen);
}

/// Esportes do catálogo jogados sem rede: a quadra fica só com a linha.
const _netlessSports = {'FUTEBOL', 'BASQUETE', 'CORRIDA'};

bool homePileCourtHasNet(String? sport) =>
    !_netlessSports.contains(SportCatalog.profileCodeOf(sport));

/// A quadra em perspectiva com quem joga: perto o atleta e o parceiro, do
/// outro lado da rede os outros dois. Decorativa; os números vão no texto.
class HomePileCourt extends StatelessWidget {
  const HomePileCourt({
    super.key,
    required this.spots,
    required this.lineColor,
    required this.playerColor,
    required this.viewerColor,
    this.hasNet = true,
  });

  /// Até quatro, na ordem: perto à esquerda e à direita, longe à esquerda e à
  /// direita. Vazia, só a quadra.
  final List<HomePileCourtSpot> spots;
  final Color lineColor;
  final Color playerColor;
  final Color viewerColor;
  final bool hasNet;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size.infinite,
      painter: HomePileCourtPainter(
        spots: spots,
        lineColor: lineColor,
        playerColor: playerColor,
        viewerColor: viewerColor,
        hasNet: hasNet,
      ),
    ),
  );
}

class HomePileCourtPainter extends CustomPainter {
  const HomePileCourtPainter({
    required this.spots,
    required this.lineColor,
    required this.playerColor,
    required this.viewerColor,
    required this.hasNet,
  });

  final List<HomePileCourtSpot> spots;
  final Color lineColor;
  final Color playerColor;
  final Color viewerColor;
  final bool hasNet;

  /// O desenho aprovado, em 326 × 104; aqui só escala.
  static const Size drawn = Size(326, 104);

  // (centro, raio) de cada lugar, na ordem de [spots].
  static const _near = [(Offset(96, 69.65), 17.0), (Offset(226, 69.65), 17.0)];
  static const _far = [(Offset(125, 20.1), 12.5), (Offset(203, 20.1), 12.5)];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final scale = math.min(
      size.width / drawn.width,
      size.height / drawn.height,
    );
    canvas
      ..save()
      ..translate(
        (size.width - drawn.width * scale) / 2,
        (size.height - drawn.height * scale) / 2,
      )
      ..scale(scale);
    _paintFloor(canvas);
    for (final (index, place) in _far.indexed) {
      _paintSpot(canvas, spots.elementAtOrNull(index + 2), place.$1, place.$2);
    }
    // A rede passa na frente de quem está do outro lado.
    if (hasNet) {
      _paintNet(canvas);
    }
    for (final (index, place) in _near.indexed) {
      _paintSpot(canvas, spots.elementAtOrNull(index), place.$1, place.$2);
    }
    canvas.restore();
  }

  /// Linha escura é papel claro: ali a sombra pesa mais.
  double get _shadowOpacity =>
      ThemeData.estimateBrightnessForColor(lineColor) == Brightness.dark
      ? 0.16
      : 0.4;

  Paint _line(double opacity, double width) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = lineColor.withValues(alpha: opacity);

  Paint _fill(double opacity) =>
      Paint()..color = lineColor.withValues(alpha: opacity);

  void _paintFloor(Canvas canvas) {
    final floor = Path()
      ..moveTo(82, 12)
      ..lineTo(244, 12)
      ..lineTo(310, 98)
      ..lineTo(16, 98)
      ..close();
    canvas
      ..drawPath(floor, _fill(0.06))
      ..drawPath(floor, _line(0.42, 1.6))
      ..drawLine(const Offset(56, 48), const Offset(270, 48), _line(0.3, 1.4));
  }

  void _paintNet(Canvas canvas) {
    const band = Rect.fromLTRB(54, 24, 272, 35);
    final mesh = Path()
      ..moveTo(band.left, band.bottom)
      ..lineTo(band.right, band.bottom);
    for (var x = band.left + 10; x < band.right; x += 10) {
      mesh
        ..moveTo(x, band.top)
        ..lineTo(x, band.bottom);
    }
    final frame = Path()
      ..moveTo(band.left, 46)
      ..lineTo(band.left, band.top)
      ..lineTo(band.right, band.top)
      ..lineTo(band.right, 46);
    canvas
      ..drawRect(band, _fill(0.12))
      ..drawPath(mesh, _line(0.28, 1))
      ..drawPath(frame, _line(0.75, 2));
  }

  void _paintSpot(
    Canvas canvas,
    HomePileCourtSpot? spot,
    Offset center,
    double radius,
  ) {
    if (spot == null) return;
    if (spot.isOpen) {
      _paintOpenSpot(canvas, center, radius);
      return;
    }
    final color = spot.isViewer ? viewerColor : playerColor;
    final ink = ThemeData.estimateBrightnessForColor(color) == Brightness.dark
        ? AppColors.white
        : const Color(0xFF08150F);
    canvas
      ..drawOval(
        Rect.fromCenter(
          center: center.translate(0, radius * 1.17),
          width: radius * 2.3,
          height: radius * 0.84,
        ),
        Paint()..color = AppColors.black.withValues(alpha: _shadowOpacity),
      )
      ..drawCircle(center, radius, Paint()..color = color);
    if (spot.initials.isEmpty) {
      _paintPerson(canvas, center, radius, ink);
    } else {
      _paintInitials(canvas, spot.initials, center, radius, ink);
    }
  }

  void _paintPerson(Canvas canvas, Offset center, double radius, Color ink) {
    final paint = Paint()..color = ink;
    canvas
      ..drawCircle(center.translate(0, -radius * 0.24), radius * 0.3, paint)
      ..drawArc(
        Rect.fromCenter(
          center: center.translate(0, radius * 0.58),
          width: radius * 1.12,
          height: radius * 0.92,
        ),
        math.pi,
        math.pi,
        true,
        paint,
      );
  }

  void _paintInitials(
    Canvas canvas,
    String initials,
    Offset center,
    double radius,
    Color ink,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: initials,
        style: AppTypography.soraRegular(
          fontSize: radius * 0.74,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
          color: ink,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    painter
      ..paint(canvas, center - Offset(painter.width / 2, painter.height / 2))
      ..dispose();
  }

  /// Vaga: círculo tracejado com um "+".
  void _paintOpenSpot(Canvas canvas, Offset center, double radius) {
    final bounds = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(center, radius, _fill(0.05));
    const dashes = 14;
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(
        bounds,
        i * 2 * math.pi / dashes,
        math.pi / dashes,
        false,
        _line(0.6, 1.6),
      );
    }
    final arm = radius * 0.35;
    final plus = _line(0.8, 1.8);
    canvas
      ..drawLine(center.translate(-arm, 0), center.translate(arm, 0), plus)
      ..drawLine(center.translate(0, -arm), center.translate(0, arm), plus);
  }

  @override
  bool shouldRepaint(HomePileCourtPainter old) =>
      old.lineColor != lineColor ||
      old.playerColor != playerColor ||
      old.viewerColor != viewerColor ||
      old.hasNet != hasNet ||
      !_sameSpots(old.spots);

  bool _sameSpots(List<HomePileCourtSpot> other) {
    if (other.length != spots.length) return false;
    for (final (index, spot) in spots.indexed) {
      if (spot != other[index]) return false;
    }
    return true;
  }
}
