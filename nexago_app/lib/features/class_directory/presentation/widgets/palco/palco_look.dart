import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../athlete/presentation/jogar/widgets/jogar_look.dart';
import '../../../../athlete/presentation/jogar/widgets/jogar_scroll_motion.dart'
    show JogarHeaderMetrics;
import '../imersiva/class_look.dart';

/// Medidas, cores e movimento do desenho "Palco" (detalhe das aulas) que não
/// têm token. O que é igual à lista "Imersiva" vem do [ClassLook].
abstract final class PalcoLook {
  PalcoLook._();

  /// Margem dos cartões; o texto solto entra 4 a mais.
  static const double gutter = ClassLook.gutter;
  static const double textInset = ClassLook.textInset;

  static const double cardRadius = 24;
  static const double dockRadius = 28;
  static const double minTarget = 44;

  /// Teto da fonte do sistema para o texto de vitrine (título e preço do
  /// cabeçalho, horário, vagas, preço dos planos) e para o que tem altura
  /// contada (régua, doca), o mesmo do topo da lista.
  /// O resto do texto cresce sem este teto.
  static const double maxFixedTextScale = JogarHeaderMetrics.maxTextScale;

  /// Fonte do sistema acima da qual a marca do cartão sobe para cima do texto:
  /// ao lado, a tela estreita partiria palavras no meio.
  static const double _roomyTextScale = 1.6;
  static bool marksOnTop(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(1) > _roomyTextScale;

  static const Curve curve = ClassLook.curve;
  static const Duration slide = Duration(milliseconds: 300);
  static const Duration fade = Duration(milliseconds: 200);
  static const Duration swap = Duration(milliseconds: 240);

  /// [d], ou nada quando o atleta pediu menos movimento.
  static Duration motion(BuildContext context, Duration d) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : d;

  /// Texto e ícone sobre a cor cheia da origem.
  static const Color onTone = Color(0xFF0A0A0A);

  /// Ícone sobre o verde cheio da experimental.
  static const Color onWin = Color(0xFF07140D);

  /// Texto de apoio, do mais forte ao mais fraco.
  static Color support(AppThemeColors c) =>
      c.isDark ? const Color(0xFFC9C9D0) : c.onSurface.withValues(alpha: 0.80);
  static Color quiet(AppThemeColors c) => ClassLook.quiet(c);
  static Color soft(AppThemeColors c) => ClassLook.soft(c);

  /// Cartões que se tocam ou se comparam (turma, plano), de cima para baixo.
  static List<Color> card(AppThemeColors c) => c.isDark
      ? const [Color(0xFF212125), Color(0xFF18181B)]
      : [c.surfaceCard, c.surfaceCard];

  /// Cartões de informação (professores, endereço), um degrau abaixo.
  static List<Color> panel(AppThemeColors c) => c.isDark
      ? const [Color(0xFF1D1D21), Color(0xFF17171A)]
      : [c.surfaceCard, c.surfaceCard];

  /// Preenchimento neutro de um controle sobre a folha (dia, chip).
  static Color control(AppThemeColors c) =>
      c.isDark ? AppColors.white.withValues(alpha: 0.075) : c.surfaceCard;

  static Color divider(AppThemeColors c) =>
      c.onSurface.withValues(alpha: c.isDark ? 0.08 : 0.10);

  /// Discos com iniciais: o pequeno da turma e o grande dos professores.
  static Color avatar(AppThemeColors c) =>
      c.isDark ? const Color(0xFF3A3A42) : c.surfaceSheet;
  static List<Color> portrait(AppThemeColors c) => c.isDark
      ? const [Color(0xFF4A4A54), Color(0xFF303037)]
      : [c.surfaceRaised, c.surfaceSheet];

  /// Lugar ocupado no anel.
  static Color seat(AppThemeColors c) =>
      c.onSurface.withValues(alpha: c.isDark ? 0.34 : 0.28);

  /// Polegar da régua: o avesso do tema, com os tons de estado do avesso.
  static Color thumb(AppThemeColors c) => c.onSurface;
  static Color onThumb(AppThemeColors c) =>
      c.isDark ? onTone : AppColors.onSurface;
  static Color winOnThumb(AppThemeColors c) =>
      c.isDark ? const Color(0xFF0B6B3C) : AppColors.win;
  static Color pendingOnThumb(AppThemeColors c) =>
      c.isDark ? const Color(0xFF7A5600) : AppColors.pending;

  /// Vidro da doca.
  static Color dock(AppThemeColors c) => c.isDark
      ? const Color(0xC7222024)
      : c.surfaceCard.withValues(alpha: 0.88);

  /// Fio de luz: [top] somado a [bottom] na quina de cima, [bottom] no resto
  /// da borda.
  static JogarEdgeLight edge(
    AppThemeColors c, {
    double radius = cardRadius,
    double top = 0.16,
    double bottom = 0.07,
  }) =>
      JogarEdgeLight(
        radius: BorderRadius.circular(radius),
        top: c.isDark
            ? AppColors.white.withValues(alpha: top + bottom)
            : c.onSurface.withValues(alpha: 0.08),
        bottom: c.isDark
            ? AppColors.white.withValues(alpha: bottom)
            : c.onSurface.withValues(alpha: 0.12),
        reach: radius,
      );
}

/// A marca de um cartão e o texto dela: lado a lado ou, com fonte grande, um
/// em cima do outro.
class PalcoMarked extends StatelessWidget {
  const PalcoMarked({super.key, required this.mark, required this.child});

  final Widget mark;
  final Widget child;

  static const double gap = 14;

  @override
  Widget build(BuildContext context) => PalcoLook.marksOnTop(context)
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [mark, const SizedBox(height: 10), child],
        )
      : Row(
          children: [
            mark,
            const SizedBox(width: gap),
            Expanded(child: child),
          ],
        );
}

/// Fundo de cartão: o degradê e o fio de luz por cima do conteúdo.
class PalcoPanel extends StatelessWidget {
  const PalcoPanel({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final radius = BorderRadius.circular(PalcoLook.cardRadius);
    return CustomPaint(
      foregroundPainter: PalcoLook.edge(colors, top: 0.12, bottom: 0.05),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: PalcoLook.panel(colors),
          ),
        ),
        child: ClipRRect(borderRadius: radius, child: child),
      ),
    );
  }
}
