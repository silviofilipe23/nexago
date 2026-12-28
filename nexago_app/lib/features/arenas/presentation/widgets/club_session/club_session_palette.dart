import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';

/// Cores sobre a foto e na barra condensada: escuras nos dois temas.
abstract final class ClubSessionStageColors {
  static const Color ground = AppColors.canvas;
  static const Color ink = AppColors.onSurface;
  static const Color softInk = Color(0xFFD0CCCA);
  static const Color eyebrow = Color(0xFFFF7B33);
  static const Color mutedCount = Color(0xFFB4B4BD);

  /// Vidro do Voltar e da pílula do tempo.
  static const Color glass = Color(0x8F14100F);
  static const Color backInBar = Color(0x1FFFFFFF);
}

/// Cores da folha, do tabuleiro, da cápsula e da folha de sair, que seguem o
/// tema.
class ClubSessionPalette {
  const ClubSessionPalette._(this._colors);

  factory ClubSessionPalette.of(BuildContext context) =>
      ClubSessionPalette._(context.themeColors);

  final AppThemeColors _colors;

  bool get isDark => _colors.isDark;

  Color _pick(int dark, int light) => Color(isDark ? dark : light);

  Color get ink => _colors.onSurface;
  Color get softInk => _pick(0xFFC9C9D1, 0xFF3F3F44);
  Color get muted => _pick(0xFFA4A4AE, 0xFF5C5C5C);
  /// No escuro, um tom acima do laranja da marca: a luz ambiente da folha é
  /// laranja e tiraria o contraste do cru.
  Color get brandText =>
      isDark ? ClubSessionStageColors.eyebrow : _colors.brandText;
  Color get win => _colors.win;
  Color get pending => _colors.pending;
  Color get live => _colors.live;

  // Folha.
  Color get sheetTop => _pick(0xFF17161A, 0xFFFFFFFF);
  Color get sheetBottom => _pick(0xFF0F0F12, 0xFFF6F2EC);
  Color get sheetEdge => _pick(0x4DFFD6BE, 0xFFFFFFFF);
  Color get sheetShadow => _pick(0xCC000000, 0x59000000);

  Color get glowJoin => _pick(0x38FF7828, 0x2EFF7828);
  Color get glowIn => _pick(0x332BD17E, 0x2E2BD17E);
  List<Color> get glowFull => isDark
      ? const [Color(0x42D9A08B), Color(0x388FB0C9), Color(0x42A9BC84)]
      : const [Color(0x4DD9A08B), Color(0x428FB0C9), Color(0x4DA9BC84)];

  // Poço: cavado na folha.
  Color get well => _pick(0xFF060608, 0xFFE7E1D8);
  Color get wellShade => _pick(0xF2000000, 0x4D3A2E22);
  Color get wellRim => _pick(0x21FFFFFF, 0xFFFFFFFF);
  Color get wellMark => _pick(0xFF6E6E78, 0xFF756F66);
  Color get slotNumber => _pick(0xFF93939D, 0xFF66625C);
  Color get slotLabel => _pick(0xFFF0F0F3, 0xFF1C1C1E);
  Color get freeLabel => _pick(0xFF9A9AA3, 0xFF5C5C5C);

  // Ficha: encaixada no poço.
  Color get tokenShadow => _pick(0xE6000000, 0x59000000);
  Color get takenToken => _pick(0xFF34343B, 0xFFC9C2B7);
  Color get takenMark => _pick(0xFFA4A4AE, 0xFF57534C);

  /// O disco do check fica recortado da folha.
  Color get badgeGap => _pick(0xFF111114, 0xFFFBF9F6);

  static const Color tokenInk = Color(0xFF131110);
  static const Color myToken = Color(0xFFFF7A2E);
  static const Color onWin = Color(0xFF04150C);
  static const Color onPending = Color(0xFF1F1700);

  static const List<Color> tokens = [
    Color(0xFFD9A08B),
    Color(0xFF8FB0C9),
    Color(0xFFD6BE8A),
    Color(0xFF93B59A),
    Color(0xFFC99AA8),
    Color(0xFFA3A9CF),
    Color(0xFF7FB3AF),
    Color(0xFFC7AE98),
    Color(0xFFA9BC84),
    Color(0xFFB4B2B0),
    Color(0xFFD18F7C),
    Color(0xFF86A3BE),
    Color(0xFFCDB07C),
    Color(0xFF9DB8A8),
    Color(0xFFBF98B4),
    Color(0xFF99AFC0),
  ];

  // Selos do cabeçalho da lista.
  static const Color inBadge = Color(0xFF064E3B);
  static const Color onInBadge = Color(0xFFA7F3D0);
  Color get dangerFill => _pick(0xFF4A1916, 0xFFFBE1DD);
  Color get onDanger => _pick(0xFFFFB3AD, 0xFFA3221A);

  // Balão: escuro nos dois temas, como a barra.
  static const Color balloon = Color(0xFF2A2A31);
  static const Color balloonInk = AppColors.onSurface;
  static const Color balloonSoft = Color(0xFFC2C2CB);

  // Quadras.
  Color get court => _pick(0xFF1D1B1C, 0xFFFFFFFF);
  Color get courtEdge => _pick(0xFF4A4644, 0xFFCFC7BB);
  Color get courtLine => _pick(0xFF6B625C, 0xFFB5AB9D);
  static const Color courtNet = Color(0xFFFF8640);

  // Cápsula.
  Color get dockVeil => _pick(0xFF09090B, 0xFFF6F2EC);
  Color get dockGlass => _pick(0xB81C1819, 0xD9FFFFFF);
  Color get dockCaption => _pick(0xFFCFCAC7, 0xFF57534C);
  Color get quietButton => _pick(0x1FFFFFFF, 0x12000000);
  Color get sunken => _pick(0x9E040406, 0xFFE2DBD0);
  Color get onSunken => _pick(0xFFC4C4CC, 0xFF57534C);

  static const List<Color> cta = [Color(0xFFFF8640), AppColors.brand];
  static const Color ctaGlow = Color(0x8CFF6A1A);
  static const Color onCta = Color(0xFF1A0700);

  // Folha de sair.
  Color get leaveTop => _pick(0xFF222227, 0xFFFFFFFF);
  Color get leaveBottom => _pick(0xFF1B1B1F, 0xFFF9F6F1);
  Color get leaveEdge => _pick(0x47FFFFFF, 0xFFFFFFFF);
  Color get leaveInset => _pick(0xFF111114, 0xFFECE7DE);
  Color get leaveBack => _pick(0xFF34343B, 0xFFE6E0D6);
  Color get handle => _pick(0x47FFFFFF, 0x33000000);
}
