import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../focus_palette.dart';

/// O objeto do visual "Passe": um bilhete com picote, canhoto em cima e corpo
/// embaixo.
///
/// Um só por tela é laranja, o do atleta. Os outros estados usam as mesmas
/// peças em superfície escura, para a tela não gritar quando não há jogo.
class FocusPass extends StatelessWidget {
  const FocusPass({
    super.key,
    required this.stub,
    required this.body,
    this.stubColor = AppColors.brand,
    this.color = AppColors.surfaceRaised,
    this.gradient,
    this.dashColor = AppColors.canvas,
    this.borderColor,
    this.stubPadding = const EdgeInsets.fromLTRB(20, 18, 20, 18),
    this.bodyPadding = const EdgeInsets.fromLTRB(20, 18, 20, 14),
    this.minHeight,
    this.semanticLabel,
  });

  final Widget stub;
  final Widget body;

  /// `null` deixa o canhoto na cor do corpo.
  final Color? stubColor;
  final Color color;

  /// Cobre o passe inteiro, no lugar de [color] e [stubColor].
  final Gradient? gradient;
  final Color dashColor;
  final Color? borderColor;
  final EdgeInsets stubPadding;
  final EdgeInsets bodyPadding;

  /// Altura mínima; a sobra vai para o canhoto.
  final double? minHeight;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final stubBox = DecoratedBox(
      decoration: BoxDecoration(
        color: gradient == null ? stubColor : null,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadii.xl),
        ),
      ),
      child: Padding(padding: stubPadding, child: stub),
    );
    final stretch = minHeight != null;
    Widget content = Column(
      mainAxisSize: stretch ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (stretch) Expanded(child: stubBox) else stubBox,
        FocusPerforation(color: dashColor, notchBorder: borderColor),
        Padding(padding: bodyPadding, child: body),
      ],
    );
    if (stretch) {
      // `IntrinsicHeight` dá ao `Expanded` a altura que a lista, sem limite na
      // vertical, não dá: o maior entre o conteúdo e o `minHeight`.
      content = ConstrainedBox(
        constraints: BoxConstraints(minHeight: minHeight!),
        child: IntrinsicHeight(child: content),
      );
    }

    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: semanticLabel,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: gradient == null ? color : null,
          gradient: gradient,
          borderRadius: AppRadii.xlAll,
          border: borderColor == null
              ? null
              : Border.all(color: borderColor!, width: 2),
          boxShadow: [
            BoxShadow(
              color: AppColors.canvas.withValues(alpha: 0.5),
              blurRadius: 24,
              offset: const Offset(0, -8),
            ),
            BoxShadow(
              color: AppColors.canvas.withValues(alpha: 0.6),
              blurRadius: 24,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Material(type: MaterialType.transparency, child: content),
      ),
    );
  }
}

/// O picote: tracejado entre dois recortes semicirculares.
///
/// Não ocupa altura (fica centrado na emenda) e os recortes são pintados na cor
/// do fundo. Recortar de verdade exigiria saber, no `clipPath`, onde a emenda
/// caiu; sobre o preto chapado do Focus o resultado é o mesmo.
class FocusPerforation extends StatelessWidget {
  const FocusPerforation({super.key, required this.color, this.notchBorder});

  static const double _notchRadius = 10;

  final Color color;
  final Color? notchBorder;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 0,
      child: OverflowBox(
        minHeight: _notchRadius * 2,
        maxHeight: _notchRadius * 2,
        child: CustomPaint(
          size: const Size(double.infinity, _notchRadius * 2),
          painter: _PerforationPainter(color, notchBorder),
        ),
      ),
    );
  }
}

class _PerforationPainter extends CustomPainter {
  const _PerforationPainter(this.color, this.notchBorder);

  final Color color;
  final Color? notchBorder;

