import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/notification_triage/notification_triage.dart';
import 'triage_deck_copy.dart';
import 'triage_deck_geometry.dart';
import 'triage_deck_palette.dart';

/// Na aba a letra não acompanha o ajuste do aparelho até o fim: ela tem altura
/// fixa e o texto maior seria cortado. O cartão da frente repete tudo grande.
const double _maxHeaderTextScale = 1.15;

/// A moldura de um cartão do baralho: fundo no tom do tipo, cabeçalho (que é a
/// aba quando o cartão está atrás), "..." e o véu. O miolo é [body].
class TriageDeckCard extends StatelessWidget {
  const TriageDeckCard({
    super.key,
    required this.card,
    required this.body,
    required this.depth,
    required this.veil,
    required this.blank,
    required this.tag,
    required this.isTagArmed,
    required this.isTagOnLeft,
    required this.isLive,
    required this.onMenu,
    required this.onBringToFront,
  });

  final TriageCard card;

  /// Nulo enquanto o miolo está escondido pelos cartões da frente.
  final Widget? body;

  /// Profundidade agora, com fração: o cabeçalho troca de aba para cartão
  /// conforme ele chega à frente.
  final double depth;
  final double veil;

  /// De 0 a 1: o conteúdo se apaga na cor do cartão, que continua inteiro.
  final double blank;

  /// A etiqueta "Depois" durante o arrasto, de 0 a 1.
  final double tag;
  final bool isTagArmed;
  final bool isTagOnLeft;

  /// É o da frente e está parado no lugar: responde a toque e leitor de tela.
  final bool isLive;

  /// Nulo quando o cartão não tem menu (está atrás ou já foi respondido).
  final VoidCallback? onMenu;

  /// O toque na aba; nulo para o da frente.
  final VoidCallback? onBringToFront;

  static const _radius = BorderRadius.all(
    Radius.circular(kTriageDeckCardRadius),
  );

  @override
  Widget build(BuildContext context) {
    final palette = triageDeckPaletteOf(context, card);
    final isDark = context.themeColors.isDark;
    final still = MediaQuery.disableAnimationsOf(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: _radius,
        boxShadow: _shadows(isDark: isDark),
      ),
      child: ClipRRect(
        borderRadius: _radius,
        child: AnimatedContainer(
          duration: still ? Duration.zero : AppMotion.base,
          color: palette.surface,
          child: Material(
            type: MaterialType.transparency,
            child: Stack(fit: StackFit.expand, children: _layers(palette)),
          ),
        ),
      ),
    );
  }

  List<Widget> _layers(TriageDeckPalette palette) {
    final body = this.body;
    return [
      Positioned(
        key: const ValueKey('header'),
        top: 0,
        left: 0,
        right: 0,
        height: kTriageDeckHeaderHeight,
        child: ExcludeSemantics(
          child: _Header(card: card, palette: palette, depth: depth),
        ),
      ),
      if (body != null)
        Positioned.fill(
          key: const ValueKey('body'),
          top: kTriageDeckHeaderHeight,
          child: IgnorePointer(
            ignoring: !isLive,
            child: ExcludeFocus(
              excluding: !isLive,
              child: ExcludeSemantics(
                excluding: !isLive,
                child: RepaintBoundary(child: body),
              ),
            ),
          ),
        ),
      if (onMenu != null)
        Positioned(
          key: const ValueKey('menu'),
          top: 0,
          right: 6,
          child: Opacity(
            opacity: _frontness(depth),
            child: IconButton(
              tooltip: 'Mais opções',
              constraints: const BoxConstraints.tightFor(
                width: kTriageDeckHeaderHeight,
                height: kTriageDeckHeaderHeight,
              ),
              padding: EdgeInsets.zero,
              // Sem isto o botão ganha 48 de altura e desalinha da linha.
              style: IconButton.styleFrom(
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: isLive ? onMenu : null,
              color: palette.ink,
              disabledColor: palette.ink,
              iconSize: 22,
              icon: const Icon(Icons.more_horiz_rounded),
            ),
          ),
        ),
      if (blank > 0)
        IgnorePointer(
          key: const ValueKey('blank'),
          child: ColoredBox(color: palette.surface.withValues(alpha: blank)),
        ),
      IgnorePointer(
        key: const ValueKey('veil'),
        child: ColoredBox(
          color: palette.veil.withValues(alpha: veil * palette.veilStrength),
        ),
      ),
      if (tag > 0)
        Positioned(
          key: const ValueKey('tag'),
          top: 10,
          left: isTagOnLeft ? 12 : null,
          right: isTagOnLeft ? null : 12,
          child: IgnorePointer(
            child: Opacity(
              opacity: tag,
              child: _DeferTag(isArmed: isTagArmed),
            ),
          ),
        ),
      if (onBringToFront != null)
        GestureDetector(
          key: const ValueKey('cover'),
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: onBringToFront,
        ),
    ];
  }

  List<BoxShadow> _shadows({required bool isDark}) => [
    // Só para cima, na aba de trás: no claro, a soma das sombras dos lados
    // viraria um halo em volta do baralho.
    BoxShadow(
      color: AppColors.black.withValues(alpha: isDark ? 0.45 : 0.16),
      blurRadius: isDark ? 24 : 14,
      spreadRadius: isDark ? 0 : -7,
      offset: const Offset(0, -10),
    ),
    // O fio de luz na borda de cima separa um cartão do outro.
    BoxShadow(
      color: isDark
          ? AppColors.white.withValues(alpha: 0.07)
          : AppColors.black.withValues(alpha: 0.06),
      offset: const Offset(0, -1),
    ),
  ];
}

