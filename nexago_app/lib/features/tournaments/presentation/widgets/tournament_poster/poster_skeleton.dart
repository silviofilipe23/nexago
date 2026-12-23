import 'package:flutter/material.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/ui/nexa_skeleton.dart';
import 'poster_cover.dart';

/// Carregando no formato do pôster: a capa, a data e o local, as vagas e os
/// primeiros cartões de categoria.
class PosterSkeleton extends StatelessWidget {
  const PosterSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Carregando',
      child: ExcludeSemantics(
        // O bloco de skeleton pulsa sempre; parado quando o aparelho pede
        // menos movimento.
        child: TickerMode(
          enabled: !MediaQuery.disableAnimationsOf(context),
          child: const SingleChildScrollView(
            primary: false,
            physics: NeverScrollableScrollPhysics(),
            child: NexaContentWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _CoverSkeleton(),
                  SizedBox(height: AppSpacing.xl),
                  _FactsSkeleton(),
                  SizedBox(height: AppSpacing.sectionGap),
                  _RailSkeleton(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CoverSkeleton extends StatelessWidget {
  const _CoverSkeleton();

  @override
  Widget build(BuildContext context) {
    final canvas = context.themeColors.canvas;
    final height = PosterCover.heightFor(context);
    return Stack(
      children: [
        NexaSkeleton(height: height, radius: BorderRadius.zero),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.4, 1],
                colors: [canvas.withValues(alpha: 0), canvas],
              ),
            ),
          ),
        ),
        const Positioned(
          left: AppSpacing.screenH,
          right: AppSpacing.screenH,
          bottom: AppSpacing.sm,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              NexaSkeleton(width: 132, height: 24, radius: AppRadii.pillAll),
              SizedBox(height: AppSpacing.md),
              NexaSkeleton(width: 264, height: 36),
              SizedBox(height: AppSpacing.sm),
              NexaSkeleton(width: 192, height: 36),
            ],
          ),
        ),
      ],
    );
  }
}

class _FactsSkeleton extends StatelessWidget {
  const _FactsSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: _TwoLines()),
              SizedBox(width: AppSpacing.xxl),
              Expanded(child: _TwoLines()),
            ],
          ),
          SizedBox(height: AppSpacing.xl),
          NexaSkeleton(width: 140),
          SizedBox(height: AppSpacing.md),
          NexaSkeleton(height: 4, radius: AppRadii.pillAll),
          SizedBox(height: AppSpacing.md),
          NexaSkeleton(width: 200, height: 12),
        ],
      ),
    );
  }
}

class _TwoLines extends StatelessWidget {
  const _TwoLines();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        NexaSkeleton(width: 112, height: 22),
        SizedBox(height: AppSpacing.sm),
        NexaSkeleton(width: 88, height: 12),
      ],
    );
  }
}

class _RailSkeleton extends StatelessWidget {
  const _RailSkeleton();

  static const double _cardWidth = 304;
  static const double _cardHeight = 292;

  @override
  Widget build(BuildContext context) {
    return const SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: NeverScrollableScrollPhysics(),
      padding: EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
      child: Row(
        spacing: AppSpacing.md,
        children: [
          NexaSkeleton(
            width: _cardWidth,
            height: _cardHeight,
            radius: AppRadii.xlAll,
          ),
          NexaSkeleton(
            width: _cardWidth,
            height: _cardHeight,
            radius: AppRadii.xlAll,
          ),
        ],
      ),
    );
  }
}
