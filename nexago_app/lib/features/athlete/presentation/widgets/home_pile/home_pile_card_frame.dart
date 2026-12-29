import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/home_pile/home_pile_card.dart';
import 'home_pile_geometry.dart';
import 'home_pile_palette.dart';

const double kHomePileCardRadius = 30;

/// A moldura de um cartão da pilha: fundo na cor da função, cabeçalho (que é a
/// aba quando o cartão está atrás), "1 de N" e o véu. O miolo é [body].
class HomePileCardFrame extends StatelessWidget {
  const HomePileCardFrame({
    super.key,
    required this.card,
    required this.body,
    required this.count,
    required this.depth,
    required this.veil,
    required this.isFront,
    required this.isFanned,
    required this.onCounterTap,
    required this.onCoverTap,
  });

  final HomePileCard card;

  /// Nulo enquanto o miolo está escondido pelos cartões da frente.
  final Widget? body;
  final int count;

  /// Profundidade agora, com fração: o cabeçalho troca de aba para cartão
  /// conforme ele chega à frente.
  final double depth;
  final double veil;
  final bool isFront;
  final bool isFanned;

  /// Nulo quando não há pilha para abrir.
  final VoidCallback? onCounterTap;

  /// O toque no cartão inteiro, para quem não está em uso.
  final VoidCallback? onCoverTap;

  bool get _isLive => isFront && !isFanned && onCoverTap == null;

  @override
  Widget build(BuildContext context) {
    final isDark = context.themeColors.isDark;
    final palette = homePilePaletteOf(context, card.tone);
    final body = this.body;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: _radius,
        boxShadow: _shadows(palette, isDark: isDark),
      ),
      child: CustomPaint(
        foregroundPainter: _EdgeLight(isDark: isDark),
        child: ClipRRect(
          borderRadius: _radius,
          child: Stack(
            fit: StackFit.expand,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(gradient: palette.gradient),
              ),
              if (body != null)
                Positioned.fill(
                  key: const ValueKey('body'),
                  top: kHomePileHeaderHeight,
                  child: _liveOnly(
                    AnimatedOpacity(
                      // No leque, entre uma aba e outra sobraria uma fresta do
                      // miolo com pedaços de letra.
                      opacity: isFanned && !isFront ? 0 : 1,
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 140),
                      child: RepaintBoundary(child: body),
                    ),
                  ),
                ),
              IgnorePointer(
                key: const ValueKey('veil'),
                child: ColoredBox(color: palette.veil.withValues(alpha: veil)),
              ),
              Positioned(
                key: const ValueKey('header'),
                top: 0,
                left: 0,
                right: 0,
                height: kHomePileHeaderHeight,
                child: _Header(
                  card: card,
                  palette: palette,
                  count: count,
                  depth: depth,
                  isFanned: isFanned,
                  onCounterTap: isFront ? onCounterTap : null,
                ),
              ),
              if (onCoverTap != null)
                GestureDetector(
                  key: const ValueKey('cover'),
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTap: onCoverTap,
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Só o cartão da frente, com a pilha fechada, responde a toque, foco e
  /// leitor de tela.
  Widget _liveOnly(Widget child) => IgnorePointer(
    ignoring: !_isLive,
    child: ExcludeFocus(
      excluding: !_isLive,
      child: ExcludeSemantics(excluding: !_isLive, child: child),
    ),
  );

  static const _radius = BorderRadius.all(Radius.circular(kHomePileCardRadius));

  List<BoxShadow> _shadows(HomePilePalette palette, {required bool isDark}) => [
    // Só para cima, na aba de trás: no claro, a soma das sombras dos lados
    // viraria um halo em volta da pilha.
    BoxShadow(
      color: AppColors.black.withValues(alpha: isDark ? 0.42 : 0.16),
      blurRadius: isDark ? 22 : 14,
      spreadRadius: isDark ? 0 : -7,
      offset: Offset(0, isDark ? -6 : -10),
    ),
    // O Modo Focus acende o que está em volta: é o dia do torneio.
    if (isFront && card is HomePileFocusCard)
      BoxShadow(
        color: palette.accent.withValues(alpha: isDark ? 0.34 : 0.24),
        blurRadius: 60,
      ),
  ];
}

class _Header extends StatelessWidget {
  const _Header({
    required this.card,
    required this.palette,
    required this.count,
    required this.depth,
    required this.isFanned,
    required this.onCounterTap,
  });

  final HomePileCard card;
  final HomePilePalette palette;
  final int count;
  final double depth;
  final bool isFanned;
  final VoidCallback? onCounterTap;

  /// O resumo e o "1 de N" nunca aparecem juntos: um some antes do outro.
  double get _summaryOpacity => ((depth - 0.5) * 2).clamp(0.0, 1.0);
  double get _counterOpacity => (1 - depth * 2).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    // A aba tem altura fixa: letra maior cortaria o resumo no meio do valor.
    maxScaleFactor: 1,
    child: LayoutBuilder(builder: (_, box) => _content(box.maxWidth)),
  );

  Widget _content(double width) => Stack(
    children: [
      Positioned.fill(
        left: AppSpacing.lg,
        right: AppSpacing.lg + 2,
        child: Row(
          children: [
            Icon(homePileIconOf(card), size: 18, color: palette.accent),
            const SizedBox(width: AppSpacing.sm),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: width * 0.62),
              child: Semantics(
                header: true,
                child: Text(card.label, maxLines: 1, style: _label(palette)),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Flexible(
              child: Opacity(
                opacity: _summaryOpacity,
                child: Text(
                  card.summary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _summary(palette),
                ),
              ),
            ),
          ],
        ),
      ),
      if (_counterOpacity > 0)
        Positioned(
          top: 0,
          right: 0,
          bottom: 0,
          child: Opacity(
            opacity: _counterOpacity,
            child: _Counter(
              count: count,
              color: palette.onSurface,
              isFanned: isFanned,
              onTap: onCounterTap,
            ),
          ),
        ),
    ],
  );

  static TextStyle _label(HomePilePalette palette) => AppTypography.soraRegular(
    fontSize: 15.5,
    letterSpacing: -0.3,
    color: palette.onSurface,
  ).copyWith(overflow: TextOverflow.ellipsis);

  static TextStyle _summary(HomePilePalette palette) =>
      AppTypography.soraRegular(
        fontSize: 14.5,
        fontWeight: FontWeight.w500,
        letterSpacing: -0.25,
        color: palette.onSurfaceMuted,
      );
}

/// "1 de 6": abre a pilha em leque e fecha de volta.
class _Counter extends StatelessWidget {
  const _Counter({
    required this.count,
    required this.color,
    required this.isFanned,
    required this.onTap,
  });

