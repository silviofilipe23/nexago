import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';

/// Cores sobre a capa: ela é sempre escura, nos dois temas.
abstract final class PublicProfileStageColors {
  static const Color ground = AppColors.canvas;
  static const Color ink = AppColors.onSurface;
  static const Color softInk = Color(0xFFD5D5DB);
  static const Color pillLabel = Color(0xFFC9C9D0);
  static const Color glass = Color(0x8028282E);
  static const Color chip = Color(0x29F5F5F7);
  static const Color stackBorder = Color(0xFF0B0B0C);

  static const Color _gold = Color(0xFFFFD700);
  static const Color _silver = Color(0xFFE8ECF4);
  static const Color _bronze = Color(0xFFE8A05A);

  /// O `#N` do ranking: metal no pódio, branco fora dele.
  static Color rank(int rank) => switch (rank) {
        1 => _gold,
        2 => _silver,
        3 => _bronze,
        _ => ink,
      };

  static const _initials = [
    (fill: Color(0xFF4A2A18), ink: Color(0xFFFFB48A)),
    (fill: Color(0xFF1F3548), ink: Color(0xFF9BD0FF)),
    (fill: Color(0xFF1B3C27), ink: Color(0xFF7BE6AE)),
  ];

  /// Avatar sem foto: um tom por posição na lista.
  static ({Color fill, Color ink}) initials(int index) =>
      _initials[index % _initials.length];
}

/// Cores da folha e da doca, que seguem o tema.
class PublicProfilePalette {
  const PublicProfilePalette._(this._colors);

  factory PublicProfilePalette.of(BuildContext context) =>
      PublicProfilePalette._(context.themeColors);

  final AppThemeColors _colors;

  bool get _isDark => _colors.isDark;

  Color get sheet => _isDark ? _colors.surfaceRaised : _colors.surfaceCard;
  Color get sheetEdge =>
      _isDark ? const Color(0x21F5F5F7) : const Color(0x14000000);
  Color get ink => _colors.onSurface;
  Color get onInk => _colors.canvas;
  Color get muted => _colors.onSurfaceMuted;
  Color get softInk =>
      _isDark ? PublicProfileStageColors.softInk : const Color(0xFF3F3F44);

  Color get handle =>
      _isDark ? const Color(0xFF5A5A64) : const Color(0xFFB4AFA7);
  Color get track => tile;
  Color get thumb => _isDark ? const Color(0xFF3A3A43) : AppColors.white;

  /// Cartão sobre a folha, e o cartão em destaque (esporte principal).
  Color get tile => _isDark ? const Color(0xFF1F1F24) : _colors.surfaceRaised;
  Color get tileStrong =>
      _isDark ? const Color(0xFF2E2E35) : _colors.surfaceSheet;
  Color get tileMuted => _isDark ? const Color(0xFFA6A6B0) : _onTileLight;
  Color get divider =>
      _isDark ? const Color(0xFF2E2E35) : const Color(0xFFD9D4CC);

  /// O cinza do tema claro fica em 4,3:1 sobre o cartão; este passa de 5:1.
  static const Color _onTileLight = Color(0xFF5C5C5C);

  /// Segmento apagado da barra de nível e ponto apagado das peladas.
  Color get off => _isDark ? const Color(0xFF4A4A54) : const Color(0xFFC9C4BC);

  Color get win => _colors.win;
  Color get loss => _isDark ? lossFill : _colors.live;

  /// Fundos cheios, com letra escura por cima: iguais nos dois temas.
  static const Color winFill = AppColors.win;
  static const Color lossFill = Color(0xFFFF6B61);
  static const Color onFill = AppColors.canvas;

  ({Color fill, Color ink}) place(int place) => switch (place) {
        1 => (
            fill: AppColors.pending,
            ink: _isDark ? AppColors.pending : const Color(0xFF7A5A00),
          ),
        2 => (
            fill: const Color(0xFFC9CED6),
            ink: _isDark ? const Color(0xFFC9CED6) : const Color(0xFF5A6270),
          ),
        3 => (
            fill: const Color(0xFFD08A4E),
            ink: _isDark ? const Color(0xFFD08A4E) : const Color(0xFF8A4A1F),
          ),
        _ => (fill: off, ink: muted),
      };

  /// Destaque eleito por votação.
  ({Color fill, Color ink}) get award =>
      (fill: AppColors.squad, ink: _colors.squad);

  static const _initialsLight = [
    (fill: Color(0xFFFBE3D3), ink: Color(0xFF9A3409)),
    (fill: Color(0xFFDCEBFA), ink: Color(0xFF1F5FA8)),
    (fill: Color(0xFFD8F2E2), ink: Color(0xFF14653C)),
  ];

  ({Color fill, Color ink}) initials(int index) => _isDark
      ? PublicProfileStageColors.initials(index)
      : _initialsLight[index % _initialsLight.length];

  /// Sombra do conteúdo que passa por baixo das abas.
  Color get contentShade =>
      _isDark ? const Color(0x80020203) : const Color(0x1F000000);

  /// Vidro da doca.
  Color get dockGlass =>
      _isDark ? const Color(0x6B4A4A54) : const Color(0xB8F0EDE8);
  Color get dockEdge =>
      _isDark ? const Color(0x29F5F5F7) : const Color(0x1F000000);
}
