import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import 'account_created_look.dart';

/// O vidro da folha: desfoca a foto por trás, guarda a luz do sol no alto e
/// tem um fio claro na borda de cima.
class AccountCreatedSheetSurface extends StatelessWidget {
  const AccountCreatedSheetSurface({super.key});

  static const Radius _corner = Radius.circular(34);
  static const double _sigma = 22;
  static const double _saturation = 1.5;

  static final ui.ImageFilter _filter = ui.ImageFilter.compose(
    outer: ui.ColorFilter.matrix(_saturate(_saturation)),
    inner: ui.ImageFilter.blur(
      sigmaX: _sigma,
      sigmaY: _sigma,
      tileMode: TileMode.mirror,
    ),
  );

  /// Matriz `saturate()` do CSS.
  static List<double> _saturate(double s) {
    const r = 0.213, g = 0.715, b = 0.072;
    final k = 1 - s;
    return [
      r * k + s, g * k, b * k, 0, 0, //
      r * k, g * k + s, b * k, 0, 0, //
      r * k, g * k, b * k + s, 0, 0, //
      0, 0, 0, 1, 0, //
    ];
  }

  static RRect _shape(Size size) => RRect.fromRectAndCorners(
        Offset.zero & size,
        topLeft: _corner,
        topRight: _corner,
      );

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: const _ShadowPainter(),
        child: ClipRRect(
          borderRadius: const BorderRadius.only(
            topLeft: _corner,
            topRight: _corner,
          ),
          child: BackdropFilter(
            filter: _filter,
            child: const CustomPaint(
              painter: _GlassPainter(),
              child: SizedBox.expand(),
            ),
          ),
        ),
      );
}

/// Só do lado de fora: por baixo do vidro ela o escureceria.
class _ShadowPainter extends CustomPainter {
  const _ShadowPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final shape = AccountCreatedSheetSurface._shape(size);
    canvas
      ..save()
      ..clipPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(shape.outerRect.inflate(100))
          ..addRRect(shape),
      )
      ..drawRRect(
        shape.shift(const Offset(0, -18)),
        Paint()
          ..color = AppColors.black.withValues(alpha: 0.38)
          ..maskFilter = MaskFilter.blur(
            BlurStyle.normal,
            Shadow.convertRadiusToSigma(50),
          ),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_ShadowPainter oldDelegate) => false;
}

class _GlassPainter extends CustomPainter {
  const _GlassPainter();

  static const Color _rim = Color(0xFFFFE2CE);

  /// Onde o tom do vidro termina de fechar.
  static const double _depth = 420;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    canvas.drawRect(
      box,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x9E221813), Color(0xC7110D0C), Color(0xE60B0B0C)],
          stops: [0, 220 / _depth, 1],
        ).createShader(Rect.fromLTWH(0, 0, size.width, _depth)),
    );

    // A luz do sol, que fica atrás desse ponto da folha.
    canvas
      ..save()
      ..translate(size.width * (262 / 390), 0)
      ..scale(1, 0.5)
      ..drawCircle(
        Offset.zero,
        300,
        Paint()
          ..shader = RadialGradient(
            colors: [
              AppColors.brandHover.withValues(alpha: 0.20),
              AppColors.brand.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: Offset.zero, radius: 300)),
      )
      ..restore();

    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final line = AccountCreatedSheetSurface._shape(size).deflate(0.5);
    canvas
      ..drawRRect(line, edge..color = _rim.withValues(alpha: 0.10))
      ..drawRRect(
        line,
        edge
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              _rim.withValues(alpha: 0.42),
              _rim.withValues(alpha: 0),
            ],
          ).createShader(
            Rect.fromLTWH(
              0,
              0,
              size.width,
              AccountCreatedSheetSurface._corner.y,
            ),
          ),
      )
      // A pega.
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(size.width / 2 - 20, 10, 40, 5),
          const Radius.circular(3),
        ),
        Paint()..color = AccountCreatedLook.warm(0.50),
      );
  }

  @override
  bool shouldRepaint(_GlassPainter oldDelegate) => false;
}
