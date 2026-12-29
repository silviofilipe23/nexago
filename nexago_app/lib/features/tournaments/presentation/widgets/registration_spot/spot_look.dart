import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../athlete/presentation/jogar/widgets/jogar_look.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';

/// Medidas e movimento do desenho "Vaga" (condições da inscrição) que não têm
/// token. As medidas do estojo são as da largura [caseContentWidth]; em outra
/// largura elas acompanham a escala de [scaleFor].
abstract final class SpotLook {
  SpotLook._();

  static const double margin = 16;
  static const double textInset = 20;

  /// Coluna de leitura no tablet: mais larga que isto a peça vira faixa.
  static const double columnWidth = 460;

  static const double caseRadius = 36;
  static const double caseInset = 18;
  static const double caseContentWidth = 322;
  static const double actionRadius = 22;
  static const double minTarget = ClassTicketLook.minTarget;

  static const Curve curve = ClassTicketLook.curve;
  static const Duration light = Duration(milliseconds: 260);
  static const Duration merge = Duration(milliseconds: 320);
  static const Duration land = Duration(milliseconds: 460);
  static const Duration spin = Duration(milliseconds: 900);

  static const double _minScale = 0.7;
  static const double _maxScale = 1.25;

  /// Quanto as peças do estojo crescem ou encolhem em [contentWidth].
  static double scaleFor(double contentWidth) =>
      (contentWidth / caseContentWidth).clamp(_minScale, _maxScale);

  /// O que está travado enquanto a resposta não chega.
  static const double lockedOpacity = 0.45;

  /// Corpo de texto e ícone sobre o laranja cheio.
  static const Color ink = ClassTicketLook.onTone;

  static Duration motion(BuildContext context, Duration d) =>
      ClassTicketLook.motion(context, d);

  /// A fonte do sistema, sem a redução geral do app: altura de peça que
  /// precisa caber o texto dela.
  static double systemScale(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(ClassTicketText.size(_probe)) /
      _probe;
  static const double _probe = 100;
}

/// As cores da vaga em cada tema. O disco claro e o lugar aceso são os mesmos
/// nos dois: muda o estojo em volta.
@immutable
class SpotPalette {
  const SpotPalette._({
    required this.isDark,
    required this.halo,
    required this.caseFill,
    required this.caseGlow,
    required this.caseEdgeTop,
    required this.caseEdge,
    required this.lip,
    required this.lipEdge,
    required this.caseShadow,
    required this.recess,
    required this.recessShade,
    required this.recessLight,
    required this.recessRing,
    required this.slotGlow,
    required this.discShadow,
    required this.plate,
    required this.plateEdge,
    required this.plateShadow,
    required this.text,
    required this.support,
    required this.quiet,
    required this.accent,
    required this.badge,
    required this.match,
    required this.pending,
    required this.error,
    required this.strip,
    required this.divider,
    required this.glass,
    required this.glassEdge,
  });

  factory SpotPalette.of(BuildContext context) {
    final colors = context.themeColors;
    return colors.isDark ? _dark(colors) : _light(colors);
  }

  final bool isDark;

  /// A luz do lugar vazio no fundo da tela.
  final Color halo;

  /// O estojo: o tampo, a luz que o lugar aceso joga nele, a borda e o lábio.
  final List<Color> caseFill;
  final Color caseGlow;
  final Color caseEdgeTop;
  final Color caseEdge;
  final Color lip;
  final Color lipEdge;
  final Color caseShadow;

  /// O que é cavado no estojo: o encaixe e a calha do dinheiro.
  final Color recess;
  final Color recessShade;
  final Color recessLight;
  final Color recessRing;
  final Color slotGlow;
  final Color discShadow;

  /// A parte do atleta, em relevo dentro da calha.
  final List<Color> plate;
  final Color plateEdge;
  final Color plateShadow;

  final Color text;
  final Color support;

  /// Rótulos pequenos.
  final Color quiet;
  final Color accent;

  /// O selo da variante, ao lado do passo.
  final Color badge;
  final Color match;
  final Color pending;
  final Color error;

  /// O pé do estojo, com a promessa.
  final Color strip;
  final Color divider;

  /// Botões neutros.
  final List<Color> glass;
  final Color glassEdge;