  @override
  void paint(Canvas canvas, Size size) {
    const r = FocusPerforation._notchRadius;
    const dash = 4.0;
    const gap = 2.5;
    final y = size.height / 2;

    final line = Paint()
      ..color = color
      ..strokeWidth = 2;
    for (var x = 18.0; x < size.width - 18; x += dash + gap) {
      final end = x + dash;
      canvas.drawLine(
        Offset(x, y),
        Offset(end > size.width - 18 ? size.width - 18 : end, y),
        line,
      );
    }

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final hole = Paint()..color = AppColors.canvas;
    for (final x in [0.0, size.width]) {
      canvas.drawCircle(Offset(x, y), r, hole);
      if (notchBorder case final border?) {
        canvas.drawCircle(
          Offset(x, y),
          r - 1,
          Paint()
            ..color = border
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PerforationPainter old) =>
      old.color != color || old.notchBorder != notchBorder;
}

/// Passe bloqueado: contorno tracejado e cadeado, o mesmo desenho das fases que
/// a chave ainda não liberou.
class FocusLockedPassBorder extends StatelessWidget {
  const FocusLockedPassBorder({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: const _DashedBorderPainter(), child: child);
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const dash = 5.0;
    const gap = 3.0;
    final paint = Paint()
      ..color = FocusPalette.dash
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final path = Path()
      ..addRRect(AppRadii.xlAll.toRRect((Offset.zero & size).deflate(0.75)));
    // Preenchido: sem isto as abas do baralho apareceriam através do passe.
    canvas.drawPath(path, Paint()..color = AppColors.canvas);
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += dash + gap) {
        canvas.drawPath(metric.extractPath(d, d + dash), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter old) => false;
}

/// Halo que respira em volta do passe na chamada e no ao vivo.
class FocusHalo extends StatefulWidget {
  const FocusHalo({
    super.key,
    required this.child,
    required this.period,
    this.ringGap,
  });

  final Widget child;

  /// Um ciclo inteiro (acende e apaga).
  final Duration period;

  /// Distância do anel vermelho; `null` deixa só o brilho, colado no passe.
  final double? ringGap;

  @override
  State<FocusHalo> createState() => _FocusHaloState();
}

class _FocusHaloState extends State<FocusHalo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.period ~/ 2,
  );
  late final Animation<double> _opacity = Tween<double>(
    begin: 1,
    end: 0.35,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Com "reduzir movimento" o halo fica aceso e parado: a cor já informa.
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller
        ..stop()
        ..value = 0;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ring = widget.ringGap;
    final inset = -(ring ?? 0);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: inset,
          top: inset,
          right: inset,
          bottom: inset,
          child: IgnorePointer(
            child: RepaintBoundary(
              child: FadeTransition(
                opacity: _opacity,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    // Concêntrico ao passe, por isso raio + distância.
                    borderRadius: BorderRadius.circular(
                      AppRadii.xl + (ring ?? 0),
                    ),
                    border: ring == null
                        ? null
                        : Border.all(color: AppColors.live, width: 2),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.live.withValues(alpha: 0.45),
                        blurRadius: 40,
                        // Só para fora: entre o anel e o passe fica preto.
                        blurStyle: BlurStyle.outer,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}

/// Rótulo em mono do passe ("JOGO 14 · GRUPO B", "QUADRA").
class FocusPassLabel extends StatelessWidget {
  const FocusPassLabel(
    this.text, {
    super.key,
    this.color = AppColors.onSurfaceMuted,
    this.maxLines = 1,
    this.textAlign,
  });

  final String text;
  final Color color;
  final int maxLines;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => Text(
    text,
    maxLines: maxLines,
    overflow: TextOverflow.ellipsis,
    textAlign: textAlign,
    style: AppTypography.mono(
      fontSize: 11,
      letterSpacing: 0.66,
      height: 1.3,
      color: color,
    ),
  );
}

/// Número que ocupa a largura do passe, qualquer que seja ela.
///
/// Fora da escala de texto do sistema de propósito: ele já é o maior que cabe,
/// e escalar de novo só mudaria quanto o `FittedBox` encolhe.
class FocusBigNumber extends StatelessWidget {
  const FocusBigNumber(
    this.text, {
    super.key,
    required this.height,
    required this.style,
    this.alignment = Alignment.centerLeft,
  });

  final String text;
  final double height;
  final TextStyle style;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignment,
      child: Text(
        text,
        maxLines: 1,
        softWrap: false,
        textScaler: TextScaler.noScaling,
        style: style,
      ),
    ),
  );
}

/// Botão discreto dentro ou logo abaixo de um passe ("Ver partida", "Mapa").
class FocusPassButton extends StatelessWidget {
  const FocusPassButton({
    super.key,
    required this.label,
    required this.onTap,
    this.leading,
    this.trailing = Icons.chevron_right_rounded,
    this.color = AppColors.surfaceSheet,
    this.foreground = AppColors.onSurface,
    this.mono = false,
    this.semanticLabel,
  });

  final String label;
  final VoidCallback onTap;
  final Widget? leading;
  final IconData? trailing;
  final Color color;
  final Color foreground;

  /// Etiqueta em mono ("CHECK-IN LIBERADO").
  final bool mono;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel ?? label,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: color,
        borderRadius: AppRadii.mdAll,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  if (leading != null) ...[
                    leading!,
                    const SizedBox(width: AppSpacing.sm),
                  ],
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: mono
                          ? AppTypography.mono(
                              fontSize: 12,
                              letterSpacing: 0.72,
                              color: foreground,
                            )
                          : AppTypography.soraRegular(
                              fontSize: 13,
                              color: foreground,
                            ),
                    ),
                  ),
                  if (trailing != null)
                    Icon(trailing, size: 20, color: foreground),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
