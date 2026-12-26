import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/my_tournaments_agenda.dart';
import '../../../domain/my_tournaments_models.dart';

/// Superfícies e tons da tela Meus torneios nos dois temas.
extension MyTournamentsPalette on AppThemeColors {
  /// Folha, segmentado e palco calmo.
  Color get mtSheet => surfaceSheet;

  /// Texto apagado sobre a [mtSheet]: no claro, o cinza comum fica em 4,2:1.
  Color get mtSheetMuted => isDark ? onSurfaceMuted : const Color(0xFF5A5A5A);

  /// Botão e polegar por cima da [mtSheet].
  Color get mtControl => isDark ? const Color(0xFF3A3A41) : AppColors.white;

  /// Botão secundário, sobre a tela ou sobre a folha.
  Color get mtSoft =>
      isDark ? const Color(0xFF2B2B30) : onSurface.withValues(alpha: 0.1);

  /// Dourado de título: no claro, o dourado cru não lê sobre a superfície.
  Color get mtGold => isDark ? MyTournamentsTokens.gold : pending;

  Color mtTone(MyTournamentTone tone) => switch (tone) {
    MyTournamentTone.confirmed => win,
    MyTournamentTone.pending => pending,
    MyTournamentTone.partner => invite,
    MyTournamentTone.quiet => onSurfaceMuted,
  };
}

abstract final class MyTournamentsMetrics {
  static const double margin = 20;

  /// Escala máxima de texto: palco e linhas têm altura calculada.
  static const double maxTextScale = 1.3;

  static const Curve spring = Cubic(0.24, 1.12, 0.36, 1);
  static const Curve ease = Cubic(0.2, 0.8, 0.2, 1);

  static const double dockHeight = 60;

  /// Distância do segmentado até a base da tela.
  static double dockBottom(BuildContext context) =>
      math.max(MediaQuery.viewPaddingOf(context).bottom, 16);
}

/// Duração [milliseconds], ou zero com "reduzir movimento" ligado.
Duration myTournamentsMotion(BuildContext context, int milliseconds) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : Duration(milliseconds: milliseconds);

/// Altura real de uma linha desenhada com [line] px a [size] px de fonte. O
/// parágrafo arredonda para cima.
double myTournamentsLine(TextScaler scaler, double size, double line) =>
    (scaler.scale(size) * line / size).ceilToDouble();

/// Largura e número de linhas de [text] escrito em [style] até [maxWidth].
({double width, int lines}) myTournamentsMeasure(
  String text,
  TextStyle style,
  TextScaler scaler, {
  double maxWidth = double.infinity,
}) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
  )..layout(maxWidth: math.max(0, maxWidth));
  final measured = (
    width: painter.width,
    lines: painter.computeLineMetrics().length,
  );
  painter.dispose();
  return measured;
}

/// Nome de torneio em até duas linhas, inteiro sempre que der: o fim é o que
/// separa a 2ª da 3ª etapa. Usa o maior dos [sizes] em que ele cabe; se nem o
/// menor bastar, sobra a reticência.
({TextStyle style, int lines, bool whole}) myTournamentsFitName(
  String text,
  TextScaler scaler, {
  required double maxWidth,
  required List<double> sizes,
  required TextStyle Function(double size) style,
}) {
  for (final size in sizes) {
    final lines = myTournamentsMeasure(
      text,
      style(size),
      scaler,
      maxWidth: maxWidth,
    ).lines;
    if (lines <= 2) return (style: style(size), lines: lines, whole: true);
  }
  return (style: style(sizes.last), lines: 2, whole: false);
}

/// [myTournamentsFitName] na largura que o pai der.
class MyTournamentsName extends StatelessWidget {
  const MyTournamentsName(
    this.text, {
    super.key,
    required this.sizes,
    required this.style,
  });

  final String text;
  final List<double> sizes;
  final TextStyle Function(double size) style;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Text(
      text,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: myTournamentsFitName(
        text,
        MediaQuery.textScalerOf(context),
        maxWidth: constraints.maxWidth,
        sizes: sizes,
        style: style,
      ).style,
    ),
  );
}

