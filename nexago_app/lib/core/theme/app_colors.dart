import 'package:flutter/material.dart';

/// Tokens NexaGO (design system 03 — Color).
abstract final class AppColors {
  AppColors._();

  // Brand — Orange
  static const Color brand = Color(0xFFFF6A1A);
  static const Color brandHover = Color(0xFFFF8A4A);
  static const Color brandPressed = Color(0xFFE5560E);

  // Laranja da marca como texto e ícone no tema claro (ver
  // `AppThemeColors.brandText`). O de cima dá 2,9:1 no branco.
  static const Color brandTextLight = Color(0xFFAE3A0A);

  // Surfaces — Dark (native)
  // Fundo das telas: quase preto, abaixo dos cards (`surfaceCard`,
  // `surfaceRaised`), para eles se destacarem por cima. Muda aqui e vale
  // para o tema escuro inteiro.
  static const Color canvas = Color(0xFF020203);
  static const Color surfaceCard = Color(0xFF0B0B0C);
  static const Color surfaceRaised = Color(0xFF131316);
  static const Color surfaceSheet = Color(0xFF1B1B1F);

  // Light mode canvas
  static const Color canvasLight = Color(0xFFFAF8F4);

  // Status & semantics
  static const Color live = Color(0xFFFF3B30);
  static const Color win = Color(0xFF2BD17E);
  static const Color pending = Color(0xFFF4C543);

  // Status no tema claro: o mesmo matiz escurecido para texto e ícone (ver
  // `AppThemeColors.win`). Os de cima somem no branco.
  static const Color winLight = Color(0xFF187345);
  static const Color liveLight = Color(0xFFB3261E);
  static const Color pendingLight = Color(0xFF845C00);

  // Tons por função da Início: azul para convite e social, roxo para
  // NexaSquad e nexaGO+. Cru para o escuro e fundos translúcidos; o "Light"
  // é o mesmo matiz escurecido para texto e ícone no tema claro.
  static const Color invite = Color(0xFF6CB8FF);
  static const Color squad = Color(0xFFB99CFF);
  static const Color inviteLight = Color(0xFF1F5FA8);
  static const Color squadLight = Color(0xFF5B3FA8);

  // Text
  static const Color onSurface = Color(0xFFF5F5F7);
  static const Color onSurfaceMuted = Color(0xFF9A9AA3);
  static const Color onSurfaceLight = Color(0xFF1C1C1E);
  static const Color onSurfaceMutedLight = Color(0xFF6A6A6A);

  static const Color white = Color(0xFFFFFFFF);
  static const Color black = Color(0xFF000000);
}
