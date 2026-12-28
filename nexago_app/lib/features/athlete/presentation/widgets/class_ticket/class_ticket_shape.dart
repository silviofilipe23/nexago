import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import 'class_ticket_look.dart';

/// O canto dobrado: à direita na frente, à esquerda no verso.
enum ClassTicketFold { none, right, left }

/// A forma do bilhete em duas metades, cada uma com a sua parte dos recortes
/// do picote. Assim a altura do canhoto não precisa ser sabida de antemão: ele
/// cresce com a fonte e o picote vai junto.
abstract final class ClassTicketShape {
  ClassTicketShape._();

  static const _r = Radius.circular(ClassTicketLook.radius);
  static const _notch = Radius.circular(ClassTicketLook.notch);

  /// O contorno do corpo, do pé esquerdo ao pé direito, sem fechar no picote.
  static Path body(Size size, ClassTicketFold fold) {
    const r = ClassTicketLook.radius;
    const f = ClassTicketLook.notch;
    final Size(width: w, height: h) = size;
    final path = Path()
      ..moveTo(f, h)
      ..arcToPoint(Offset(0, h - f), radius: _notch, clockwise: false);
    if (fold == ClassTicketFold.left) {
      _foldedCorner(path, (x, y) => Offset(x, y), rising: true);
    } else {
      path
        ..lineTo(0, r)
        ..arcToPoint(const Offset(r, 0), radius: _r);
    }
    if (fold == ClassTicketFold.right) {
      _foldedCorner(path, (x, y) => Offset(w - x, y), rising: false);
    } else {
      path
        ..lineTo(w - r, 0)
        ..arcToPoint(Offset(w, r), radius: _r);
    }
    return path
      ..lineTo(w, h - f)
      ..arcToPoint(Offset(w - f, h), radius: _notch, clockwise: false);
  }

  /// O corte na diagonal, com as duas quinas amaciadas. [at] põe o desenho do
  /// canto esquerdo no lado certo; [rising] = percorrido de baixo para cima.
  static void _foldedCorner(
    Path path,
    Offset Function(double x, double y) at, {
    required bool rising,
  }) {
    const c = ClassTicketLook.fold;
    const ease = 6.0;
    const cut = 4.0;
    final low = [at(0, c + ease), at(0, c), at(cut, c - cut)];
    final high = [at(c - cut, cut), at(c, 0), at(c + ease, 0)];
    final (first, second) = rising
        ? (low, high)
        : (high.reversed.toList(), low.reversed.toList());
    path
      ..lineTo(first[0].dx, first[0].dy)
      ..quadraticBezierTo(first[1].dx, first[1].dy, first[2].dx, first[2].dy)
      ..lineTo(second[0].dx, second[0].dy)
      ..quadraticBezierTo(
        second[1].dx,
        second[1].dy,
        second[2].dx,
        second[2].dy,
      );
  }

  /// O contorno do canhoto, do alto direito ao alto esquerdo.
  static Path stub(Size size) {
    const r = ClassTicketLook.radius;
    const f = ClassTicketLook.notch;
    final Size(width: w, height: h) = size;
    return Path()
      ..moveTo(w - f, 0)
      ..arcToPoint(Offset(w, f), radius: _notch, clockwise: false)
      ..lineTo(w, h - r)
      ..arcToPoint(Offset(w - r, h), radius: _r)
      ..lineTo(r, h)
      ..arcToPoint(Offset(0, h - r), radius: _r)
      ..lineTo(0, f)
      ..arcToPoint(const Offset(f, 0), radius: _notch, clockwise: false);
  }
}

class _BodyClipper extends CustomClipper<Path> {
  const _BodyClipper(this.fold);

  final ClassTicketFold fold;

  @override
  Path getClip(Size size) => ClassTicketShape.body(size, fold)..close();

  @override
  bool shouldReclip(_BodyClipper old) => old.fold != fold;
}

class _StubClipper extends CustomClipper<Path> {
  const _StubClipper();

  @override
  Path getClip(Size size) => ClassTicketShape.stub(size)..close();

