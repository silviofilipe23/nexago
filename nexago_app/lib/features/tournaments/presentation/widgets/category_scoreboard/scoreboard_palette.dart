import 'package:flutter/material.dart';

import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';

/// Cores da tela Placar resolvidas pelo tema.
///
/// O laranja é escasso: a dupla do atleta e o bloco do próximo jogo dele. O
/// vermelho é só o que está ao vivo. O ouro é a final, igual nos dois temas.
@immutable
class ScoreboardPalette {
  const ScoreboardPalette._(this._colors);

  factory ScoreboardPalette.of(BuildContext context) =>
      ScoreboardPalette._(context.themeColors);

  final AppThemeColors _colors;

  bool get isDark => _colors.isDark;

  T _pick<T>(T dark, T light) => isDark ? dark : light;

  // ── Palco ────────────────────────────────────────────────────────────

  /// Fundo do palco e da tela.
  Color get ground => _colors.canvas;

  /// Números e nomes.
  Color get ink => _colors.onSurface;

  /// Segundas linhas: mais claro que o `onSurfaceMuted` no escuro.
  Color get softInk => _pick(const Color(0xFFC2C2CA), const Color(0xFF4A4A4F));

  /// Legendas e o que perdeu peso.
  Color get mutedInk => _colors.onSurfaceMuted;

  /// Número de quem perdeu, no palco.
  Color get faintInk => _pick(const Color(0xFF6E6E78), const Color(0xFFA9A49C));

  /// A rede entre os dois números.
  Color get net => _pick(const Color(0xFF3A3A42), const Color(0xFFD6D1C8));

  /// Fundo dos botões redondos e do "seguir" desligado, sobre o palco.
  Color get chip => _pick(const Color(0xFF1F1F24), const Color(0xFFECE8E1));

  /// Botão cheio do palco ("seguir" ligado, "Abrir a partida").
  Color get solid => _colors.onSurface;
  Color get onSolid => _colors.canvas;

  /// O ponto que pulsa: o vermelho cru nos dois temas.
  Color get liveDot => AppColors.live;

  /// "Ao vivo" escrito e o placar do set em curso.
  Color get liveInk => _pick(const Color(0xFFFF5A50), AppColors.liveLight);

  /// A dupla do atleta, como texto.
  Color get mineInk => _colors.brandText;

  /// Barra da chance de vitória do lado que não é o do atleta.
  Color get chanceRest =>
      _pick(const Color(0xFF4A4A54), const Color(0xFFC9C4BB));

  // ── A final, em ouro ─────────────────────────────────────────────────

  Color get gold => const Color(0xFFF2C14E);
  Color get onGold => AppColors.canvas;

  /// Segundas linhas sobre o ouro.
  Color get onGoldSoft => const Color(0xFF3A2B05);

  /// Número de quem perdeu a final.
  Color get onGoldFaint => const Color(0xFF6B500F);

  /// Letra sobre o botão cheio (preto) da página de ouro.
  Color get onGoldSolidInk => AppColors.onSurface;
  Color get goldNet => const Color(0x52020203);
  Color get goldChip => const Color(0x24020203);

  /// Ponto ao vivo sobre o ouro, no cartão da faixa.
  Color get liveDotOnGold => const Color(0xFFC4160C);

  /// "Final" e "3º lugar" como texto, na lista.
  Color get goldInk => _pick(const Color(0xFFF2C14E), const Color(0xFF7A5608));
  Color get bronzeInk =>
      _pick(const Color(0xFFD08A5A), const Color(0xFF87491A));

  // ── Bloco do próximo jogo ────────────────────────────────────────────

  Color get brand => _colors.brand;
  Color get onBrand => AppColors.canvas;
  Color get onBrandHairline => const Color(0x38020203);

  /// "Seguir" sobre o laranja: desligado e ligado.
  Color get onBrandChip => const Color(0x24020203);
  Color get onBrandSolid => AppColors.canvas;
  Color get onBrandSolidInk => AppColors.onSurface;

  // ── Folha ────────────────────────────────────────────────────────────

  Color get sheet => _pick(AppColors.surfaceRaised, AppColors.white);

  /// Cartões dentro da folha e da faixa.
  Color get raised => _pick(const Color(0xFF1F1F24), const Color(0xFFF0EDE8));

  /// Linha tocada.
  Color get pressed => _pick(const Color(0xFF2A2A30), const Color(0xFFE8E4DE));

  Color get hairline => _pick(const Color(0x17FFFFFF), const Color(0x14020203));
  Color get grabber => _pick(const Color(0x52FFFFFF), const Color(0x3D020203));

  /// Sombra que separa a folha do palco no tema claro. No escuro não há.
  List<BoxShadow> get sheetShadow => isDark
      ? const []
      : const [
          BoxShadow(
            color: Color(0x1F020203),
            blurRadius: 24,
            offset: Offset(0, -4),
          ),
        ];

  /// Um traço da régua, pelo que o jogo é.
  Color get tickFilteredOut =>
      _pick(const Color(0xFF2A2A30), const Color(0xFFE8E4DE));
  Color get tickUpcoming =>
      _pick(const Color(0xFF4A4A54), const Color(0xFFC9C4BB));
  Color get tickDone => _pick(const Color(0xFFC2C2CA), const Color(0xFF6A6A6A));
  Color get tickLive => AppColors.live;
  Color get tickMine => AppColors.brand;

  // ── Doca ─────────────────────────────────────────────────────────────

  /// Pílula da doca: translúcida sobre o fundo liso da tela, sem desfoque.
  Color get dockGlass =>
      _pick(const Color(0xD12A2A30), const Color(0xDBFFFFFF));
  Color get dockBorder =>
      _pick(const Color(0x1FFFFFFF), const Color(0x1A020203));
  Color get dockInk => _colors.onSurface;

  /// A vista ou o filtro escolhido.
  Color get dockSelected => _colors.onSurface;
  Color get onDockSelected => _colors.canvas;

  // ── Texto ────────────────────────────────────────────────────────────

  /// Sora, com o aperto de letra do desenho.
  static TextStyle text(
    double size,
    FontWeight weight, {
    double? height,
    double letterSpacing = -0.2,
    Color? color,
  }) => TextStyle(
    fontFamily: AppTypography.fontFamily,
    fontSize: size,
    fontWeight: weight,
    height: height == null ? null : height / size,
    letterSpacing: letterSpacing,
    color: color,
  );

  /// JetBrains Mono com algarismos de largura fixa: placar, hora, número.
  static TextStyle mono(
    double size,
    FontWeight weight, {
    double? height,
    double letterSpacing = -0.4,
    Color? color,
  }) => TextStyle(
    fontFamily: AppTypography.monoFontFamily,
    fontSize: size,
    fontWeight: weight,
    height: height == null ? null : height / size,
    letterSpacing: letterSpacing,
    fontFeatures: const [FontFeature.tabularFigures()],
    color: color,
  );
}