  final int count;
  final Color color;
  final bool isFanned;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = '1 de $count';
    return Semantics(
      button: onTap != null,
      label: onTap == null
          ? text
          : '${isFanned ? 'Fechar a pilha' : 'Ver a pilha inteira'}. $text',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        key: const ValueKey('home-pile-counter'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.only(
            left: AppSpacing.lg,
            right: AppSpacing.md + 2,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (count > 1) ...[
                Icon(
                  Icons.layers_outlined,
                  size: 17,
                  color: color.withValues(alpha: 0.75),
                ),
                const SizedBox(width: 6),
              ],
              Text(
                text,
                style: AppTypography.soraRegular(
                  fontSize: 14.5,
                  letterSpacing: -0.2,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A luz que bate na borda de cima do cartão e um fio em volta. É o que separa
/// um cartão do outro quando as cores são parecidas.
class _EdgeLight extends CustomPainter {
  const _EdgeLight({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(0.5);
    final (top, side) = isDark
        ? (
            AppColors.white.withValues(alpha: 0.26),
            AppColors.white.withValues(alpha: 0.07),
          )
        : (AppColors.white, AppColors.black.withValues(alpha: 0.08));
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [top, side],
      ).createShader(Rect.fromLTWH(0, 0, size.width, kHomePileCardRadius));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        rect,
        const Radius.circular(kHomePileCardRadius - 0.5),
      ),
      paint,
    );
  }

  @override
  bool shouldRepaint(_EdgeLight oldDelegate) => oldDelegate.isDark != isDark;
}