  @override
  bool shouldReclip(_StubClipper old) => false;
}

/// O corpo do bilhete, acima do picote.
class ClassTicketBody extends StatelessWidget {
  const ClassTicketBody({super.key, required this.fold, required this.child});

  final ClassTicketFold fold;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: _BodyEdgePainter(
      fold: fold,
      line: context.themeColors.onSurface,
      isDark: context.themeColors.isDark,
    ),
    child: ClipPath(clipper: _BodyClipper(fold), child: child),
  );
}

/// O canhoto, abaixo do picote.
class ClassTicketStubPaper extends StatelessWidget {
  const ClassTicketStubPaper({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: _StubEdgePainter(
      line: context.themeColors.onSurface.withValues(
        alpha: _lineFoot(context.themeColors.isDark),
      ),
      hole: ClassTicketLook.perforation(context.themeColors),
    ),
    child: ClipPath(clipper: const _StubClipper(), child: child),
  );
}

/// O fio de luz do contorno: forte no alto, só um traço no pé.
const _lineTop = 0.34;
const _lineMiddle = 0.15;
double _lineFoot(bool isDark) => isDark ? 0.11 : 0.12;

class _BodyEdgePainter extends CustomPainter {
  const _BodyEdgePainter({
    required this.fold,
    required this.line,
    required this.isDark,
  });

  final ClassTicketFold fold;
  final Color line;
  final bool isDark;

  /// A ponta dobrada, contada da quina direita.
  static const _flap = [
    Color(0xFF6A6A75),
    Color(0xFF34343B),
    Color(0xFF55555F),
  ];
  static const _flapLight = [
    Color(0xFFFFFFFF),
    Color(0xFFDAD5CC),
    Color(0xFFEDE9E1),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final foot = _lineFoot(isDark);
    canvas.drawPath(
      ClassTicketShape.body(size, fold),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            for (final a
                in isDark ? [_lineTop, _lineMiddle, foot] : [foot, foot, foot])
              line.withValues(alpha: a),
          ],
          stops: const [0, 0.35, 1],
        ).createShader(Offset.zero & size),
    );
    if (fold == ClassTicketFold.right) _paintFlap(canvas, size.width);
  }

  void _paintFlap(Canvas canvas, double width) {
    final shadow = Path()
      ..moveTo(-47, 1)
      ..lineTo(-56, 53)
      ..quadraticBezierTo(-56, 59, -50, 58)
      ..lineTo(-1, 47)
      ..close();
    final flap = Path()
      ..moveTo(-47, 0.5)
      ..lineTo(-0.5, 47)
      ..lineTo(-37, 47)
      ..quadraticBezierTo(-47, 47, -47, 37)
      ..close();
    canvas
      ..save()
      ..translate(width, 0)
      ..drawPath(
        shadow,
        Paint()..color = AppColors.black.withValues(alpha: .28),
      )
      ..drawPath(
        flap,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomLeft,
            end: Alignment.center,
            colors: isDark ? _flap : _flapLight,
            stops: const [0, 0.75, 1],
          ).createShader(const Rect.fromLTRB(-50, -6, 6, 50)),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_BodyEdgePainter old) =>
      old.fold != fold || old.line != line || old.isDark != isDark;
}

class _StubEdgePainter extends CustomPainter {
  const _StubEdgePainter({required this.line, required this.hole});

  final Color line;

  final Color hole;

  static const _inset = 17.0;
  static const _pitch = 12.0;
  static const _dot = 1.7;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      ClassTicketShape.stub(size),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = line,
    );
    final count = ((size.width - 2 * _inset) / _pitch).floor();
    final start = (size.width - (count - 1) * _pitch) / 2;
    final paint = Paint()..color = hole;
    for (var i = 0; i < count; i++) {
      canvas.drawCircle(Offset(start + i * _pitch, 0), _dot, paint);
    }
  }

  @override
  bool shouldRepaint(_StubEdgePainter old) =>
      old.line != line || old.hole != hole;
}
