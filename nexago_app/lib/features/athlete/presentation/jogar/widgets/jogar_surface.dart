import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/jogar/jogar_hub_badges_provider.dart';
import '../../../domain/jogar/jogar_hub_logic.dart';
import '../jogar_destinations.dart';
import 'jogar_compact_card.dart';
import 'jogar_favorites_strip.dart';
import 'jogar_feature_card.dart';
import 'jogar_look.dart';
import 'jogar_more_list.dart';

const _tournamentsArt = 'assets/images/compete/torneios.webp';
const double _gap = AppSpacing.md;

/// Com a fonte do sistema acima disto os compactos empilham: em meia largura
/// "Clubinho" quebraria no meio.
const double _maxPairTextScale = 1.5;

/// Depois daqui a superfície é de cor lisa.
const double _fadeHeight = 420;

/// A superfície que sobe por cima do palco: tudo da aba Jogar menos Reservar
/// quadra. Segue o tema.
class JogarSurface extends StatelessWidget {
  const JogarSurface({
    super.key,
    required this.layout,
    required this.wide,
    required this.fallbackArt,
    required this.margins,
    required this.bottomClearance,
  });

  final JogarHubLayout layout;
  final bool wide;
  final String fallbackArt;
  final EdgeInsets margins;
  final double bottomClearance;

  static const double _topRadius = 36;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    const radius = BorderRadius.vertical(top: Radius.circular(_topRadius));

    return CustomPaint(
      foregroundPainter: _SurfaceEdge(
        radius: radius,
        color: colors.isDark
            ? AppColors.brandHover.withValues(alpha: 0.30)
            : AppColors.white,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: JogarLook.surfaceBase(colors),
          borderRadius: radius,
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: _fadeHeight,
              child: _Ground(colors: colors),
            ),
            Padding(
              padding: margins.copyWith(top: 0) +
                  EdgeInsets.fromLTRB(
                    JogarLook.surfaceInset,
                    JogarLook.surfaceInset,
                    JogarLook.surfaceInset,
                    bottomClearance,
                  ),
              child: _Content(
                layout: layout,
                wide: wide,
                fallbackArt: fallbackArt,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Clareia no alto e pega um resto do laranja da foto.
class _Ground extends StatelessWidget {
  const _Ground({required this.colors});

  final AppThemeColors colors;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              JogarLook.surfaceTop(colors),
              JogarLook.surfaceBase(colors),
            ],
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(0.52, -1),
              radius: 0.6,
              colors: [
                AppColors.brand.withValues(alpha: colors.isDark ? 0.18 : 0.10),
                AppColors.brand.withValues(alpha: 0),
              ],
            ),
          ),
        ),
      );
}

/// Fio de luz só no alto da superfície, seguindo os cantos.
class _SurfaceEdge extends CustomPainter {
  const _SurfaceEdge({required this.radius, required this.color});

  final BorderRadius radius;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(0, 0, size.width, radius.topLeft.y);
    canvas
      ..save()
      ..clipRect(rect)
      ..drawRRect(
        radius.toRRect(Offset.zero & size).deflate(0.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color, color.withValues(alpha: 0)],
          ).createShader(rect),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_SurfaceEdge old) =>
      old.radius != radius || old.color != color;
}

class _Content extends ConsumerWidget {
  const _Content({
    required this.layout,
    required this.wide,
    required this.fallbackArt,
  });

  final JogarHubLayout layout;
  final bool wide;
  final String fallbackArt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.themeColors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PrimaryModes(layout: layout, wide: wide),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            6,
            AppSpacing.sectionGap,
            6,
            AppSpacing.md,
          ),
          child: Semantics(
            header: true,
            child: Text(
              'Mais jeitos de jogar',
              style: AppTypography.titleL.copyWith(
                fontSize: 20,
                height: 1.3,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.5,
                color: colors.onSurface,
              ),
            ),
          ),
        ),
        JogarMoreList(
          grid: wide,
          items: [for (final d in layout.more) _moreItem(context, ref, d)],
        ),
        const SizedBox(height: _gap),
        JogarFavoritesStrip(
          wide: wide,
          fallbackArt: fallbackArt,
          onOpenAll: () => openJogarDestination(
            context,
            ref,
            JogarDestination.favoriteArenas,
          ),
        ),
      ],
    );
  }

  JogarMoreItem _moreItem(
    BuildContext context,
    WidgetRef ref,
    JogarDestination d,
  ) {
    final info = jogarDestinationInfo(d);
    return JogarMoreItem(
      key: Key('jogar-more-${d.name}'),
      title: info.title,
      description: wide ? info.description : info.shortDescription,
      icon: info.icon,
      fill: jogarDestinationFill(d),
      onTap: () => openJogarDestination(context, ref, d),
    );
  }
}

/// Torneios com foto e os dois compactos. Celular: a foto em cima e os
/// compactos lado a lado. Tablet: a foto à esquerda e os compactos empilhados
/// à direita, na mesma altura.
class _PrimaryModes extends ConsumerWidget {
  const _PrimaryModes({required this.layout, required this.wide});

  final JogarHubLayout layout;
  final bool wide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final badges = ref.watch(jogarHubBadgesProvider);

    // Reservar quadra é o palco; aqui fica o outro destaque.
    final d = layout.featured.last;
    final info = jogarDestinationInfo(d);
    final feature = JogarFeatureCard(
      key: Key('jogar-door-${d.name}'),
      title: info.title,
      description: wide ? info.description : info.shortDescription,
      icon: info.icon,
      imageAsset: _tournamentsArt,
      badge: badges.of(d),
      onTap: () => openJogarDestination(context, ref, d),
    );

    Widget compact(JogarDestination d) {
      final info = jogarDestinationInfo(d);
      return JogarCompactCard(
        key: Key('jogar-door-${d.name}'),
        title: info.title,
        description: wide ? info.description : info.shortDescription,
        icon: info.icon,
        accent: jogarDestinationAccent(context, d),
        badge: badges.of(d),
        // Só o Bora Jogar espera ação do atleta; os outros selos informam.
        badgeFilled: d == JogarDestination.boraJogar,
        onTap: () => openJogarDestination(context, ref, d),
      );
    }

    final first = compact(layout.compact.first);
    final last = compact(layout.compact.last);

    if (wide) {
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(flex: 3, child: feature),
            const SizedBox(width: _gap),
            Expanded(
              flex: 2,
              child: Column(
                children: [
                  Expanded(child: first),
                  const SizedBox(height: _gap),
                  Expanded(child: last),
                ],
              ),
            ),
          ],
        ),
      );
    }
    if (MediaQuery.textScalerOf(context).scale(1) > _maxPairTextScale) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          feature,
          const SizedBox(height: _gap),
          first,
          const SizedBox(height: _gap),
          last,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        feature,
        const SizedBox(height: _gap),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: first),
              const SizedBox(width: _gap),
              Expanded(child: last),
            ],
          ),
        ),
      ],
    );
  }
}
