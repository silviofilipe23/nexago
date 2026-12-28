import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import 'home_pile_shelf_labels.dart';

/// Cores da prateleira e da doca nos dois temas.
class HomePileShelfTones {
  const HomePileShelfTones(this.colors);

  factory HomePileShelfTones.of(BuildContext context) =>
      HomePileShelfTones(context.themeColors);

  final AppThemeColors colors;

  Color get sheet => colors.surfaceSheet;
  Color get ink => colors.onSurface;

  /// O `onSurfaceMuted` puro fica abaixo de 4,5:1 na folha clara.
  Color get muted => Color.lerp(colors.onSurfaceMuted, colors.onSurface, 0.35)!;

  Color get hairline => ink.withValues(alpha: 0.14);

  /// Botões sobre a folha (atalho, aba, "Mais").
  Color get raised => colors.isDark
      ? ink.withValues(alpha: 0.08)
      : colors.surfaceCard.withValues(alpha: 0.72);

  /// Fio de luz na borda dos cartões e da folha.
  Color get edge => colors.isDark
      ? AppColors.white.withValues(alpha: 0.09)
      : AppColors.black.withValues(alpha: 0.08);

  /// Fundo do cartão sem foto (post, jogo agendado).
  List<Color> get plainCard => colors.isDark
      ? [
          Color.alphaBlend(ink.withValues(alpha: 0.08), sheet),
          Color.lerp(sheet, colors.canvas, 0.2)!,
        ]
      : [colors.surfaceCard, colors.canvas];

  /// Tom de estado para texto sobre a folha.
  Color of(HomePileShelfTone tone) => switch (tone) {
    HomePileShelfTone.live => colors.live,
    HomePileShelfTone.open => colors.win,
    HomePileShelfTone.scarce => colors.pending,
    HomePileShelfTone.neutral => muted,
  };
}

/// Cores fixas de quem escreve sobre foto ou fundo sempre escuro.
abstract final class HomePileShelfPhotoInk {
  static const Color strong = AppColors.onSurface;
  static final Color soft = AppColors.onSurface.withValues(alpha: 0.82);

  static Color of(HomePileShelfTone tone) => switch (tone) {
    // O vermelho cru some no escuro da foto em texto pequeno.
    HomePileShelfTone.live => Color.lerp(
      AppColors.live,
      AppColors.white,
      0.45,
    )!,
    HomePileShelfTone.open => Color.lerp(AppColors.win, AppColors.white, 0.25)!,
    HomePileShelfTone.scarce => AppColors.pending,
    HomePileShelfTone.neutral => strong,
  };
}

TextStyle homePileShelfText(
  double size, {
  FontWeight weight = FontWeight.w600,
  double? line,
  double tracking = -0.02,
  Color? color,
}) => AppTypography.soraRegular(
  fontSize: size,
  fontWeight: weight,
  letterSpacing: size * tracking,
  height: line == null ? null : line / size,
  color: color,
);

/// Tudo que se toca aqui: cede um pouco sob o dedo e volta.
class HomePileShelfPressable extends StatefulWidget {
  const HomePileShelfPressable({
    super.key,
    required this.semanticsLabel,
    required this.onTap,
    required this.child,
    this.selected,
  });

  final String semanticsLabel;
  final VoidCallback onTap;

  /// Só para abas: se é a escolhida.
  final bool? selected;
  final Widget child;

  @override
  State<HomePileShelfPressable> createState() => _HomePileShelfPressableState();
}

class _HomePileShelfPressableState extends State<HomePileShelfPressable> {
  bool _pressed = false;

  void _setPressed(bool value) => setState(() => _pressed = value);

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    selected: widget.selected,
    label: widget.semanticsLabel,
    onTap: widget.onTap,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.965 : 1,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    ),
  );
}

/// A moldura de um cartão da prateleira. [corner] é uma segunda ação, no
/// canto de cima (deixar de seguir, dispensar), fora do toque do cartão.
class HomePileShelfCard extends StatelessWidget {
  const HomePileShelfCard({
    super.key,
    this.tapKey,
    required this.semanticsLabel,
    required this.onTap,
    required this.background,
    required this.child,
    this.corner,
  });

  final Key? tapKey;
  final String semanticsLabel;
  final VoidCallback onTap;
  final Widget background;
  final Widget child;
  final Widget? corner;

  @override
  Widget build(BuildContext context) {
    final card = HomePileShelfPressable(
      key: tapKey,
      semanticsLabel: semanticsLabel,
      onTap: onTap,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: AppRadii.xlAll,
          border: Border.all(color: HomePileShelfTones.of(context).edge),
        ),
        child: ClipRRect(
          borderRadius: AppRadii.xlAll,
          child: Stack(
            fit: StackFit.expand,
            children: [
              background,
              Padding(padding: const EdgeInsets.all(16), child: child),
            ],
          ),
        ),
      ),
    );
    final corner = this.corner;
    if (corner == null) return card;
    return Stack(
      fit: StackFit.expand,
      children: [
        card,
        Positioned(top: 4, right: 4, child: corner),
      ],
    );
  }
}

/// Véu que escurece a base da foto para o texto.
class HomePileShelfPhotoVeil extends StatelessWidget {
  const HomePileShelfPhotoVeil({super.key, this.topAlpha = 0});

  /// Quanto escurece em cima (quando há texto lá também).
  final double topAlpha;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          AppColors.canvas.withValues(alpha: topAlpha),
          AppColors.canvas.withValues(alpha: 0.05),
          AppColors.canvas.withValues(alpha: 0.94),
        ],
        stops: const [0, 0.36, 0.78],
      ),
    ),
  );
}

/// Ponto do ao vivo. Parado de propósito: pulsando, a Início nunca descansaria.
class HomePileShelfLiveDot extends StatelessWidget {
  const HomePileShelfLiveDot({super.key, this.size = 7});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    margin: const EdgeInsets.symmetric(horizontal: 2),
    decoration: BoxDecoration(
      color: AppColors.live,
      shape: BoxShape.circle,
      boxShadow: [
        BoxShadow(
          color: AppColors.live.withValues(alpha: 0.25),
          spreadRadius: 3,
        ),
      ],
    ),
  );
}
