import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/notification_triage/notification_triage.dart';

/// As cores de um cartão do baralho.
@immutable
class TriageDeckPalette {
  const TriageDeckPalette({
    required this.surface,
    required this.ink,
    required this.muted,
    required this.accent,
    required this.primaryFill,
    required this.primaryInk,
    required this.secondaryFill,
    required this.veil,
    this.veilStrength = 1,
  });

  final Color surface;
  final Color ink;

  /// Corpo e hora.
  final Color muted;

  /// Ícone e ponto de não lida.
  final Color accent;
  final Color primaryFill;
  final Color primaryInk;
  final Color secondaryFill;

  /// Cobre o cartão que está atrás; a força vem da profundidade.
  final Color veil;
  final double veilStrength;

  /// [color] como aparece com o véu de [strength] por cima.
  Color veiled(Color color, double strength) =>
      Color.alphaBlend(veil.withValues(alpha: strength * veilStrength), color);
}

/// O desfecho apaga o tom: o cartão já não pede nada.
TriageDeckPalette triageDeckPaletteOf(BuildContext context, TriageCard card) {
  final kind = card.outcome == null ? card.kind : TriageCardKind.generic;
  final colors = context.themeColors;
  if (kind == TriageCardKind.clock) return _clock(colors);
  return colors.isDark ? _dark(kind) : _light(colors, kind);
}

TriageDeckPalette _clock(AppThemeColors colors) => TriageDeckPalette(
  surface: AppColors.brand,
  ink: AppColors.black,
  muted: AppColors.black,
  accent: AppColors.black,
  primaryFill: AppColors.black,
  primaryInk: AppColors.onSurface,
  secondaryFill: AppColors.black.withValues(alpha: 0.14),
  veil: colors.canvas,
  // Laranja escurecido vira marrom: basta um pouco para ele recuar.
  veilStrength: 0.5,
);

/// Os fundos do protótipo aprovado.
TriageDeckPalette _dark(TriageCardKind kind) {
  final (surface, accent, muted) = switch (kind) {
    TriageCardKind.invite => (
      const Color(0xFF153553),
      AppColors.invite,
      const Color(0xFFDCE5EF),
    ),
    TriageCardKind.payment => (
      const Color(0xFF40340F),
      AppColors.pending,
      const Color(0xFFEAE4D2),
    ),
    TriageCardKind.score => (
      const Color(0xFF34343B),
      AppColors.brandHover,
      const Color(0xFFDCDCE2),
    ),
    TriageCardKind.generic || TriageCardKind.clock => (
      const Color(0xFF2B2B31),
      const Color(0xFFC9C9D0),
      const Color(0xFFDCDCE2),
    ),
  };
  return TriageDeckPalette(
    surface: surface,
    ink: AppColors.onSurface,
    muted: muted,
    accent: accent,
    primaryFill: AppColors.brand,
    primaryInk: AppColors.black,
    secondaryFill: AppColors.white.withValues(alpha: 0.13),
    veil: AppColors.canvas,
  );
}

/// No claro o cartão é papel tingido: a mesma função, tinta escura por cima.
TriageDeckPalette _light(AppThemeColors colors, TriageCardKind kind) {
  final (hue, strength) = switch (kind) {
    TriageCardKind.invite => (AppColors.invite, 0.38),
    TriageCardKind.payment => (AppColors.pending, 0.38),
    TriageCardKind.score => (AppColors.brand, 0.2),
    TriageCardKind.generic ||
    TriageCardKind.clock => (AppColors.onSurfaceMutedLight, 0.16),
  };
  final accent = kind == TriageCardKind.generic
      ? colors.onSurface
      : colors.readableTone(hue);
  return TriageDeckPalette(
    surface: Color.alphaBlend(hue.withValues(alpha: strength), AppColors.white),
    ink: colors.onSurface,
    muted: Color.lerp(colors.onSurfaceMuted, colors.onSurface, 0.7)!,
    // O tom de texto do app foi medido no branco; aqui o papel é tingido.
    accent: Color.lerp(accent, AppColors.black, 0.22)!,
    primaryFill: AppColors.brand,
    primaryInk: AppColors.black,
    secondaryFill: colors.onSurface.withValues(alpha: 0.1),
    // Escurecer papel tingido vira sujeira: no claro o fundo clareia o que
    // está longe, e pouco, para o texto da aba não perder contraste.
    veil: AppColors.canvasLight,
    veilStrength: 0.6,
  );
}
