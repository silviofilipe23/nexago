import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../athlete/presentation/widgets/class_ticket/class_ticket_look.dart';
import '../../../domain/makeup_stack.dart';

/// Medidas, cores e movimento do desenho "Turmas" (escolher reposição) que
/// não têm token. O que é igual ao bilhete da aula vem do [ClassTicketLook].
abstract final class MakeupLook {
  MakeupLook._();

  static const double margin = 16;
  static const double inset = 20;
  static const double radius = 24;
  static const double dateRadius = 16;

  /// Quanto cada cartão continua por baixo do seguinte.
  static const double tuck = 24;

  /// Quanto o vale continua por baixo da pilha.
  static const double voucherTuck = 28;

  static const Duration turn = Duration(milliseconds: 320);
  static const Duration swap = ClassTicketLook.swap;

  /// Texto sobre laranja, azul, verde e âmbar cheios.
  static const Color ink = ClassTicketLook.onTone;

  static const List<Color> voucher = [Color(0xFF7CC0FF), Color(0xFF62B0FA)];
  static const Color voucherTab = Color(0xFF72BAFF);
  static const Color voucherRail = Color(0x520A0A0A);
  static const Color onPin = AppColors.onSurface;

  static Color idleTab(AppThemeColors c) => c.isDark
      ? const Color(0xFF132A3E)
      : Color.alphaBlend(
          AppColors.invite.withValues(alpha: 0.22),
          c.surfaceCard,
        );
  static Color onIdleTab(AppThemeColors c) =>
      c.isDark ? const Color(0xFFA9D5FF) : c.onSurface;

  static Color queueFill(AppThemeColors c) => c.isDark
      ? const Color(0xFF1E1B12)
      : Color.alphaBlend(
          AppColors.pending.withValues(alpha: 0.18),
          c.surfaceCard,
        );

  static List<Color> plain(AppThemeColors c) => c.isDark
      ? const [Color(0xFF1E1E22), Color(0xFF131316)]
      : [c.surfaceCard, c.surfaceCard];

  static Color dashed(AppThemeColors c, double strength) =>
      c.onSurface.withValues(alpha: c.isDark ? strength : strength * 1.4);

  static LinearGradient down(List<Color> colors) => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: colors,
  );

  /// A hora em corpo de cartaz: já é enorme, e não cresce com a fonte do
  /// sistema.
  static TextStyle hour(double px, Color color) => ClassTicketText.sora(
    px,
    weight: FontWeight.w800,
    color: color,
    spacing: -px * 0.06,
    line: px * hourLine,
  ).copyWith(fontSize: px);
  static const double hourLine = 0.96;
}

/// O cartão de uma turma, na luz da hora da aula: igual nos dois temas.
@immutable
class MakeupPalette {
  const MakeupPalette._({
    required this.isBright,
    required this.fill,
    required this.orb,
    required this.isOrbHigh,
  });

  factory MakeupPalette.of(MakeupLight light) => switch (light) {
    MakeupLight.dawn => _dawn,
    MakeupLight.day => _day,
    MakeupLight.dusk => _dusk,
    MakeupLight.night => _night,
  };

  final bool isBright;
  final List<Color> fill;

  /// O sol (ou a lua) no canto.
  final List<Color> orb;
  final bool isOrbHigh;

  static const _dawn = MakeupPalette._(
    isBright: true,
    fill: [Color(0xFFFFE9D2), Color(0xFFF1E6DF), Color(0xFFE6E0E0)],
    orb: [Color(0xFFFFC192), Color(0xFFFFE0C6)],
    isOrbHigh: false,
  );
  static const _day = MakeupPalette._(
    isBright: true,
    fill: [Color(0xFFFFFFFF), Color(0xFFEDEDF2)],
    orb: [Color(0xFFFFDDB8), Color(0xFFFFF1E0)],
    isOrbHigh: true,
  );
  static const _dusk = MakeupPalette._(
    isBright: false,
    fill: [Color(0xFF3A2318), Color(0xFF241A18), Color(0xFF1B1819)],
    orb: [Color(0xFF74361A), Color(0xFF3A2118)],
    isOrbHigh: false,
  );
  static const _night = MakeupPalette._(
    isBright: false,
    fill: [Color(0xFF25252D), Color(0xFF17171C)],
    orb: [Color(0xFF3B3B46), Color(0xFF25252E)],
    isOrbHigh: true,
  );

  Color get ink => isBright ? MakeupLook.ink : AppColors.onSurface;
  Color get support =>
      isBright ? const Color(0xFF4C4C55) : const Color(0xFFC2C2CA);
  Color get rule => isBright
      ? AppColors.black.withValues(alpha: 0.16)
      : AppColors.white.withValues(alpha: 0.18);
  Color get edge =>
      isBright ? AppColors.white : AppColors.white.withValues(alpha: 0.14);
  Color get disc => isBright ? MakeupLook.ink : const Color(0xFF44444C);
  Color get win => isBright ? const Color(0xFF08693A) : AppColors.win;
  Color get pending => isBright ? const Color(0xFF7A4B00) : AppColors.pending;
  Color get chip => isBright
      ? const Color(0x120A0A0C)
      : AppColors.white.withValues(alpha: 0.09);
  Color get queuePanel => isBright
      ? const Color(0x24AA6E00)
      : AppColors.pending.withValues(alpha: 0.13);
  Color get waitingPanel => win.withValues(alpha: isBright ? 0.12 : 0.13);
  Color get dash => isBright
      ? const Color(0x730A0A0C)
      : AppColors.white.withValues(alpha: 0.4);
}
