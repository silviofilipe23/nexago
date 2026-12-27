import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import 'hub_motion.dart';
import 'hub_palette.dart';

/// Saturação da cor que passa pelo vidro.
const double _saturation = 1.8;
const double _glassBlur = 22;

final ui.ImageFilter _glassFilter = ui.ImageFilter.compose(
  outer: ColorFilter.matrix(_saturate(_saturation)),
  inner: ui.ImageFilter.blur(
    sigmaX: _glassBlur,
    sigmaY: _glassBlur,
    tileMode: TileMode.mirror,
  ),
);

/// Matriz `saturate()` do CSS, com os pesos de luminância do padrão.
List<double> _saturate(double s) {
  const r = 0.213, g = 0.715, b = 0.072;
  final k = 1 - s;
  return [
    r * k + s, g * k, b * k, 0, 0, //
    r * k, g * k + s, b * k, 0, 0, //
    r * k, g * k, b * k + s, 0, 0, //
    0, 0, 0, 1, 0, //
  ];
}

/// Peça de vidro em pílula: desfoca o que passa atrás. Fica dentro de um
/// [BackdropGroup], para as peças do cabeçalho dividirem o mesmo desfoque.
class HubGlass extends StatelessWidget {
  const HubGlass({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final surface = context.themeColors.hubGlass;
    return CustomPaint(
      painter: HubShadowPainter(surface),
      child: ClipRRect(
        borderRadius: const BorderRadius.all(Radius.circular(999)),
        child: BackdropFilter.grouped(
          filter: _glassFilter,
          child: CustomPaint(painter: HubSurfacePainter(surface), child: child),
        ),
      ),
    );
  }
}

RRect _pill(Size size) => RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.shortestSide / 2),
    );

/// Sombra só do lado de fora: por baixo de um vidro ela o escureceria.
class HubShadowPainter extends CustomPainter {
  const HubShadowPainter(this.surface);

  final HubSurface surface;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = _pill(size);
    final reach = surface.shadowOffset + surface.shadowBlur * 2;
    canvas
      ..save()
      ..clipPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(shape.outerRect.inflate(reach))
          ..addRRect(shape),
      )
      ..drawRRect(
        shape
            .deflate(surface.shadowInset)
            .shift(Offset(0, surface.shadowOffset)),
        Paint()
          ..color = surface.shadow
          ..maskFilter = MaskFilter.blur(
            BlurStyle.normal,
            Shadow.convertRadiusToSigma(surface.shadowBlur),
          ),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(HubShadowPainter old) =>
      old.surface.shadow != surface.shadow;
}

/// Preenchimento e fio de luz (mais forte em cima).
class HubSurfacePainter extends CustomPainter {
  const HubSurfacePainter(this.surface);

  final HubSurface surface;

  static const double _rimWidth = 0.5;
  static const double _topRimWidth = 1;

  /// Altura em que a luz de cima termina de apagar.
  static const double _topRimReach = 0.55;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = _pill(size);
    final box = shape.outerRect;
    canvas
      ..drawRRect(shape, Paint()..color = surface.base)
      ..drawRRect(shape, Paint()..shader = surface.sheen.createShader(box))
      ..drawRRect(
        shape.deflate(_rimWidth / 2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _rimWidth
          ..color = surface.rim,
      )
      ..drawRRect(
        shape.deflate(_topRimWidth / 2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _topRimWidth
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0, _topRimReach],
            colors: [surface.rimTop, surface.rimTop.withValues(alpha: 0)],
          ).createShader(box),
      );
  }

  @override
  bool shouldRepaint(HubSurfacePainter old) =>
      old.surface.base != surface.base || old.surface.rimTop != surface.rimTop;
}

/// Toque dos controles do cabeçalho: encolhe um pouco e clareia. A leitura
/// de tela fica com quem usa.
class HubPressable extends StatefulWidget {
  const HubPressable({super.key, required this.onTap, required this.child});

  final VoidCallback onTap;
  final Widget child;

  @override
  State<HubPressable> createState() => _HubPressableState();
}

class _HubPressableState extends State<HubPressable> {
  static const double _pressedScale = 0.955;

  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final pressed = context.themeColors.hubPressed;
    return AnimatedScale(
      scale: _down ? _pressedScale : 1,
      duration: HubMotion.of(context, HubMotion.press),
      curve: HubMotion.ease,
      child: HubGlass(
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: widget.onTap,
            customBorder: const StadiumBorder(),
            splashFactory: NoSplash.splashFactory,
            highlightColor: pressed,
            focusColor: pressed,
            onHighlightChanged: (down) => setState(() => _down = down),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
