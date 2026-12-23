import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/enrolled_album/enrolled_album_view.dart';

/// Cores do Álbum resolvidas pelo tema. Laranja só no botão do polegar.
@immutable
class AlbumPalette {
  const AlbumPalette._(this._colors);

  factory AlbumPalette.of(BuildContext context) =>
      AlbumPalette._(context.themeColors);

  final AppThemeColors _colors;

  static const _mineDark = Color(0xFF2A2A30);
  static const _softDark = Color(0xFFC2C2CA);
  static const _softLight = Color(0xFF4A4A4F);
  static const _pillSoftDark = Color(0xFF3A3A41);
  static const _pillSoftLight = Color(0xFFD0D0D6);

  bool get isDark => _colors.isDark;

  Color get canvas => _colors.canvas;

  /// Bloco fechado e bloco aberto.
  Color get tile => isDark ? _colors.surfaceRaised : _colors.surfaceCard;

  /// Bloco de quem olha e linha ativa da folha "Categorias".
  Color get tileMine => isDark ? _mineDark : _colors.surfaceSheet;

  /// Disco do avatar sem foto, trilho do controle e botão dentro do bloco.
  Color get disc => isDark ? _colors.surfaceSheet : _colors.surfaceRaised;
  Color get discBorder => _colors.onSurface.withValues(alpha: 0.12);

  /// Disco de quem olha: invertido, para ele se achar na grade.
  Color get viewerDisc => _colors.onSurface;
  Color get viewerDiscInk => _colors.canvas;

  /// Contorno tracejado e discos vazios da vaga.
  Color get slotBorder => _colors.onSurface.withValues(alpha: 0.22);
  Color get slotDisc => _colors.onSurface.withValues(alpha: 0.05);

  Color get ink => _colors.onSurface;

  /// Texto de apoio legível (segunda linha, elenco).
  Color get inkSoft => isDark ? _softDark : _softLight;
  Color get inkMuted => _colors.onSurfaceMuted;

  Color get warning => _colors.pending;
  Color get canEnter => _colors.win;

  /// Pílula da categoria ativa no trilho e selo "Sua dupla".
  Color get pill => _colors.onSurface;
  Color get pillInk => _colors.canvas;
  Color get pillInkSoft => isDark ? _pillSoftDark : _pillSoftLight;

  /// Base do polegar e folha.
  Color get dock => _colors.surfaceCard;
  Color get sheet => _colors.surfaceSheet;
  Color get hairline => _colors.onSurface.withValues(alpha: 0.08);

  Color tone(EnrolledAlbumTone tone) => switch (tone) {
    EnrolledAlbumTone.muted => inkSoft,
    EnrolledAlbumTone.warning => warning,
  };
}