  static SpotPalette _dark(AppThemeColors c) => SpotPalette._(
    isDark: true,
    halo: AppColors.brand.withValues(alpha: 0.30),
    caseFill: const [Color(0xFF2E2B2B), Color(0xFF1C1A1B), Color(0xFF151415)],
    caseGlow: AppColors.brand.withValues(alpha: 0.26),
    caseEdgeTop: AppColors.white.withValues(alpha: 0.37),
    caseEdge: AppColors.white.withValues(alpha: 0.07),
    lip: const Color(0xFF0C0B0C),
    lipEdge: AppColors.white.withValues(alpha: 0.10),
    caseShadow: AppColors.black.withValues(alpha: 0.70),
    recess: const Color(0xFF090808),
    recessShade: AppColors.black.withValues(alpha: 0.95),
    recessLight: AppColors.white.withValues(alpha: 0.18),
    recessRing: AppColors.black.withValues(alpha: 0.60),
    slotGlow: AppColors.brand.withValues(alpha: 0.55),
    discShadow: AppColors.black.withValues(alpha: 0.70),
    plate: const [Color(0xFF4A4442), Color(0xFF332F2E)],
    plateEdge: AppColors.white.withValues(alpha: 0.30),
    plateShadow: AppColors.black.withValues(alpha: 0.60),
    text: c.onSurface,
    support: const Color(0xFFB8B8C0),
    quiet: const Color(0xFFA8A8B2),
    accent: const Color(0xFFFF9A63),
    badge: const Color(0xFFFF7B33),
    match: c.win,
    pending: c.pending,
    error: const Color(0xFFFF7A7E),
    strip: AppColors.black.withValues(alpha: 0.30),
    divider: AppColors.white.withValues(alpha: 0.14),
    glass: [
      AppColors.white.withValues(alpha: 0.13),
      AppColors.white.withValues(alpha: 0.07),
    ],
    glassEdge: AppColors.white.withValues(alpha: 0.12),
  );

  static const Color _warmShade = Color(0xFF4A2A10);

  static SpotPalette _light(AppThemeColors c) => SpotPalette._(
    isDark: false,
    halo: AppColors.brand.withValues(alpha: 0.16),
    caseFill: const [Color(0xFFFFFFFF), Color(0xFFFCFAF6), Color(0xFFF7F2EB)],
    caseGlow: AppColors.brand.withValues(alpha: 0.10),
    caseEdgeTop: c.onSurface.withValues(alpha: 0.08),
    caseEdge: c.onSurface.withValues(alpha: 0.10),
    lip: const Color(0xFFE6DDD0),
    lipEdge: c.onSurface.withValues(alpha: 0.10),
    caseShadow: _warmShade.withValues(alpha: 0.18),
    recess: const Color(0xFFE9E1D6),
    recessShade: _warmShade.withValues(alpha: 0.42),
    recessLight: AppColors.white.withValues(alpha: 0.95),
    recessRing: c.onSurface.withValues(alpha: 0.06),
    slotGlow: AppColors.brand.withValues(alpha: 0.42),
    discShadow: _warmShade.withValues(alpha: 0.42),
    plate: const [Color(0xFFFFFFFF), Color(0xFFFBF7F1)],
    plateEdge: c.onSurface.withValues(alpha: 0.08),
    plateShadow: _warmShade.withValues(alpha: 0.24),
    text: c.onSurface,
    support: const Color(0xFF57524D),
    quiet: const Color(0xFF5C5650),
    accent: c.brandText,
    badge: c.brandText,
    match: c.win,
    pending: c.pending,
    error: c.live,
    strip: _warmShade.withValues(alpha: 0.06),
    divider: c.onSurface.withValues(alpha: 0.16),
    glass: const [Color(0xFFFFFFFF), Color(0xFFF8F4ED)],
    glassEdge: c.onSurface.withValues(alpha: 0.14),
  );

  /// O fio de luz das peças em relevo.
  JogarEdgeLight edge(double radius, {Color? top, Color? bottom}) =>
      JogarEdgeLight(
        radius: BorderRadius.circular(radius),
        top: top ?? plateEdge,
        bottom: bottom ?? caseEdge,
        reach: radius,
      );

  static LinearGradient down(List<Color> colors, {List<double>? stops}) =>
      LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: colors,
        stops: stops,
      );
}
