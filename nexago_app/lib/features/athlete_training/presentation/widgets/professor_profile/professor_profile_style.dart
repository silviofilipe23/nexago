import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';

/// Tipografia e tons do perfil do professor (proposta "Capa").
abstract final class ProfessorProfileStyle {
  ProfessorProfileStyle._();

  /// Sora com altura de linha em px, como no desenho. `even` divide a sobra
  /// da linha por igual em cima e embaixo.
  static TextStyle text(
    double size, {
    required double line,
    required Color color,
    FontWeight weight = FontWeight.w600,
    double spacing = 0,
  }) => AppTypography.soraRegular(
    fontSize: size,
    fontWeight: weight,
    letterSpacing: spacing,
    height: line / size,
    color: color,
  ).copyWith(leadingDistribution: TextLeadingDistribution.even);

  /// JetBrains Mono dos números grandes (nota, distância, preço).
  static TextStyle number(
    double size, {
    required double line,
    required Color color,
    FontWeight weight = FontWeight.w800,
    double spacing = 0,
  }) => AppTypography.mono(
    fontSize: size,
    fontWeight: weight,
    letterSpacing: spacing,
    height: line / size,
    color: color,
  ).copyWith(leadingDistribution: TextLeadingDistribution.even);

  /// Texto de apoio sobre superfície elevada (capa e folha): um degrau mais
  /// claro que o `onSurfaceMuted` do canvas.
  static Color support(AppThemeColors c) => c.onSurface.withValues(alpha: 0.72);

  /// Respiro da doca até a borda de baixo: logo acima da área segura, ou 16
  /// em aparelho sem ela.
  static double bottomGap(double safeBottom) =>
      safeBottom + 6 > 16 ? safeBottom + 6 : 16;
}

/// Título de seção ("Onde dá aula", "Particular").
class ProfessorProfileSectionTitle extends StatelessWidget {
  const ProfessorProfileSectionTitle(this.text, {super.key, this.top = 0});

  final String text;
  final double top;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, top, 20, 4),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: ProfessorProfileStyle.text(
            20,
            line: 26,
            weight: FontWeight.w800,
            spacing: -0.6,
            color: context.themeColors.onSurface,
          ),
        ),
      ),
    );
  }
}

/// Número grande em mono apertado (distância, preço).
class ProfessorProfileNumber extends StatelessWidget {
  const ProfessorProfileNumber(
    this.text, {
    super.key,
    required this.size,
    required this.line,
  });

  static const double _spacing = -3;

  final String text;
  final double size;
  final double line;

  @override
  Widget build(BuildContext context) {
    // Metade do `letterSpacing` negativo cai antes do primeiro algarismo: a
    // translação devolve o número à margem.
    return Transform.translate(
      offset: const Offset(-_spacing / 2, 0),
      child: Text(
        text,
        maxLines: 1,
        style: ProfessorProfileStyle.number(
          size,
          line: line,
          spacing: _spacing,
          color: context.themeColors.onSurface,
        ),
      ),
    );
  }
}
