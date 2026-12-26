import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/team_profile/team_profile_insights.dart';

/// Cores da capa: ela é sempre escura, nos dois temas.
abstract final class TeamProfileStageColors {
  static const Color ground = AppColors.canvas;
  static const Color ink = AppColors.onSurface;
  static const Color softInk = Color(0xFFC9C9D0);
  static const Color glass = Color(0x8C28282E);

  static const Color gold = Color(0xFFFFD700);
  static const Color silver = Color(0xFFE8ECF4);
  static const Color bronze = Color(0xFFE8A05A);

  /// O `#N`: metal no pódio, branco fora dele.
  static Color rank(int rank) => switch (rank) {
    1 => gold,
    2 => silver,
    3 => bronze,
    _ => ink,
  };
}

/// Cores da folha e da doca, que seguem o tema.
class TeamProfilePalette {
  const TeamProfilePalette._(this._colors);

  factory TeamProfilePalette.of(BuildContext context) =>
      TeamProfilePalette._(context.themeColors);

  final AppThemeColors _colors;

  bool get _isDark => _colors.isDark;

  Color get sheet => _isDark ? _colors.surfaceRaised : _colors.surfaceCard;
  Color get ink => _colors.onSurface;
  Color get muted => _colors.onSurfaceMuted;
  Color get softInk =>
      _isDark ? TeamProfileStageColors.softInk : const Color(0xFF4A4A4F);

  Color get handle =>
      _isDark ? const Color(0xFF5A5A64) : const Color(0xFFB4AFA7);
  Color get track => _isDark ? const Color(0xFF1F1F24) : _colors.surfaceRaised;
  Color get thumb => _isDark ? const Color(0xFF3A3A43) : AppColors.white;
  Color get tabInk =>
      _isDark ? const Color(0xFFA6A6B0) : _colors.onSurfaceMuted;

  /// Botão sem destaque da doca.
  Color get quiet => _isDark ? const Color(0xFF2C2C33) : _colors.surfaceSheet;

  /// Laranja para texto sobre a folha.
  Color get accent => _isDark ? AppColors.brandHover : _colors.brandText;

  Color get win => _colors.win;
  Color get loss => _isDark ? _lossTone : _colors.live;

  /// Traço do gráfico.
  Color get line => _isDark ? const Color(0xFF4A4A54) : const Color(0xFFC9C4BC);

  static const Color _lossTone = Color(0xFFFF6B61);

  /// O quadrinho do último jogo, cheio, e o dos anteriores, translúcido.
  ({Color fill, Color ink}) result({required bool won, required bool isLast}) {
    if (isLast) {
      return (fill: won ? AppColors.win : _lossTone, ink: AppColors.canvas);
    }
    if (!_isDark) {
      return (
        fill: (won ? AppColors.win : AppColors.live).withValues(alpha: 0.12),
        ink: won ? win : loss,
      );
    }
    return won
        ? (fill: const Color(0xFF17321F), ink: win)
        : (fill: const Color(0xFF3A1B1A), ink: const Color(0xFFFF7A71));
  }

  /// Ouro no título, prata na final, bronze na semifinal.
  Color stage(TeamCampaignStage stage) => switch (stage) {
    TeamCampaignStage.champion => gold,
    TeamCampaignStage.finalist =>
      _isDark ? TeamProfileStageColors.silver : const Color(0xFF566074),
    TeamCampaignStage.semi =>
      _isDark ? TeamProfileStageColors.bronze : const Color(0xFF93501B),
    _ => muted,
  };

  Color get gold => _isDark ? TeamProfileStageColors.gold : _colors.pending;

  static const _initialsDark = [
    (fill: Color(0xFF3B2417), ink: Color(0xFFFFA873)),
    (fill: Color(0xFF1B2C3D), ink: Color(0xFF8CC8FF)),
    (fill: Color(0xFF17321F), ink: Color(0xFF5BE09B)),
    (fill: Color(0xFF372F16), ink: Color(0xFFF4C543)),
  ];
  static const _initialsLight = [
    (fill: Color(0xFFFBE3D3), ink: Color(0xFF9A3409)),
    (fill: Color(0xFFDCEBFA), ink: Color(0xFF1F5FA8)),
    (fill: Color(0xFFD8F2E2), ink: Color(0xFF14653C)),
    (fill: Color(0xFFF8ECC6), ink: Color(0xFF6F4D00)),
  ];

  /// Avatar sem foto: um tom por posição no elenco.
  ({Color fill, Color ink}) initials(int index) {
    final tones = _isDark ? _initialsDark : _initialsLight;
    return tones[index % tones.length];
  }
}
