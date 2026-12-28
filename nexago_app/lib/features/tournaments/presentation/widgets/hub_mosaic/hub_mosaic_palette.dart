import 'package:flutter/material.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';

/// Cores do mosaico do Hub nos dois temas.
///
/// CONTRATO: as peças pedem a cor aqui (`HubMosaicPalette.of(context)`), não
/// em `AppColors` direto, para o tema claro ter um lugar só de ajuste. Texto
/// sobre foto é branco fixo (`onPhoto`): as artes são escuras nos dois temas.
@immutable
class HubMosaicPalette {
  const HubMosaicPalette._({
    required this.isDark,
    required this.tileTop,
    required this.tileBottom,
    required this.hairline,
    required this.inner,
    required this.ink,
    required this.inkMuted,
    required this.inkFaint,
    required this.orange,
    required this.blue,
    required this.lilac,
    required this.gold,
    required this.live,
    required this.online,
    required this.glass,
    required this.menu,
  });

  factory HubMosaicPalette.of(BuildContext context) {
    final colors = context.themeColors;
    if (colors.isDark) {
      return HubMosaicPalette._(
        isDark: true,
        tileTop: const Color(0xFF19191D),
        tileBottom: const Color(0xFF101012),
        hairline: const Color(0x14FFFFFF),
        inner: const Color(0xFF1B1819),
        ink: AppColors.onSurface,
        inkMuted: const Color(0xFFA8A8B2),
        inkFaint: const Color(0xFF6B6B74),
        orange: AppColors.brandHover,
        blue: colors.invite,
        lilac: colors.squad,
        gold: colors.pending,
        live: const Color(0xFFFF6A60),
        online: colors.win,
        glass: const Color(0xDB1B1B1F),
        menu: const Color(0xF21F1F24),
      );
    }
    return HubMosaicPalette._(
      isDark: false,
      tileTop: colors.surfaceCard,
      tileBottom: colors.surfaceCard,
      hairline: const Color(0x1A000000),
      inner: colors.surfaceRaised,
      ink: colors.onSurface,
      inkMuted: colors.onSurfaceMuted,
      inkFaint: const Color(0xFF9A9A9A),
      orange: colors.brandText,
      blue: colors.invite,
      lilac: colors.squad,
      gold: colors.pending,
      live: colors.live,
      online: colors.win,
      glass: const Color(0xEBFFFFFF),
      menu: const Color(0xF7FFFFFF),
    );
  }

  final bool isDark;

  /// Fundo padrão da peça: degradê vertical de [tileTop] a [tileBottom].
  final Color tileTop;
  final Color tileBottom;

  /// Fio de 1 px na borda da peça e entre linhas.
  final Color hairline;

  /// Bloco interno (a faixa de torneios dentro da peça).
  final Color inner;

  final Color ink;
  final Color inkMuted;
  final Color inkFaint;

  /// Acentos como TEXTO ou ÍCONE sobre a peça (já corrigidos por tema).
  final Color orange;
  final Color blue;
  final Color lilac;
  final Color gold;
  final Color live;
  final Color online;

  /// Fundo translúcido da doca e do aviso flutuante.
  final Color glass;

  /// Fundo do menu de atalhos.
  final Color menu;

  /// Preenchimento laranja da marca (peça do Ranking, selo NOVO, aviso de
  /// cadastro) e o texto que vai por cima dele. Iguais nos dois temas.
  Color get brandFill => AppColors.brand;
  Color get onBrand => const Color(0xFF0A0A0A);

  /// Texto sobre foto.
  Color get onPhoto => AppColors.white;

  LinearGradient get tileGradient => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [tileTop, tileBottom],
      );
}
