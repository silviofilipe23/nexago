import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../imersiva/class_look.dart';
import 'palco_sheet_controller.dart';
import 'palco_stage_painters.dart' show paintPalcoEllipse;

/// Cor do alto e do corpo da folha.
({Color top, Color base}) palcoSheetColors(AppThemeColors c) => c.isDark
    ? (top: const Color(0xFF1D1D21), base: const Color(0xFF101013))
    : (top: c.surfaceCard, base: c.canvas);

/// O preenchimento da folha: clareia no alto e tem a luz da origem no canto.
/// A régua presa repinta um pedaço dele.
void paintPalcoSheet(
  Canvas canvas,
  Size size, {
  required ClassOriginTone tone,
  required AppThemeColors colors,
}) {
  final (:top, :base) = palcoSheetColors(colors);
  final rect = Offset.zero & size;
  canvas.drawRect(
    rect,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [top, base],
      ).createShader(Rect.fromLTWH(0, 0, size.width, 220)),
  );
  paintPalcoEllipse(
    canvas,
    center: const Offset(40, 0),
    radii: const Size(300, 170),
    colors: [
      tone.base.withValues(alpha: colors.isDark ? 0.13 : 0.10),
      tone.base.withValues(alpha: 0),
    ],
  );
}

class PalcoSurfacePainter extends CustomPainter {
  const PalcoSurfacePainter({required this.tone, required this.colors});

  final ClassOriginTone tone;
  final AppThemeColors colors;

  @override
  void paint(Canvas canvas, Size size) => paintPalcoSurface(
        canvas,
        size,
        colors: colors,
        fill: () => paintPalcoSheet(canvas, size, tone: tone, colors: colors),
      );

  @override
  bool shouldRepaint(PalcoSurfacePainter old) =>
      old.tone != tone || old.colors.isDark != colors.isDark;
}

/// A forma de uma folha: cantos de cima redondos, a sombra que ela joga para
/// cima e, no escuro, o fio de luz no alto. [fill] pinta o miolo, já recortado.
void paintPalcoSurface(
  Canvas canvas,
  Size size, {
  required AppThemeColors colors,
  required VoidCallback fill,
  double shadowDrop = -6,
  double shadowBlur = 20,
  double shadowAlpha = 0.30,
  double edge = 0.24,
}) {
  const radius = Radius.circular(32);
  final shape = RRect.fromRectAndCorners(
    Offset.zero & size,
    topLeft: radius,
    topRight: radius,
  );
  canvas
    ..drawRRect(
      shape.shift(Offset(0, shadowDrop)),
      Paint()
        ..color = AppColors.black.withValues(
          alpha: colors.isDark ? shadowAlpha : 0.12,
        )
        ..maskFilter = MaskFilter.blur(
          BlurStyle.normal,
          Shadow.convertRadiusToSigma(shadowBlur),
        ),
    )
    ..save()
    ..clipRRect(shape);
  fill();
  canvas.restore();
  if (!colors.isDark) return;
  // Fio de luz no alto, que some descendo os cantos.
  canvas.drawRRect(
    shape.deflate(0.5),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          AppColors.white.withValues(alpha: edge),
          AppColors.white.withValues(alpha: 0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, radius.y)),
  );
}

/// O que rola some suave por baixo da parte presa, em vez de ser cortado.
class PalcoPinnedFade extends StatelessWidget {
  const PalcoPinnedFade({
    super.key,
    required this.controller,
    required this.tone,
    required this.from,
    required this.child,
    this.enabled = true,
  });

  final PalcoSheetController controller;
  final ClassOriginTone tone;

  /// Onde [child] começa dentro da folha, quando preso.
  final double from;
  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
        foregroundPainter: enabled
            ? _FadePainter(controller, tone, context.themeColors, from)
            : null,
        child: child,
      );
}

class _FadePainter extends CustomPainter {
  _FadePainter(this.controller, this.tone, this.colors, this.from)
      : super(repaint: controller.scroll);

  final PalcoSheetController controller;
  final ClassOriginTone tone;
  final AppThemeColors colors;
  final double from;

  static const double _height = 8;

  @override
  void paint(Canvas canvas, Size size) {
    // Só quando está prestes a prender: antes, o conteúdo ainda não encostou.
    final strength = ((controller.scrolled - controller.headerExtent + 28) / 24)
        .clamp(0.0, 1.0);
    if (strength <= 0) return;
    final strip = Rect.fromLTWH(0, size.height, size.width, _height);
    canvas
      ..saveLayer(strip, Paint())
      ..clipRect(strip)
      ..translate(0, -from);
    paintPalcoSheet(
      canvas,
      Size(size.width, from + strip.bottom),
      tone: tone,
      colors: colors,
    );
    canvas
      ..translate(0, from)
      ..drawRect(
        strip,
        Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppColors.black.withValues(alpha: strength),
              AppColors.black.withValues(alpha: 0),
            ],
          ).createShader(strip),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_FadePainter old) =>
      old.tone != tone ||
      old.from != from ||
      old.colors.isDark != colors.isDark;
}

/// O conteúdo se desfaz antes de passar por trás da doca.
class PalcoDockShade extends StatelessWidget {
  const PalcoDockShade({super.key, required this.colors});

  final AppThemeColors colors;

  /// Do começo da sombra à doca.
  static const double lead = 30;

  @override
  Widget build(BuildContext context) {
    final base = palcoSheetColors(colors).base;
    return Column(
      children: [
        SizedBox(
          height: 14,
          width: double.infinity,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [base.withValues(alpha: 0), base],
              ),
            ),
          ),
        ),
        Expanded(
            child: ColoredBox(color: base, child: const SizedBox.expand())),
      ],
    );
  }
}

/// Avisa a altura do filho dentro do próprio layout, sem refazer a tela: quem
/// precisa dela vem depois na mesma passada.
class PalcoHeightProbe extends SingleChildRenderObjectWidget {
  const PalcoHeightProbe({super.key, required this.onLayout, super.child});

  final ValueChanged<double> onLayout;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderHeightProbe(onLayout);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderHeightProbe).onLayout = onLayout;
}

class _RenderHeightProbe extends RenderProxyBox {
  _RenderHeightProbe(this.onLayout);

  ValueChanged<double> onLayout;

  @override
  void performLayout() {
    super.performLayout();
    onLayout(size.height);
  }
}
