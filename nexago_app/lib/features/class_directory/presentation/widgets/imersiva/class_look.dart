import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../athlete/presentation/jogar/widgets/jogar_look.dart';
import '../../../domain/class_directory.dart';
import '../class_directory_widgets.dart';

/// Medidas e cores do desenho "Imersiva" de Aulas e treinos que não têm token.
/// O que é igual à aba Jogar vem do [JogarLook].
abstract final class ClassLook {
  ClassLook._();

  /// Margem dos cards e das pílulas; o texto solto entra 4 a mais.
  static const double gutter = 16;
  static const double textInset = 20;

  static const double cardRadius = JogarLook.cardRadius;
  static const double footerRadius = 18;

  /// Movimento do desenho: `cubic-bezier(.2,.8,.2,1)`.
  static const Curve curve = Cubic(0.2, 0.8, 0.2, 1);

  /// Texto da linha de local sob o título, sobre a foto.
  static const Color onPhotoSoft = Color(0xFFE6DFDB);

  /// Texto de apoio: três pesos abaixo do principal, do mais forte ao mais
  /// fraco. No claro o cinza do tema já dá AA.
  static Color strong(AppThemeColors c) =>
      c.isDark ? const Color(0xFFE3E3E8) : c.onSurface;
  static Color quiet(AppThemeColors c) =>
      c.isDark ? const Color(0xFFB8B8C0) : c.onSurfaceMuted;
  static Color soft(AppThemeColors c) =>
      c.isDark ? const Color(0xFFA8A8B2) : c.onSurfaceMuted;

  /// Fundo do card, de cima para baixo.
  static List<Color> card(AppThemeColors c) => c.isDark
      ? const [Color(0xFF17171A), Color(0xFF111113)]
      : [c.surfaceCard, c.surfaceCard];

  /// Preenchimento neutro sobre um card.
  static Color fill(AppThemeColors c) =>
      c.onSurface.withValues(alpha: c.isDark ? 0.055 : 0.045);
  static Color fillEdge(AppThemeColors c) =>
      c.onSurface.withValues(alpha: c.isDark ? 0.04 : 0.06);

  /// Discos dos professores.
  static Color avatar(AppThemeColors c) =>
      c.isDark ? const Color(0xFF34343B) : c.surfaceRaised;

  /// Barra de vidro que se forma no topo.
  static Color bar(AppThemeColors c) =>
      c.isDark ? const Color(0xBD120A0E) : c.canvas.withValues(alpha: 0.84);
  static Color barLine(AppThemeColors c) =>
      c.onSurface.withValues(alpha: c.isDark ? 0.10 : 0.12);

  /// Folha de filtros: o corpo e o clarão do alto.
  static Color sheet(AppThemeColors c) =>
      c.isDark ? const Color(0xCC181618) : c.canvas.withValues(alpha: 0.88);
  static Color sheetGlow(AppThemeColors c) =>
      AppColors.white.withValues(alpha: c.isDark ? 0.07 : 0.60);
}

/// Cor da origem (arena, CT, professor) em cada papel do card.
@immutable
class ClassOriginTone {
  const ClassOriginTone._({
    required this.base,
    required this.ink,
    required this.mark,
  });

  factory ClassOriginTone.of(ClassProviderKind kind, AppThemeColors c) {
    final (dark, light, top) = switch (kind) {
      ClassProviderKind.arena => (
          const Color(0xFFFF7B33),
          AppColors.brandTextLight,
          AppColors.brandHover,
        ),
      ClassProviderKind.center => (
          const Color(0xFFBE9CFF),
          AppColors.squadLight,
          const Color(0xFFCDB2FF),
        ),
      ClassProviderKind.professor => (
          const Color(0xFF7DB0FF),
          AppColors.inviteLight,
          const Color(0xFF86B5FF),
        ),
    };
    final base = classProviderColor(kind);
    return ClassOriginTone._(
      base: base,
      ink: c.isDark ? dark : light,
      mark: [top, base],
    );
  }

  /// A cor crua: luz do card, fio, pé aceso.
  final Color base;

  /// Texto e ícone sobre as superfícies do tema.
  final Color ink;

  /// Degradê da marca cheia, de cima para baixo.
  final List<Color> mark;
}
