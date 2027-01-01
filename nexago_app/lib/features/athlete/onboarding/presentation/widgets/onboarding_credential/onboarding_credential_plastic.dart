import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../../../../core/brand/nexa_mark.dart';
import '../../../../../../core/theme/app_colors.dart';
import 'onboarding_credential_tones.dart';

/// O plástico da credencial pendurada, sem nada escrito: sombra, espessura, face
/// com luz e película. O que vai nele é de cada tela.
///
/// Em pontos da peça: 312 de largura, a altura que ela tiver.
class OnboardingCredentialPlastic {
  const OnboardingCredentialPlastic(this.tones);

  final OnboardingCredentialTones tones;

  static const double width = 312;

  /// A espessura é uma pilha de lâminas: casca, miolo, casca.
  static const int _sheets = 8;
  static const double _sheetGap = 1.9;

  void paintShadow(
    Canvas canvas, {
    required ({double x, double y, double z}) tilt,
    required double strength,
    required double height,
  }) {
    final rect = Rect.fromLTRB(10, math.min(30, height * 0.3), 302, height + 26)
        .shift(Offset(-tilt.y * 1.1, tilt.x * 1.2));
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(60)),
      Paint()
        ..color = tones.shadow.withValues(alpha: tones.shadow.a * strength)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 26),
    );
  }

  /// [outline] já vem com a fenda e os furos. [slot] é o lábio da fenda, e
  /// [film] o quadro do N de película; [turn], quanto a peça está de lado.
  void paintBody(
    Canvas canvas, {
    required Path outline,
    required double height,
    required RRect slot,
    required Rect film,
    required double turn,
    double slotOpen = 1,
  }) {
    final body = Rect.fromLTWH(0, 0, width, height);
    _paintEdge(canvas, outline);
    canvas
      ..drawPath(
        outline,
        Paint()
          ..shader = LinearGradient(
            colors: tones.face,
            stops: const [0, 0.42, 1],
            begin: Alignment.topLeft,
            end: const Alignment(0.4, 1),
          ).createShader(body),
      )
      ..save()
      ..clipPath(outline);
    _paintFilm(canvas, turn, film);
    canvas
      ..drawLine(
        const Offset(28, 1.2),
        const Offset(284, 1.2),
        Paint()
          ..strokeWidth = 1.4
          ..color = tones.topLight,
      )
      ..drawRRect(
        slot,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 * slotOpen
          ..color = tones.palette.slotLip.withValues(
            alpha: tones.palette.slotLip.a * slotOpen,
          ),
      )
      ..restore()
      ..drawPath(
        outline,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..shader = LinearGradient(
            colors: tones.rim,
            stops: const [0, 0.35, 1],
            begin: Alignment.topLeft,
            end: Alignment.bottomCenter,
          ).createShader(body),
      );
  }

  void _paintEdge(Canvas canvas, Path outline) {
    for (var sheet = _sheets; sheet > 0; sheet--) {
      final isShell = sheet == 1 || sheet == _sheets;
      canvas
        ..save()
        ..transform(
          Matrix4.translationValues(0, 0, -_sheetGap * sheet).storage,
        )
        ..drawPath(
          outline,
          Paint()..color = isShell ? tones.palette.shell : AppColors.brand,
        )
        ..restore();
    }
  }

  /// O N vazado de película, que acende conforme a peça vira.
  void _paintFilm(Canvas canvas, double turn, Rect box) {
    final mark = nexaMarkPath(box);
    final slide = (-(turn + 17) * 11 - 60) * box.width / 400;
    Shader shader(List<Color> colors, List<double> stops) => LinearGradient(
          colors: colors,
          stops: stops,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(box.translate(slide, slide));
    canvas
      ..drawPath(
        mark,
        Paint()..shader = shader(tones.film, const [0, 0.4, 0.5, 0.6, 1]),
      )
      ..drawPath(
        mark,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3
          ..shader = shader(tones.filmLine, const [0, 0.38, 0.5, 0.62, 1]),
      );
  }

  /// A luz que anda pela peça quando ela vira ou o dedo passa.
  void paintLight(
    Canvas canvas, {
    required Path outline,
    required ({double x, double y, double z}) tilt,
    required ({double x, double y}) light,
  }) {
    final center = Offset(
      156 - tilt.y * 9 - 246 + light.x,
      120 + tilt.x * 8 - 90 + light.y,
    );
    final spot = Rect.fromCircle(center: center, radius: 300);
    canvas
      ..save()
      ..clipPath(outline)
      ..drawRect(
        const Rect.fromLTWH(0, 0, width, 376),
        Paint()
          ..shader = RadialGradient(
            colors: tones.sheen,
            stops: const [0, 0.45, 1],
          ).createShader(spot),
      );
    const band = Rect.fromLTWH(-37, -380, 74, 760);
    canvas
      ..save()
      ..translate(77 - (tilt.y + 17) * 11 + 60, 220)
      ..rotate(24 * math.pi / 180)
      ..drawRect(
        band,
        Paint()
          ..shader = LinearGradient(
            colors: tones.band,
            stops: const [0, 0.45, 0.7, 1],
          ).createShader(band),
      )
      ..restore()
      ..restore();
  }
}
