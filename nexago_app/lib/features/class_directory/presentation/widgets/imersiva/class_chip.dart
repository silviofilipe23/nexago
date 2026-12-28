import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType;
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../../athlete/presentation/jogar/widgets/jogar_look.dart';

/// Pílula de filtro. Ligada, fica no laranja cheio; com [tinted], só tingida
/// (os filtros rápidos, para não competirem com o esporte escolhido).
class ClassChip extends StatelessWidget {
  const ClassChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.tinted = false,
    this.count = 0,
    this.semanticLabel,
    this.leading,
    this.height = 36,
    this.target = 44,
    this.padding = 14,
    this.spacing = -0.1,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool tinted;

  /// Selo com número depois do rótulo; 0 esconde.
  final int count;
  final String? semanticLabel;

  /// Ícone antes do rótulo, na cor do texto.
  final Widget Function(Color ink)? leading;

  /// Altura da pílula e do alvo de toque em volta dela.
  final double height;
  final double target;
  final double padding;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final look = _ChipLook.of(colors, selected: selected, tinted: tinted);
    return SumulaPressable(
      label: semanticLabel ?? label,
      selected: selected,
      onTap: () {
        onTap();
        context.findAncestorStateOfType<ClassChipRowState>()?.reveal(context);
      },
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: target),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: CustomPaint(
            foregroundPainter: JogarEdgeLight(
              radius: AppRadii.pillAll,
              top: look.edgeTop,
              bottom: look.edgeBottom,
              reach: height / 2,
            ),
            child: AnimatedContainer(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : AppMotion.base,
              constraints: BoxConstraints(minHeight: height),
              padding: EdgeInsets.symmetric(horizontal: padding),
              decoration: BoxDecoration(
                color: look.fill,
                borderRadius: AppRadii.pillAll,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (leading != null) ...[
                    leading!(look.ink),
                    const SizedBox(width: 7),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      style: SumulaType.sora(
                        12.5,
                        line: 16,
                        weight: FontWeight.w600,
                        spacing: spacing,
                        color: look.ink,
                      ),
                    ),
                  ),
                  if (count > 0) ...[
                    const SizedBox(width: 7),
                    _Count(count),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

@immutable
class _ChipLook {
  const _ChipLook(this.ink, this.fill, this.edgeTop, this.edgeBottom);

  factory _ChipLook.of(
    AppThemeColors c, {
    required bool selected,
    required bool tinted,
  }) {
    Color white(double alpha) => AppColors.white.withValues(alpha: alpha);
    Color brand(double alpha) => AppColors.brand.withValues(alpha: alpha);
    if (selected && !tinted) {
      return _ChipLook(
        JogarLook.onBrand,
        AppColors.brand,
        white(0.38),
        white(0),
      );
    }
    if (c.isDark) {
      return selected
          ? _ChipLook(
              const Color(0xFFFF9A63),
              brand(0.20),
              const Color(0xB3FF9A63),
              brand(0.60),
            )
          : _ChipLook(c.onSurface, white(0.13), white(0.24), white(0.08));
    }
    // No claro a pílula tem corpo: ela fica sobre a foto e sobre o vidro.
    return selected
        ? _ChipLook(
            c.brandText,
            Color.alphaBlend(brand(0.14), c.surfaceCard),
            brand(0.50),
            brand(0.60),
          )
        : _ChipLook(
            c.onSurface,
            white(0.82),
            c.onSurface.withValues(alpha: 0.07),
            c.onSurface.withValues(alpha: 0.14),
          );
  }

  final Color ink;
  final Color fill;
  final Color edgeTop;
  final Color edgeBottom;
}

class _Count extends StatelessWidget {
  const _Count(this.count);

  final int count;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
        padding: const EdgeInsets.symmetric(horizontal: 5),
        decoration: const BoxDecoration(
          color: AppColors.brand,
          borderRadius: AppRadii.pillAll,
        ),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Text(
            '$count',
            style: SumulaType.mono(
              11,
              line: 18,
              weight: FontWeight.w800,
              color: JogarLook.onBrand,
            ),
          ),
        ),
      );
}

/// Linha de chips que rola na horizontal até a borda da tela e some aos poucos
/// na direita. O chip tocado vem para a vista.
class ClassChipRow extends StatefulWidget {
  const ClassChipRow({
    super.key,
    required this.padding,
    required this.children,
  });

  final EdgeInsets padding;
  final List<Widget> children;

  @override
  State<ClassChipRow> createState() => ClassChipRowState();
}

class ClassChipRowState extends State<ClassChipRow> {
  final ScrollController _controller = ScrollController();

  /// Quanto do chip anterior fica à vista depois do toque.
  static const double _peek = 60;
  static const double _fade = 24;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void reveal(BuildContext chip) {
    final box = chip.findRenderObject();
    if (box == null || !_controller.hasClients) return;
    final target =
        (RenderAbstractViewport.of(box).getOffsetToReveal(box, 0).offset -
                _peek)
            .clamp(0.0, _controller.position.maxScrollExtent);
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpTo(target);
    } else {
      _controller.animateTo(
        target,
        duration: AppMotion.base,
        curve: AppMotion.curve,
      );
    }
  }

  @override
  Widget build(BuildContext context) => ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (rect) => LinearGradient(
          colors: const [
            AppColors.white,
            AppColors.white,
            Color(0x00FFFFFF),
          ],
          stops: [0, (1 - _fade / rect.width).clamp(0.0, 1.0), 1],
        ).createShader(rect),
        child: SingleChildScrollView(
          controller: _controller,
          scrollDirection: Axis.horizontal,
          padding: widget.padding,
          child: Row(
            children: [
              for (final (i, chip) in widget.children.indexed) ...[
                if (i > 0) const SizedBox(width: 6),
                chip,
              ],
            ],
          ),
        ),
      );
}

/// Os dois controles deslizantes do chip "Filtros".
class ClassSlidersIcon extends StatelessWidget {
  const ClassSlidersIcon(this.color, {super.key, this.size = 17});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _SlidersPainter(color));
}

class _SlidersPainter extends CustomPainter {
  const _SlidersPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas
      ..save()
      ..scale(size.width / 24)
      ..drawLine(const Offset(3, 7.5), const Offset(13.5, 7.5), paint)
      ..drawLine(const Offset(19.5, 7.5), const Offset(21, 7.5), paint)
      ..drawLine(const Offset(3, 16.5), const Offset(4.5, 16.5), paint)
      ..drawLine(const Offset(10.5, 16.5), const Offset(21, 16.5), paint)
      ..drawCircle(const Offset(16.5, 7.5), 3, paint)
      ..drawCircle(const Offset(7.5, 16.5), 3, paint)
      ..restore();
  }

  @override
  bool shouldRepaint(_SlidersPainter old) => old.color != color;
}
