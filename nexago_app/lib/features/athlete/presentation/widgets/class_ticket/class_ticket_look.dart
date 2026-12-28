import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_text_scaler.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../class_directory/presentation/widgets/palco/palco_look.dart';
import '../../../domain/agenda/class_ticket_models.dart';

/// Medidas, cores e movimento do desenho "Ingresso" (detalhe da aula) que não
/// têm token. O que é igual ao Palco vem do [PalcoLook].
abstract final class ClassTicketLook {
  ClassTicketLook._();

  static const double margin = PalcoLook.gutter;

  /// Texto solto no bilhete, e o que preenche de borda a borda.
  static const double textInset = 20;
  static const double blockInset = 16;

  /// No verso, os cartões entram [backInset] e o texto, mais [backTextInset].
  static const double backInset = 12;
  static const double backTextInset = textInset - backInset;

  static const double radius = 24;
  static const double notch = 11;
  static const double fold = 48;
  static const double bandHeight = 40;
  static const double stubHeight = 164;
  static const double controlRadius = 18;
  static const double controlHeight = 56;

  static const double minTarget = PalcoLook.minTarget;

  static const Curve curve = PalcoLook.curve;
  static const Duration flip = Duration(milliseconds: 320);
  static const Duration swap = Duration(milliseconds: 280);
  static const Duration pulse = Duration(milliseconds: 300);

  static Duration motion(BuildContext context, Duration d) =>
      PalcoLook.motion(context, d);

  /// Fonte do sistema acima da qual o que está lado a lado vai um embaixo do
  /// outro, para não cortar nomes.
  static const double _largeText = 1.3;
  static bool isLargeText(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(1) > _largeText;

  /// Texto escuro sobre laranja, âmbar, vermelho e as cores do plano.
  static const Color onTone = PalcoLook.onTone;
  static const Color onWin = PalcoLook.onWin;
  static const Color onInvite = Color(0xFF06131F);

  /// Sobre a foto, igual nos dois temas.
  static const Color onPhoto = AppColors.white;
  static const Color onPhotoSoft = Color(0xFFE9E4E1);
  static const Color onPhotoOff = Color(0xFFA8A8B2);

  static Color support(AppThemeColors c) => PalcoLook.support(c);
  static Color quiet(AppThemeColors c) => PalcoLook.quiet(c);

  /// Tons claros do desenho; no tema claro, os tons legíveis do app.
  static Color credit(AppThemeColors c) =>
      c.isDark ? const Color(0xFF8CC8FF) : c.invite;
  static Color positive(AppThemeColors c) =>
      c.isDark ? const Color(0xFF4FDD97) : c.win;
  static Color accent(AppThemeColors c) =>
      c.isDark ? const Color(0xFFFF8A4D) : c.brandText;

  /// Os furinhos do picote: deixam ver o fundo, ou só o sugerem no claro.
  static Color perforation(AppThemeColors c) =>
      c.isDark ? c.canvas : c.onSurface.withValues(alpha: 0.22);

  /// Papel da frente e do verso, de cima para o picote.
  static List<Color> front(AppThemeColors c) => c.isDark
      ? const [Color(0xFF202024), Color(0xFF19191C)]
      : [c.surfaceCard, c.surfaceCard];
  static List<Color> back(AppThemeColors c) => c.isDark
      ? const [Color(0xFF232327), Color(0xFF19191C)]
      : [c.surfaceCard, c.surfaceCard];

  /// Botão neutro e a linha que chama para o verso.
  static Color control(AppThemeColors c) =>
      c.onSurface.withValues(alpha: c.isDark ? 0.12 : 0.07);
  static Color panel(AppThemeColors c) =>
      c.onSurface.withValues(alpha: c.isDark ? 0.06 : 0.04);

  static ClassTicketPalette palette(AppThemeColors c, ClassTicketTone tone) {
    Color stub(Color dark, [Color? light]) => c.isDark
        ? dark
        : Color.alphaBlend(
            (light ?? c.onSurface).withValues(alpha: light == null ? 0.04 : .1),
            c.surfaceCard,
          );
    return switch (tone) {
      ClassTicketTone.waiting => ClassTicketPalette(
        band: AppColors.pending,
        onBand: onTone,
        halo: 0.17,
        stub: stub(const Color(0xFF1B1B1F)),
      ),
      ClassTicketTone.confirmed => ClassTicketPalette(
        band: AppColors.win,
        onBand: onWin,
        halo: 0.20,
        stub: stub(const Color(0xFF14251C), AppColors.win),
      ),
      ClassTicketTone.checkIn => ClassTicketPalette(
        band: AppColors.brand,
        onBand: onTone,
        halo: 0.26,
        stub: stub(const Color(0xFF2B1A12), AppColors.brand),
      ),
      ClassTicketTone.away => ClassTicketPalette(
        band: const Color(0xFF4A2427),
        onBand: const Color(0xFFFFC2C4),
        halo: c.isDark ? 0.30 : 0.12,
        stub: stub(const Color(0xFF1B1B1F)),
      ),
      ClassTicketTone.canceled => ClassTicketPalette(
        band: const Color(0xFFFF5A5F),
        onBand: onTone,
        halo: 0.07,
        stub: stub(const Color(0xFF141416)),
      ),
      ClassTicketTone.neutral => ClassTicketPalette(
        band: const Color(0xFF3A3A42),
        onBand: AppColors.onSurface,
        halo: c.isDark ? 0.20 : 0.10,
        stub: stub(const Color(0xFF1B1B1F)),
      ),
    };
  }
}

/// As cores de um momento da aula.
@immutable
class ClassTicketPalette {
  const ClassTicketPalette({
    required this.band,
    required this.onBand,
    required this.halo,
    required this.stub,
  });

  final Color band;
  final Color onBand;

  /// Opacidade do clarão atrás do bilhete.
  final double halo;
  final Color stub;
}

/// O texto do bilhete, escrito com as medidas do desenho.
abstract final class ClassTicketText {
  ClassTicketText._();

  /// O corpo que sai com [px] na tela: desfaz a redução geral do app
  /// ([AppTextScaler]), que não toca no que já está no piso dela.
  static double size(double px) =>
      px <= AppTextScaler.defaultFloor ? px : px / AppTextScaler.defaultFactor;

  static TextStyle sora(
    double px, {
    FontWeight weight = FontWeight.w700,
    Color? color,
    double spacing = 0,
    double? line,
  }) => AppTypography.soraRegular(
    fontSize: size(px),
    fontWeight: weight,
    color: color,
    letterSpacing: spacing,
    height: line == null ? null : line / px,
  );

  /// O rótulo monoespaçado em caixa alta.
  static TextStyle mono(double px, {Color? color, double? line}) =>
      AppTypography.mono(
        fontSize: size(px),
        color: color,
        letterSpacing: px * _tracking,
        height: line == null ? null : line / px,
      ).copyWith(wordSpacing: px * _monoSpace);

  static const double _tracking = 0.08;

  /// O espaço da monoespaçada é largo demais entre palavras curtas.
  static const double _monoSpace = -0.2;
}
