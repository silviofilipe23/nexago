import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_motion.dart';

/// Vidro em pílula: desfoca o que passa atrás, com fio de luz na borda.
///
/// [strength] vai de 0 (invisível) a 1. É por ele que o vidro aparece aos
/// poucos: opacidade por fora não alcança o desfoque.
class ClubSessionGlass extends StatelessWidget {
  const ClubSessionGlass({
    super.key,
    required this.color,
    this.child,
    this.strength = 1,
    this.isLight = false,
  });

  static const double _sigma = 18;

  final Color color;
  final Widget? child;
  final double strength;
  final bool isLight;

  @override
  Widget build(BuildContext context) {
    if (strength <= 0) return child ?? const SizedBox.shrink();
    Color fade(Color c) => c.withValues(alpha: c.a * strength);
    return CustomPaint(
      painter: _GlassShadowPainter(
        fade(isLight ? const Color(0x40000000) : const Color(0xA6000000)),
      ),
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          Positioned.fill(
            child: ClipPath(
              clipper: const ShapeBorderClipper(shape: StadiumBorder()),
              child: BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: _sigma * strength,
                  sigmaY: _sigma * strength,
                ),
                child: CustomPaint(
                  foregroundPainter: ClubSessionRimPainter(
                    isLight: isLight,
                    strength: strength,
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        stops: const [0, 0.5],
                        colors: [
                          fade(Color.alphaBlend(
                            const Color(0x1AFFFFFF),
                            color,
                          )),
                          fade(color),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Fora do recorte: o brilho de um botão passa da borda do vidro.
          ?child,
        ],
      ),
    );
  }
}

/// Sombra só do lado de fora: por baixo do vidro ela o sujaria.
class _GlassShadowPainter extends CustomPainter {
  const _GlassShadowPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.height / 2),
    );
    canvas.save();
    canvas.clipPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(shape.outerRect.inflate(60))
        ..addRRect(shape),
    );
    canvas.drawRRect(
      shape.deflate(10).shift(const Offset(0, 12)),
      Paint()
        ..color = color
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlassShadowPainter old) => old.color != color;
}

/// Fio de luz em volta de uma pílula: forte em cima, quase nada embaixo.
class ClubSessionRimPainter extends CustomPainter {
  const ClubSessionRimPainter({this.isLight = false, this.strength = 1});

  final bool isLight;
  final double strength;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(0.5);
    final colors = isLight
        ? const [Color(0xFFFFFFFF), Color(0x1F000000), Color(0x29000000)]
        : const [Color(0x61FFFFFF), Color(0x2EFFFFFF), Color(0x1FFFFFFF)];
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(rect.height / 2)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0, 0.35, 1],
          colors: [
            for (final c in colors) c.withValues(alpha: c.a * strength),
          ],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(ClubSessionRimPainter old) =>
      old.isLight != isLight || old.strength != strength;
}

/// Alvo de toque que cede sob o dedo. Com [semanticLabel], a semântica dos
/// filhos é trocada por ele.
class ClubSessionPressable extends StatefulWidget {
  const ClubSessionPressable({
    super.key,
    required this.child,
    required this.onTap,
    this.semanticLabel,
    this.selected,
    this.pressedScale = 0.96,
  });

  final Widget child;
  final VoidCallback? onTap;
  final String? semanticLabel;
  final bool? selected;
  final double pressedScale;

  @override
  State<ClubSessionPressable> createState() => _ClubSessionPressableState();
}

class _ClubSessionPressableState extends State<ClubSessionPressable> {
  bool _isPressed = false;

  void _press(bool value) {
    if (_isPressed != value) setState(() => _isPressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final onTap = widget.onTap;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      container: true,
      button: true,
      enabled: onTap != null,
      selected: widget.selected,
      label: widget.semanticLabel,
      onTap: onTap,
      excludeSemantics: widget.semanticLabel != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: onTap,
        onTapDown: onTap == null ? null : (_) => _press(true),
        onTapUp: onTap == null ? null : (_) => _press(false),
        onTapCancel: onTap == null ? null : () => _press(false),
        child: AnimatedScale(
          scale: _isPressed && !reduceMotion ? widget.pressedScale : 1,
          duration: AppMotion.fast,
          curve: AppMotion.curve,
          child: widget.child,
        ),
      ),
    );
  }
}