/// 1 na frente, 0 a partir de meio lugar atrás.
double _frontness(double depth) => (1 - depth * 2).clamp(0.0, 1.0);

class _Header extends StatelessWidget {
  const _Header({
    required this.card,
    required this.palette,
    required this.depth,
  });

  final TriageCard card;
  final TriageDeckPalette palette;
  final double depth;

  /// O espaço do "...": some junto com ele quando o cartão vira aba.
  double get _metaRoom {
    final hasMenu = card.decline == null;
    return AppSpacing.xl + (hasMenu ? 30 * _frontness(depth) : 0);
  }

  @override
  Widget build(BuildContext context) {
    final copy = TriageDeckCopy.of(card);
    final isTab = _frontness(depth) == 0;
    final meta = isTab ? copy.tabMeta : copy.frontMeta;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: _maxHeaderTextScale,
      child: Padding(
        padding: EdgeInsets.only(left: AppSpacing.xl, right: _metaRoom),
        child: Row(
          children: [
            Icon(triageDeckIconOf(card), size: 19, color: palette.accent),
            const SizedBox(width: 7),
            Expanded(
              child: AnimatedSwitcher(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : AppMotion.fast,
                layoutBuilder: (current, previous) => Stack(
                  alignment: Alignment.centerLeft,
                  children: [...previous, ?current],
                ),
                child: _label(isTab ? copy.tabLabel : copy.frontLabel),
              ),
            ),
            if (card.item.isUnread) ...[
              const SizedBox(width: AppSpacing.sm),
              _unreadDot(),
            ],
            if (meta != null) ...[const SizedBox(width: 7), _meta(meta)],
          ],
        ),
      ),
    );
  }

  Widget _label(String text) => Text(
    text,
    key: ValueKey(text),
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: AppTypography.ui(
      fontSize: 15,
      fontWeight: FontWeight.w600,
      color: palette.ink,
    ),
  );

  Widget _unreadDot() => DecoratedBox(
    decoration: BoxDecoration(color: palette.accent, shape: BoxShape.circle),
    child: const SizedBox.square(dimension: 9),
  );

  Widget _meta(String text) => Text(
    text,
    maxLines: 1,
    style: AppTypography.mono(
      fontSize: 13,
      fontWeight: FontWeight.w500,
      color: palette.muted,
    ),
  );
}

/// "Depois": o que soltar o cartão vai fazer. Acende conforme ele sai do lugar
/// e cresce quando já vale.
class _DeferTag extends StatelessWidget {
  const _DeferTag({required this.isArmed});

  final bool isArmed;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return ExcludeSemantics(
      child: AnimatedScale(
        scale: isArmed ? 1.08 : 0.92,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : AppMotion.fast,
        curve: Curves.easeOutBack,
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: colors.onSurface,
            borderRadius: AppRadii.pillAll,
          ),
          child: Text(
            'Depois',
            textScaler: TextScaler.noScaling,
            style: AppTypography.ui(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: colors.canvas,
            ),
          ),
        ),
      ),
    );
  }
}
