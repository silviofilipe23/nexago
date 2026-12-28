import 'package:flutter/material.dart';

import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/ui/nexa_skeleton.dart';
import 'home_pile_card_frame.dart';
import 'home_pile_geometry.dart';

/// A pilha antes dos dados: a silhueta do cartão da frente e de duas abas, no
/// mesmo lugar em que os cartões vão aparecer.
class HomePileSkeleton extends StatelessWidget {
  const HomePileSkeleton({super.key});

  static const _tabs = 2;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Carregando',
    child: ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, box) {
          final geometry = HomePileGeometry(area: box.biggest);
          return Stack(
            children: [
              for (var depth = _tabs; depth >= 0; depth--)
                _card(context, geometry, depth),
            ],
          );
        },
      ),
    ),
  );

  Widget _card(BuildContext context, HomePileGeometry geometry, int depth) {
    final level = geometry.levelAt(depth.toDouble());
    final colors = context.themeColors;
    final inset = geometry.area.width * (1 - level.scale) / 2;
    return Positioned(
      top: geometry.peek - level.rise,
      left: inset,
      right: inset,
      height: geometry.cardHeight * level.scale,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Color.alphaBlend(
            colors.onSurface.withValues(alpha: 0.07 - 0.02 * depth),
            colors.canvas,
          ),
          borderRadius: BorderRadius.circular(kHomePileCardRadius),
          border: Border.all(color: colors.onSurface.withValues(alpha: 0.05)),
        ),
        child: depth == 0 ? const _CardLines() : null,
      ),
    );
  }
}

/// O miolo no formato do que vem: um texto pequeno, o número grande, duas
/// linhas e o botão.
class _CardLines extends StatelessWidget {
  const _CardLines();

  static const _heightWithButton = 220.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => ClipRect(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Stack(
          children: [
            const SingleChildScrollView(
              physics: NeverScrollableScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  NexaSkeleton(width: 110, height: 16),
                  SizedBox(height: AppSpacing.xxl),
                  NexaSkeleton(width: 190, height: 58, radius: AppRadii.lgAll),
                  SizedBox(height: AppSpacing.lg),
                  NexaSkeleton(width: 160, height: 16),
                  SizedBox(height: AppSpacing.sm),
                  NexaSkeleton(width: 120, height: 12),
                ],
              ),
            ),
            if (box.maxHeight >= _heightWithButton)
              const Align(
                alignment: Alignment.bottomCenter,
                child: NexaSkeleton(
                  width: double.infinity,
                  height: 54,
                  radius: AppRadii.pillAll,
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
