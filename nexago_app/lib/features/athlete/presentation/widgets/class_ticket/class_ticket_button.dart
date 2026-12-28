import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../arenas/presentation/widgets/pelada/sumula/sumula_pressable.dart';
import '../../jogar/widgets/jogar_look.dart';
import 'class_ticket_glyph.dart';
import 'class_ticket_look.dart';

/// Botão do bilhete: cheio na cor de [fill] ou, sem ela, neutro.
class ClassTicketButton extends StatelessWidget {
  const ClassTicketButton({
    super.key,
    required this.label,
    required this.onTap,
    this.fill,
    this.ink,
    this.glyph,
    this.glyphStroke = 2.8,
    this.height = ClassTicketLook.controlHeight,
    this.radius = ClassTicketLook.controlRadius,
    this.textSize = 16,
    this.padding = 12,
    this.isBusy = false,
    this.glow = false,
  });

  final String label;

  /// `null` enquanto uma resposta está a caminho.
  final VoidCallback? onTap;
  final Color? fill;
  final Color? ink;
  final ClassTicketGlyph? glyph;
  final double glyphStroke;
  final double height;
  final double radius;
  final double textSize;
  final double padding;

  /// Esta é a resposta a caminho: o ícone dá lugar ao giro.
  final bool isBusy;

  /// A sombra na cor do botão, para a ação principal.
  final bool glow;

  static const double _glyphSize = 20;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final color = ink ?? colors.onSurface;
    final child = _surface(
      colors,
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isBusy || glyph != null) ...[
            _leading(color),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: ClassTicketText.sora(
                textSize,
                weight: fill == null ? FontWeight.w700 : FontWeight.w800,
                color: color,
                spacing: -0.4,
              ),
            ),
          ),
        ],
      ),
    );
    final tap = onTap;
    if (tap == null) {
      return Semantics(button: true, enabled: false, child: child);
    }
    return SumulaPressable(
      label: label,
      radius: radius,
      onTap: tap,
      child: child,
    );
  }

  Widget _leading(Color color) {
    final shape = glyph;
    if (isBusy || shape == null) {
      return SizedBox.square(
        dimension: _glyphSize - 2,
        child: CircularProgressIndicator(strokeWidth: 2.4, color: color),
      );
    }
    return ClassTicketIcon(
      shape,
      size: _glyphSize,
      color: color,
      stroke: glyphStroke,
    );
  }

  Widget _surface(AppThemeColors colors, Widget child) {
    final corners = BorderRadius.circular(radius);
    final solid = fill;
    return CustomPaint(
      foregroundPainter: JogarEdgeLight(
        radius: corners,
        top: AppColors.white.withValues(
          alpha: solid != null
              ? 0.40
              : colors.isDark
              ? 0.20
              : 0,
        ),
        bottom: solid != null
            ? AppColors.white.withValues(alpha: 0)
            : colors.onSurface.withValues(alpha: 0.06),
        reach: radius,
      ),
      child: Container(
        constraints: BoxConstraints(minHeight: height),
        padding: EdgeInsets.symmetric(horizontal: padding, vertical: 6),
        decoration: BoxDecoration(
          color: solid ?? ClassTicketLook.control(colors),
          borderRadius: corners,
          boxShadow: solid != null && glow
              ? [
                  BoxShadow(
                    color: solid.withValues(alpha: colors.isDark ? 0.7 : 0.45),
                    offset: const Offset(0, 9),
                    blurRadius: 20,
                    spreadRadius: -10,
                  ),
                ]
              : null,
        ),
        child: child,
      ),
    );
  }
}

/// Botão redondo ou quadrado só de ícone.
class ClassTicketIconButton extends StatelessWidget {
  const ClassTicketIconButton({
    super.key,
    required this.label,
    required this.glyph,
    required this.onTap,
    this.size = ClassTicketLook.controlHeight,
    this.radius = ClassTicketLook.controlRadius,
    this.stroke = 2,
  });

  /// O que o leitor de tela diz.
  final String label;
  final ClassTicketGlyph glyph;
  final VoidCallback onTap;
  final double size;
  final double radius;
  final double stroke;

  @override
  Widget build(BuildContext context) => SumulaPressable(
    label: label,
    radius: radius,
    onTap: onTap,
    child: ClassTicketDisc(
      size: size,
      radius: radius,
      child: ClassTicketIcon(
        glyph,
        size: 22,
        color: context.themeColors.onSurface,
        stroke: stroke,
      ),
    ),
  );
}

/// O vidro redondo dos atalhos e do botão de voltar.
class ClassTicketDisc extends StatelessWidget {
  const ClassTicketDisc({
    super.key,
    required this.size,
    required this.child,
    this.radius = 999,
  });

  final double size;
  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final corners = BorderRadius.circular(radius);
    Color light(double alpha) => AppColors.white.withValues(alpha: alpha);
    return CustomPaint(
      foregroundPainter: JogarEdgeLight(
        radius: corners,
        top: colors.isDark
            ? light(0.36)
            : colors.onSurface.withValues(alpha: 0.08),
        bottom: colors.isDark
            ? light(0.11)
            : colors.onSurface.withValues(alpha: 0.14),
        reach: size / 2,
      ),
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: corners,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors.isDark
                ? [light(0.19), light(0.08)]
                : [colors.surfaceCard, colors.surfaceCard],
          ),
        ),
        child: child,
      ),
    );
  }
}
