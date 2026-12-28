import 'package:flutter/widgets.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_look.dart'
    show SumulaType, sumulaTextWidth;
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../../../athlete/presentation/jogar/widgets/jogar_look.dart';
import '../palco/palco_glyph.dart';
import '../palco/palco_look.dart';
import 'trial_sheet_look.dart';

/// Peso de um botão da folha.
enum TrialButtonKind {
  /// O que age: cheio, na cor da origem.
  tone,

  /// O que leva adiante: o avesso do tema.
  main,

  /// O que não muda nada.
  quiet,

  /// O que desfaz: cheio, em vermelho.
  danger,
}

/// Botão da folha. Sem [onTap] fica desligado; [busy] mostra que está agindo.
class TrialButton extends StatelessWidget {
  const TrialButton({
    super.key,
    required this.label,
    required this.kind,
    required this.onTap,
    this.semanticLabel,
    this.tone,
    this.icon,
    this.busy = false,
    this.size = TrialButtonSize.foot,
  }) : assert(kind != TrialButtonKind.tone || tone != null);

  final String label;
  final String? semanticLabel;
  final TrialButtonKind kind;

  /// Cor da origem, no [TrialButtonKind.tone].
  final Color? tone;
  final PalcoGlyph? icon;
  final bool busy;
  final TrialButtonSize size;

  /// `null` = desligado.
  final VoidCallback? onTap;

  TextStyle _style(Color? ink) => SumulaType.sora(
        size.letter,
        line: 22,
        weight:
            kind == TrialButtonKind.quiet ? FontWeight.w700 : FontWeight.w800,
        spacing: -0.4,
        color: ink,
      );

  /// Largura com o texto inteiro numa linha.
  double widthIn(BuildContext context) =>
      2 * size.inset +
      (icon == null ? 0 : size.icon + size.gap) +
      sumulaTextWidth(context, TextSpan(text: label, style: _style(null)));

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final tap = busy ? null : onTap;
    final lit = tap != null || busy;
    final (fill, ink) = lit
        ? switch (kind) {
            TrialButtonKind.tone => (tone!, PalcoLook.onTone),
            TrialButtonKind.main => (
                PalcoLook.thumb(colors),
                PalcoLook.onThumb(colors),
              ),
            TrialButtonKind.quiet => (
                colors.onSurface.withValues(alpha: 0.10),
                colors.onSurface,
              ),
            TrialButtonKind.danger => (
                TrialSheetLook.danger(colors),
                TrialSheetLook.onDanger(colors),
              ),
          }
        : (colors.onSurface.withValues(alpha: 0.09), PalcoLook.quiet(colors));
    final face = _face(
      fill: fill,
      ink: ink,
      glow: lit && kind == TrialButtonKind.tone,
      topLight: switch (kind) {
        TrialButtonKind.tone when lit => 0.38,
        TrialButtonKind.main when lit => 0,
        TrialButtonKind.danger when lit => 0,
        _ => 0.18,
      },
    );
    final text = semanticLabel ?? label;
    return tap == null
        ? Semantics(
            container: true,
            button: true,
            enabled: false,
            liveRegion: busy,
            label: text,
            excludeSemantics: true,
            child: face,
          )
        : SumulaPressable(
            label: text,
            radius: size.radius,
            onTap: tap,
            child: face,
          );
  }

  Widget _face({
    required Color fill,
    required Color ink,
    required bool glow,
    required double topLight,
  }) {
    final radius = BorderRadius.circular(size.radius);
    return CustomPaint(
      foregroundPainter: JogarEdgeLight(
        radius: radius,
        top: AppColors.white.withValues(alpha: topLight),
        bottom: AppColors.white.withValues(alpha: 0),
        reach: size.radius,
      ),
      child: AnimatedContainer(
        duration: PalcoLook.fade,
        constraints: BoxConstraints(
          minHeight: size.height,
          minWidth: size.minWidth,
        ),
        padding: EdgeInsets.symmetric(horizontal: size.inset, vertical: 8),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: radius,
          boxShadow: [
            if (glow)
              BoxShadow(
                color: fill.withValues(alpha: 0.7),
                offset: const Offset(0, 8),
                blurRadius: 20,
                spreadRadius: -8,
              ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (busy) ...[
              TrialSpinner(size: size.icon + 1, color: ink),
              SizedBox(width: size.gap),
            ] else if (icon case final glyph?) ...[
              PalcoIcon(glyph, size: size.icon, stroke: 2.3, color: ink),
              SizedBox(width: size.gap),
            ],
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: _style(ink),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tamanhos do botão: o da doca e o do pé da folha.
enum TrialButtonSize {
  dock(
    height: 56,
    minWidth: 152,
    radius: 20,
    inset: 16,
    letter: 15,
    icon: 19,
    gap: 8,
  ),
  foot(
    height: 64,
    minWidth: 0,
    radius: TrialSheetLook.buttonRadius,
    inset: 18,
    letter: 16,
    icon: 21,
    gap: 10,
  ),

  /// Dois lado a lado.
  half(
    height: 64,
    minWidth: 0,
    radius: TrialSheetLook.buttonRadius,
    inset: 12,
    letter: 15,
    icon: 18,
    gap: 8,
  );

  const TrialButtonSize({
    required this.height,
    required this.minWidth,
    required this.radius,
    required this.inset,
    required this.letter,
    required this.icon,
    required this.gap,
  });

  final double height;
  final double minWidth;
  final double radius;
  final double inset;
  final double letter;
  final double icon;
  final double gap;
}

/// Anel que gira enquanto o servidor responde; parado com menos movimento.
class TrialSpinner extends StatefulWidget {
  const TrialSpinner({super.key, required this.size, required this.color});

  final double size;
  final Color color;

  @override
  State<TrialSpinner> createState() => _TrialSpinnerState();
}

class _TrialSpinnerState extends State<TrialSpinner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _turn =
      AnimationController(vsync: this, duration: TrialSheetLook.spin);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _turn.stop();
    } else if (!_turn.isAnimating) {
      _turn.repeat();
    }
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RotationTransition(
        turns: _turn,
        child: CustomPaint(
          size: Size.square(widget.size),
          painter: _RingPainter(widget.color),
        ),
      );
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.color);

  final Color color;

  static const double _quarter = 3.14159265 / 2;
  static const double _strokeShare = 1 / 8;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * _strokeShare;
    final ring = (Offset.zero & size).deflate(stroke);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = stroke;
    canvas
      ..drawOval(ring, paint..color = color.withValues(alpha: 0.25))
      ..drawArc(ring, -_quarter, _quarter, false, paint..color = color);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.color != color;
}
