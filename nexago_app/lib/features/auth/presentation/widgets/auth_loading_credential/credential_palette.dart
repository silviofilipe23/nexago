import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';

/// Cores da credencial. O laranja é o miolo da peça, só aparece na borda.
@immutable
class CredentialPalette {
  const CredentialPalette._({
    required this.canvas,
    required this.surface,
    required this.rim,
    required this.rimLight,
    required this.shell,
    required this.watermark,
    required this.watermarkLine,
    required this.slotLip,
    required this.pending,
    required this.active,
    required this.missed,
    required this.ring,
    required this.recess,
    required this.recessShade,
    required this.recessLip,
    required this.silhouette,
    required this.badge,
    required this.text,
    required this.textDim,
    required this.textSoft,
  });

  factory CredentialPalette.of(Brightness brightness) =>
      brightness == Brightness.dark ? _dark : _light;

  static const _dark = CredentialPalette._(
    canvas: AppColors.canvas,
    surface: Color(0xFF17171A),
    rim: Color(0x1CFFFFFF),
    rimLight: Color(0x33FFFFFF),
    shell: Color(0xFF2A2A30),
    watermark: Color(0x06FFFFFF),
    watermarkLine: Color(0x0AFFFFFF),
    slotLip: Color(0x29FFFFFF),
    pending: Color(0xFF8E8E98),
    active: Color(0xFFFF7B33),
    missed: AppColors.pending,
    ring: Color(0x2EFFFFFF),
    recess: AppColors.surfaceCard,
    recessShade: Color(0xB3000000),
    recessLip: Color(0x1AFFFFFF),
    silhouette: Color(0x21FFFFFF),
    badge: Color(0xFF2C2C33),
    text: AppColors.onSurface,
    textDim: Color(0xA8F5F5F7),
    textSoft: Color(0xFFB8B8C0),
  );

  static const _light = CredentialPalette._(
    canvas: AppColors.canvasLight,
    surface: AppColors.white,
    rim: Color(0x29000000),
    rimLight: Color(0x00000000),
    shell: Color(0xFFD2CCC2),
    watermark: Color(0x05000000),
    watermarkLine: Color(0x0D000000),
    slotLip: Color(0x29000000),
    pending: Color(0xFF85858E),
    active: AppColors.brandPressed,
    missed: AppColors.pendingLight,
    ring: Color(0x33000000),
    recess: Color(0xFFEDE9E2),
    recessShade: Color(0x33000000),
    recessLip: Color(0x14000000),
    silhouette: Color(0x2E000000),
    badge: Color(0xFFE4DFD6),
    text: AppColors.onSurfaceLight,
    textDim: Color(0xB31C1C1E),
    textSoft: Color(0xFF5C5C62),
  );

  /// Fundo da tela, visto também pelos cortes da peça.
  final Color canvas;
  final Color surface;

  /// O fio em volta da peça e o realce de luz no topo.
  final Color rim;
  final Color rimLight;

  /// As faces de fora da espessura.
  final Color shell;
  final Color watermark;
  final Color watermarkLine;
  final Color slotLip;

  final Color pending;
  final Color active;
  final Color missed;

  final Color ring;
  final Color recess;
  final Color recessShade;
  final Color recessLip;
  final Color silhouette;
  final Color badge;

  final Color text;
  final Color textDim;
  final Color textSoft;
}
