import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../../../../core/brand/nexa_mark.dart';
import '../../../../../../core/theme/app_colors.dart';

/// O cordão e a presilha, em pontos da peça: a borda de cima dela é y = 0.
abstract final class OnboardingLanyard {
  /// Em volta de onde a peça balança, bem acima dela.
  static const Offset pivot = Offset(156, -420);

  /// A fenda, por onde a peça vira.
  static const Offset hang = Offset(156, 22);

  /// De onde o olho vê a peça pendurada.
  static const double eyeDistance = 1500;

  /// Quanto o cordão desce ao entrar.
  static const double drop = 430;

  static const double _middle = 156;
  static const double _knot = -36;
  static const double _length = 760;
  static const double _width = 30;
  static const double _tile = 46;
  static const double _spread = 7.5 * math.pi / 180;
  static const Color _stitch = Color(0xFFFFC09A);

  /// As duas fitas, de trás para a frente. Vai por baixo da peça.
  static void paintStraps(Canvas canvas) {
    _paintStrap(canvas, _spread, isBack: true);
    _paintStrap(canvas, -_spread, isBack: false);
  }

  static void _paintStrap(
    Canvas canvas,
    double angle, {
    required bool isBack,
  }) {
    const strap = Rect.fromLTRB(0, -_length, _width, 0);
    canvas
      ..save()
      ..translate(_middle, _knot)
      ..rotate(angle)
      ..translate(-_width / 2, 0)
      ..drawRect(strap, Paint()..color = AppColors.brand)
      ..drawPath(_ribs, _line(const Color(0x17000000)))
      ..drawPath(_marks, Paint()..color = const Color(0xD11A0A02))
      ..drawPath(_stitches, _line(_stitch.withValues(alpha: 0.5)))
      ..drawRect(
        strap,
        isBack
            ? (Paint()..color = const Color(0x6B000000))
            : (Paint()..shader = _fold.createShader(strap)),
      )
      ..restore();
  }

  static const LinearGradient _fold = LinearGradient(
    colors: [
      Color(0x57000000),
      Color(0x1AFFFFFF),
      Color(0x00000000),
      Color(0x6B000000),
    ],
    stops: [0, 0.22, 0.7, 1],
  );

  /// A presilha de metal e a alça que entra na fenda. Vai por cima da peça.
  static void paintClip(Canvas canvas) {
    canvas
      ..save()
      ..translate(116, -62)
      ..save()
      ..translate(4, 5)
      ..drawPath(_loop, Paint()..color = const Color(0x66000000))
      ..restore()
      ..drawPath(_loop, Paint()..color = AppColors.brand)
      ..drawPath(_loopStitches, _line(_stitch.withValues(alpha: 0.55)))
      ..drawPath(
        _loop,
        Paint()..shader = _loopShade.createShader(_loop.getBounds()),
      );
    final plate = RRect.fromRectAndRadius(
      const Rect.fromLTWH(13, 16, 54, 20),
      const Radius.circular(5),
    );
    canvas
      ..drawRRect(
        plate,
        Paint()..shader = _metal.createShader(plate.outerRect),
      )
      ..drawRRect(plate.deflate(0.5), _line(const Color(0x73FFFFFF)))
      ..drawCircle(const Offset(23, 26), 2.6, _rivet)
      ..drawCircle(const Offset(57, 26), 2.6, _rivet)
      ..restore();
  }

  static final Paint _rivet = Paint()..color = const Color(0xFF2A2A30);

  static const LinearGradient _loopShade = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color(0x73000000),
      Color(0x1FFFFFFF),
      Color(0x14000000),
      Color(0xBF000000),
    ],
    stops: [0, 0.3, 0.8, 1],
  );

  static const LinearGradient _metal = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color(0xFFF2F2F4),
      Color(0xFF9C9CA4),
      Color(0xFF5B5B63),
      Color(0xFFC9C9CF),
      Color(0xFF4A4A51),
    ],
    stops: [0, 0.3, 0.52, 0.6, 1],
  );

  static Paint _line(Color color) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1
    ..color = color;

  static final Path _loop = Path()
    ..moveTo(20, 32)
    ..lineTo(60, 32)
    ..lineTo(58, 84)
    ..quadraticBezierTo(40, 87.5, 22, 84)
    ..close();

  static final Path _loopStitches = _dashed([
    (const Offset(23.5, 32), const Offset(25.3, 84)),
    (const Offset(56.5, 32), const Offset(54.7, 84)),
  ]);

  /// A trama da fita.
  static final Path _ribs = () {
    final path = Path();
    for (var y = -_length; y < 0; y += 3) {
      path
        ..moveTo(0, y)
        ..lineTo(_width, y);
    }
    return path;
  }();

  static final Path _marks = () {
    final path = Path();
    for (var y = -_tile; y > -_length; y -= _tile) {
      path.addPath(
        nexaMarkPath(Rect.fromLTWH(9.5, y + 17, 11, 11)),
        Offset.zero,
      );
    }
    return path;
  }();

  static final Path _stitches = _dashed([
    (const Offset(2.5, -_length), const Offset(2.5, 0)),
    (const Offset(27.5, -_length), const Offset(27.5, 0)),
  ]);

  static Path _dashed(List<(Offset, Offset)> lines) {
    final path = Path();
    for (final (from, to) in lines) {
      final length = (to - from).distance;
      final along = (to - from) / length;
      for (var at = 0.0; at < length; at += 5) {
        final start = from + along * at;
        final end = from + along * math.min(at + 3, length);
        path
          ..moveTo(start.dx, start.dy)
          ..lineTo(end.dx, end.dy);
      }
    }
    return path;
  }
}
