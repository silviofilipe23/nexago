import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../../../core/theme/app_typography.dart';
import 'credential_path.dart';

/// O cordão com a palavra do estado, o nó e a presilha que entra na fenda.
///
/// Desenha a partir do próprio canto, para fora dos limites: as fitas sobem
/// além do topo da tela.
class CredentialLanyard extends StatelessWidget {
  const CredentialLanyard({super.key, required this.word, required this.color});

  final String word;
  final Color color;

  static const Size size = Size(260, 180);

  /// O meio da presilha, no desenho.
  static const double center = 130;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(size: size, painter: _LanyardPainter(word, color)),
  );
}

class _LanyardPainter extends CustomPainter {
  const _LanyardPainter(this.word, this.color);

  final String word;
  final Color color;

  static const double _width = 22;
  static const Color _ink = Color(0xFF0B0B0C);

  /// Longe o bastante para sair de qualquer tela.
  static const double _reach = 420;
  static const double _run = 71;
  static const double _rise = 282;
  static const double _tilt = 75.9 * math.pi / 180;
  static final Path _clip = credentialPath(
    'M121 139H139V176Q139 181 134 181H126Q121 181 121 176Z',
  );

  static Paint _stroke(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width;

  /// Um ponto da fita que nasce em [foot], a [t] do caminho para cima.
  static Offset _up(Offset foot, double side, double t) =>
      foot + Offset(side * _run * t, -_rise * t);

  @override
  void paint(Canvas canvas, Size size) {
    const right = Offset(137, 122);
    const left = Offset(123, 122);
    const top = 1 + _reach / _rise;
    final ribbon = _stroke(color, _width);
    _shadow(canvas, left, right, top);
    final behind = _up(right, 1, top);
    canvas
      ..drawLine(right, behind, ribbon)
      ..drawLine(right, behind, _stroke(const Color(0x57000000), _width));
    _drawWord(canvas, const Offset(147, 97), -_tilt);
    canvas.drawLine(left, _up(left, -1, top), ribbon);
    for (final dx in const [-9.7, 9.7]) {
      final foot = left + Offset(dx, -dx * _run / _rise);
      _dashes(canvas, _up(foot, -1, top), foot, const Color(0x61FFFFFF));
    }
    _drawWord(canvas, const Offset(82.5, -21), _tilt);
    _drawKnot(canvas);
    _drawClip(canvas);
  }

  void _shadow(Canvas canvas, Offset left, Offset right, double top) {
    final paint = _stroke(const Color(0x66000000), _width)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    canvas
      ..save()
      ..translate(0, 5)
      ..drawLine(right, _up(right, 1, top), paint)
      ..drawLine(left, _up(left, -1, top), paint)
      ..restore();
  }

  void _drawWord(Canvas canvas, Offset origin, double angle) {
    final text = TextPainter(
      text: TextSpan(
        text: word,
        style: AppTypography.mono(
          fontSize: ClassTicketText.size(11),
          color: _ink,
          letterSpacing: 1.2,
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    canvas
      ..save()
      ..translate(origin.dx, origin.dy)
      ..rotate(angle);
    text.paint(
      canvas,
      Offset(0, -text.computeDistanceToActualBaseline(TextBaseline.alphabetic)),
    );
    canvas.restore();
    text.dispose();
  }

  void _drawKnot(Canvas canvas) {
    final knot = RRect.fromRectAndRadius(
      const Rect.fromLTWH(112, 108, 36, 22),
      const Radius.circular(5),
    );
    canvas
      ..drawRRect(knot, Paint()..color = color)
      ..drawRRect(knot, Paint()..color = const Color(0x38000000));
    for (final y in const [113.0, 125.0]) {
      _dashes(canvas, Offset(116, y), Offset(144, y), const Color(0x66FFFFFF));
    }
  }

  void _drawClip(Canvas canvas) {
    final ring = Path()
      ..moveTo(122, 128)
      ..lineTo(122, 139)
      ..lineTo(138, 139)
      ..lineTo(138, 128);
    canvas
      ..drawPath(ring, _stroke(const Color(0xFFB9B9C2), 4))
      ..drawPath(_clip, Paint()..color = const Color(0x6BE9EEF2))
      ..drawPath(_clip, _stroke(const Color(0xB3FFFFFF), 1))
      ..drawCircle(
        const Offset(130, 149),
        5,
        Paint()..color = const Color(0xFFC9C9D1),
      )
      ..drawCircle(
        const Offset(130, 149),
        5,
        _stroke(const Color(0xFF6E6E78), 1),
      )
      ..drawCircle(
        const Offset(128.7, 147.6),
        1.6,
        Paint()..color = Colors.white,
      );
  }

  static void _dashes(Canvas canvas, Offset from, Offset to, Color color) {
    const dash = 5.0;
    const gap = 4.0;
    final length = (to - from).distance;
    final step = (to - from) / length;
    final paint = _stroke(color, 1.4);
    for (var at = 0.0; at < length; at += dash + gap) {
      canvas.drawLine(
        from + step * at,
        from + step * math.min(at + dash, length),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_LanyardPainter old) =>
      old.word != word || old.color != color;
}