/// Sora com a entrelinha em px, como no desenho. O espaço entre palavras
/// compensa o entreletras apertado.
TextStyle myTournamentsSora(
  double size,
  double line,
  FontWeight weight,
  Color color, {
  double spacing = 0,
}) =>
    AppTypography.soraRegular(
      fontSize: size,
      fontWeight: weight,
      letterSpacing: spacing,
      height: line / size,
      color: color,
    ).copyWith(
      wordSpacing: size * 0.1,
      leadingDistribution: TextLeadingDistribution.even,
    );

TextStyle myTournamentsMono(
  double size,
  double line,
  FontWeight weight,
  Color color, {
  double spacing = 0,
}) => AppTypography.mono(
  fontSize: size,
  fontWeight: weight,
  letterSpacing: spacing,
  height: line / size,
  color: color,
).copyWith(leadingDistribution: TextLeadingDistribution.even);

/// Área tocável que encolhe sob o dedo, sem tinta do Material.
class MyTournamentsPressable extends StatefulWidget {
  const MyTournamentsPressable({
    super.key,
    required this.onTap,
    required this.child,
    this.label,
    this.pressedScale = 0.96,
    this.selected,
  });

  final VoidCallback? onTap;
  final Widget child;

  /// Lido no lugar do conteúdo. Sem ele, vale o texto de dentro.
  final String? label;
  final double pressedScale;
  final bool? selected;

  @override
  State<MyTournamentsPressable> createState() => _MyTournamentsPressableState();
}

class _MyTournamentsPressableState extends State<MyTournamentsPressable> {
  bool _pressed = false;

  void _set(bool value) {
    if (_pressed != value && mounted) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.label;
    final enabled = widget.onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      selected: widget.selected,
      label: label,
      onTap: widget.onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: widget.onTap,
        onTapDown: enabled ? (_) => _set(true) : null,
        onTapUp: enabled ? (_) => _set(false) : null,
        onTapCancel: enabled ? () => _set(false) : null,
        child: ExcludeSemantics(
          excluding: label != null,
          child: AnimatedScale(
            scale: _pressed ? widget.pressedScale : 1,
            duration: myTournamentsMotion(context, 160),
            curve: MyTournamentsMetrics.ease,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// Botão redondo de 48 px só com ícone.
class MyTournamentsRoundButton extends StatelessWidget {
  const MyTournamentsRoundButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    required this.color,
    this.background = Colors.transparent,
    this.iconSize = 24,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color color;
  final Color background;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return MyTournamentsPressable(
      onTap: onTap,
      label: label,
      pressedScale: 0.92,
      child: Container(
        width: 48,
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: background, shape: BoxShape.circle),
        child: Icon(icon, size: iconSize, color: color),
      ),
    );
  }
}

/// Botão em pílula. O texto encolhe antes de cortar.
class MyTournamentsPill extends StatelessWidget {
  const MyTournamentsPill({
    super.key,
    required this.label,
    required this.onTap,
    required this.background,
    required this.foreground,
    this.height = 60,
    this.fontSize = 17,
    this.weight = FontWeight.w800,
    this.trailing,
    this.semanticLabel,
    this.padding = 24,
  });

  final String label;
  final VoidCallback? onTap;
  final Color background;
  final Color foreground;
  final double height;
  final double fontSize;
  final FontWeight weight;
  final IconData? trailing;
  final String? semanticLabel;
  final double padding;

  @override
  Widget build(BuildContext context) {
    return MyTournamentsPressable(
      onTap: onTap,
      label: semanticLabel ?? label,
      child: Container(
        height: height,
        alignment: Alignment.center,
        padding: EdgeInsets.symmetric(horizontal: padding),
        decoration: ShapeDecoration(
          color: background,
          shape: const StadiumBorder(),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                maxLines: 1,
                style: myTournamentsSora(
                  fontSize,
                  fontSize * 1.3,
                  weight,
                  foreground,
                  spacing: -0.2,
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 10),
                Icon(trailing, size: 24, color: foreground),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
