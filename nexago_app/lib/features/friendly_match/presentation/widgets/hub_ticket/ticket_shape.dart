import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import 'ticket_metrics.dart';
import 'ticket_palette.dart';

const _corner = Radius.circular(TicketMetrics.radius);
const _notch = Radius.circular(TicketMetrics.notch);

/// Canhoto: cantos redondos em cima e um quarto de recorte em cada canto de
/// baixo. Com o [ticketBodyPath] logo abaixo, os quartos viram os
/// semicírculos do picote.
Path ticketStubPath(Size size) {
  const r = TicketMetrics.radius;
  const n = TicketMetrics.notch;
  final Size(width: w, height: h) = size;
  return Path()
    ..moveTo(0, r)
    ..arcToPoint(const Offset(r, 0), radius: _corner)
    ..lineTo(w - r, 0)
    ..arcToPoint(Offset(w, r), radius: _corner)
    ..lineTo(w, h - n)
    ..arcToPoint(Offset(w - n, h), radius: _notch, clockwise: false)
    ..lineTo(n, h)
    ..arcToPoint(Offset(0, h - n), radius: _notch, clockwise: false)
    ..close();
}

/// Corpo: os outros dois quartos do recorte em cima, cantos redondos embaixo.
Path ticketBodyPath(Size size) {
  const r = TicketMetrics.radius;
  const n = TicketMetrics.notch;
  final Size(width: w, height: h) = size;
  return Path()
    ..moveTo(n, 0)
    ..lineTo(w - n, 0)
    ..arcToPoint(Offset(w, n), radius: _notch, clockwise: false)
    ..lineTo(w, h - r)
    ..arcToPoint(Offset(w - r, h), radius: _corner)
    ..lineTo(r, h)
    ..arcToPoint(Offset(0, h - r), radius: _corner)
    ..lineTo(0, n)
    ..arcToPoint(const Offset(n, 0), radius: _notch, clockwise: false)
    ..close();
}

/// Fio de luz de 1 px por dentro da borda de cima de [path].
void paintTopEdge(Canvas canvas, Path path, Color color) {
  if (color.a == 0) return;
  canvas.drawPath(
    Path.combine(
      PathOperation.difference,
      path,
      path.shift(const Offset(0, 1)),
    ),
    Paint()..color = color,
  );
}

/// Linha tracejada do picote, de [from] a [to] (reta na vertical ou na
/// horizontal).
void paintPerforation(
  Canvas canvas,
  Offset from,
  Offset to,
  Color color, {
  double width = 1,
}) {
  const dash = 5.0;
  const step = 11.0;
  final length = (to - from).distance;
  if (length <= 0) return;
  final direction = (to - from) / length;
  final paint = Paint()
    ..color = color
    ..strokeWidth = width;
  for (var at = 0.0; at + dash <= length; at += step) {
    canvas.drawLine(
        from + direction * at, from + direction * (at + dash), paint);
  }
}

/// Contorno de 1 px de [path].
void paintHairline(Canvas canvas, Path path, Color color) => canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke,
    );

/// Papel do canhoto, com a luz do tom no canto superior direito.
class TicketStubPaper extends StatelessWidget {
  const TicketStubPaper({
    super.key,
    required this.glow,
    required this.child,
    this.glowWidth = 250,
    this.padding = const EdgeInsets.fromLTRB(
      TicketMetrics.side,
      15,
      TicketMetrics.side,
      16,
    ),
  });

  final Color glow;
  final double glowWidth;
  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: glow),
      duration: TicketMotion.of(context, TicketMotion.glowTime),
      builder: (context, glow, child) => CustomPaint(
        painter: _StubPainter(
          paper: colors.ticketStub,
          glow: glow ?? TicketGlow.none,
          glowWidth: glowWidth,
          edge: colors.ticketEdge,
          hairline: colors.ticketHairline,
        ),
        child: child,
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

class _StubPainter extends CustomPainter {
  const _StubPainter({
    required this.paper,
    required this.glow,
    required this.glowWidth,
    required this.edge,
    required this.hairline,
  });

  static const double _glowHeight = 150;

  final List<Color> paper;
  final Color glow;
  final double glowWidth;
  final Color edge;
  final Color hairline;

  @override
  void paint(Canvas canvas, Size size) {
    final path = ticketStubPath(size);
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: paper,
        ).createShader(Offset.zero & size),
    );
    if (glow.a > 0) _paintGlow(canvas, size, path);
    paintHairline(canvas, path, hairline);
    paintTopEdge(canvas, path, edge);
  }

  /// Elipse: um círculo esticado na horizontal a partir do canto.
  void _paintGlow(Canvas canvas, Size size, Path path) {
    canvas
      ..save()
      ..clipPath(path)
      ..translate(size.width, 0)
      ..scale(glowWidth / _glowHeight, 1);
    final circle = Rect.fromCircle(center: Offset.zero, radius: _glowHeight);
    canvas
      ..drawRect(
        circle,
        Paint()
          ..shader = RadialGradient(
            colors: [glow, glow.withValues(alpha: 0)],
          ).createShader(circle),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_StubPainter old) =>
      old.glow != glow ||
      old.edge != edge ||
      old.hairline != hairline ||
      old.glowWidth != glowWidth ||
      old.paper.first != paper.first;
}

/// Papel do corpo, com a linha tracejada na emenda com o canhoto.
class TicketBodyPaper extends StatelessWidget {
  const TicketBodyPaper({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(TicketMetrics.side),
  });

  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return CustomPaint(
      painter: _BodyPainter(
        paper: colors.ticketBody,
        dash: colors.ticketDash,
        hairline: colors.isDark ? null : colors.ticketHairline,
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

class _BodyPainter extends CustomPainter {
  const _BodyPainter({
    required this.paper,
    required this.dash,
    required this.hairline,
  });

  /// O tracejado para antes dos recortes.
  static const double _dashInset = 16;

  /// Meio px para dentro: a linha de 1 px cai inteira no corpo.
  static const double _dashDrop = 0.5;

  final Color paper;
  final Color dash;
  final Color? hairline;

  @override
  void paint(Canvas canvas, Size size) {
    final path = ticketBodyPath(size);
    canvas.drawPath(path, Paint()..color = paper);
    if (hairline case final hairline?) paintHairline(canvas, path, hairline);
    paintPerforation(
      canvas,
      const Offset(_dashInset, _dashDrop),
      Offset(size.width - _dashInset, _dashDrop),
      dash,
    );
  }

  @override
  bool shouldRepaint(_BodyPainter old) =>
      old.paper != paper || old.dash != dash || old.hairline != hairline;
}

/// Sombra do bilhete inteiro e o corte pelos cantos, para a luz e a sombra
/// dos botões não vazarem do papel.
class TicketFrame extends StatelessWidget {
  const TicketFrame({super.key, required this.child});

  static const BorderRadius radius = BorderRadius.all(_corner);

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: context.themeColors.ticketShadow,
        ),
        child: ClipRRect(borderRadius: radius, child: child),
      );
}

/// Fio de luz por cima de botões, discos e ladrilhos de raio [radius].
class TicketEdgePainter extends CustomPainter {
  const TicketEdgePainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final corner = Radius.circular(math.min(radius, size.shortestSide / 2));
    final shape = RRect.fromRectAndRadius(Offset.zero & size, corner);
    paintTopEdge(canvas, Path()..addRRect(shape), color);
  }

  @override
  bool shouldRepaint(TicketEdgePainter old) =>
      old.color != color || old.radius != radius;
}
