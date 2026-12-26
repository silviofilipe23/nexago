import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/formatting/app_currency_format.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../professor_links/presentation/widgets/professor_links_ui.dart';
import '../../domain/public_professor.dart';

/// Superfícies da tela Encontrar professor. No claro a carta é branca sobre o
/// canvas; no escuro, a superfície elevada.
extension FindProfessorPalette on AppThemeColors {
  Color get deckCard => isDark ? surfaceRaised : surfaceCard;
  Color get deckMini => isDark ? surfaceSheet : surfaceRaised;
  Color get deckSoft => onSurface.withValues(alpha: 0.08);
}

/// Medidas compartilhadas pelo cabeçalho, pela carta e pela doca.
abstract final class FindProfessorMetrics {
  static const double margin = 16;
  static const double cardGap = 10;
  static const double cardRadius = 24;
  static const double maxCardWidth = 420;
  static const double maxCardHeight = 680;

  /// Coluna do cabeçalho e da doca no tablet.
  static const double maxColumnWidth = 560;

  /// Acima disto a escala de fonte do sistema para de crescer: a carta tem
  /// altura fixa.
  static const double maxTextScale = 1.4;

  static double cardWidth(double available) =>
      math.min(available - 60, maxCardWidth);

  /// Tablet ou celular deitado: a carta fica no centro.
  static bool centered(double available) =>
      available > cardWidth(available) + 4 * margin;

  static double cardHeight(double available) =>
      math.min(available, maxCardHeight);
}

/// Parte [text] em duas linhas equilibradas, só entre palavras
/// ("João Vitor / Mello", "Vôlei / de praia").
List<String> findProfessorTwoLines(String text) {
  final words = text.trim().split(RegExp(r'\s+'));
  if (words.length < 2) return [text.trim()];
  List<String>? best;
  var bestLength = 0;
  for (var i = 1; i < words.length; i++) {
    final lines = [words.take(i).join(' '), words.skip(i).join(' ')];
    final length = math.max(lines[0].length, lines[1].length);
    if (best == null || length < bestLength) {
      best = lines;
      bestLength = length;
    }
  }
  return best!;
}

/// Distância até o professor ("800 m"); vazia sem GPS ou sem coordenada.
String findProfessorDistance(PublicProfessor p) {
  final km = p.nearestKm ?? p.arenas.firstOrNull?.distanceKm;
  return km == null ? '' : professorDistanceLabel(km);
}

/// "R$ 90" ou, com centavos, "R$ 92,50".
String findProfessorPrice(double reais) =>
    reais == reais.roundToDouble() ? formatBRLWhole(reais) : formatBRL(reais);

/// Vínculo no topo da carta, pela arena mais perto (vazio sem arena).
String findProfessorLinkLabel(PublicProfessor p) {
  final arena = p.arenas.firstOrNull;
  if (arena == null) return '';
  return arena.independent ? 'Independente' : 'Equipe da arena';
}

String findProfessorReviews(int count) =>
    count == 1 ? 'avaliação' : 'avaliações';

/// Sora com a entrelinha em px, como no desenho.
TextStyle findProfessorSora(
  double size,
  double line,
  FontWeight weight,
  Color color, {
  double spacing = 0,
}) =>
    AppTypography.soraRegular(
      fontSize: size,
      fontWeight: weight,
      letterSpacing: spacing,
      height: line / size,
      color: color,
    ).copyWith(leadingDistribution: TextLeadingDistribution.even);

/// Botão redondo de 44 (ou [size]) do cabeçalho, da doca e da folha.
class FindProfessorRoundButton extends StatelessWidget {
  const FindProfessorRoundButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.background = Colors.transparent,
    this.size = 44,
    this.iconSize = 24,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final Color background;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return IconButton(
      onPressed: onPressed,
      iconSize: iconSize,
      padding: EdgeInsets.zero,
      style: IconButton.styleFrom(
        fixedSize: Size.square(size),
        minimumSize: Size.square(size),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        backgroundColor: background,
        disabledBackgroundColor: background,
        foregroundColor: colors.onSurface,
        disabledForegroundColor: colors.onSurface.withValues(alpha: 0.24),
      ),
      icon: Icon(icon, semanticLabel: label),
    );
  }
}

/// Botão em pílula: laranja cheio ([primary]) ou suave.
class FindProfessorPillButton extends StatelessWidget {
  const FindProfessorPillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.primary = false,
    this.loading = false,
    this.height = 56,
    this.fontSize = 16,
    this.semanticLabel,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool primary;
  final bool loading;
  final double height;
  final double fontSize;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final background = primary ? colors.brand : colors.deckSoft;
    final foreground = primary ? ProfessorLinksStyle.onBrand : colors.onSurface;
    return SizedBox(
      height: height,
      child: FilledButton(
        onPressed: loading ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: background,
          foregroundColor: foreground,
          disabledBackgroundColor:
              background.withValues(alpha: primary ? 0.5 : 0.05),
          disabledForegroundColor: foreground.withValues(alpha: 0.6),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          shape: const StadiumBorder(),
          textStyle: ProfessorLinksStyle.display(
            fontSize,
            weight: primary ? FontWeight.w800 : FontWeight.w700,
          ).copyWith(letterSpacing: -0.2),
        ),
        child: loading
            ? SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: foreground,
                  semanticsLabel: 'Enviando',
                ),
              )
            : FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label, semanticsLabel: semanticLabel),
              ),
      ),
    );
  }
}

/// Disco do professor: iniciais e, por cima, a foto quando houver (se ela
/// falhar, as iniciais ficam).
class FindProfessorDisc extends StatelessWidget {
  const FindProfessorDisc({
    super.key,
    required this.initials,
    required this.size,
    required this.tone,
    required this.initialsStyle,
    this.photoUrl,
    this.initialsPadding = EdgeInsets.zero,
    this.photoShade,
  });

  final String initials;
  final String? photoUrl;
  final double size;
  final Color tone;
  final TextStyle initialsStyle;
  final EdgeInsets initialsPadding;

  /// Cor que cobre a foto por baixo e pela esquerda, para o texto da carta
  /// ler por cima dela.
  final Color? photoShade;

  @override
  Widget build(BuildContext context) {
    final url = photoUrl?.trim() ?? '';
    final shade = photoShade;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: tone.withValues(alpha: 0.16),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Padding(
            padding: initialsPadding,
            child: Center(
              child: Text(
                initials,
                textScaler: TextScaler.noScaling,
                softWrap: false,
                overflow: TextOverflow.visible,
                style: initialsStyle.copyWith(color: tone),
              ),
            ),
          ),
          if (url.isNotEmpty)
            Image.network(
              url,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
              frameBuilder: (_, child, frame, _) => frame == null
                  ? const SizedBox.shrink()
                  : shade == null
                      ? child
                      : Stack(
                          fit: StackFit.expand,
                          children: [
                            child,
                            _shade(shade, Alignment.bottomCenter,
                                Alignment.center, 0.86),
                            _shade(shade, Alignment.centerLeft,
                                const Alignment(-0.2, 0), 0.7),
                          ],
                        ),
            ),
        ],
      ),
    );
  }

  static Widget _shade(
    Color color,
    Alignment begin,
    Alignment end,
    double alpha,
  ) =>
      DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: begin,
            end: end,
            colors: [
              color.withValues(alpha: alpha),
              color.withValues(alpha: 0),
            ],
          ),
        ),
      );
}
