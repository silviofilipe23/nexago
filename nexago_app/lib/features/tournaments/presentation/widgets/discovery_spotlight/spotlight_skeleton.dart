import 'package:flutter/material.dart';

import '../../../../../core/layout/nexa_content_width.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/ui/nexa_skeleton.dart';

/// Carregando no formato do palco: um pôster e as linhas do painel.
class SpotlightSkeleton extends StatelessWidget {
  const SpotlightSkeleton({super.key, required this.topInset});

  /// Fatia da altura livre que o pôster ocupa no palco.
  static const double _posterShare = 0.52;
  static const double _posterMargin = 36;

  final double topInset;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Carregando',
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.only(top: topInset + AppSpacing.sm),
            child: NexaContentWidth(
              child: Column(
                children: [
                  NexaSkeleton(
                    height: constraints.maxHeight * _posterShare,
                    radius: AppRadii.xlAll,
                    margin: const EdgeInsets.symmetric(
                      horizontal: _posterMargin,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxxl),
                  const _PanelSkeleton(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PanelSkeleton extends StatelessWidget {
  const _PanelSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: AppSpacing.screenH),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          NexaSkeleton(width: 128, height: 24, radius: AppRadii.pillAll),
          SizedBox(height: AppSpacing.xl),
          Row(
            children: [
              NexaSkeleton(width: 64, height: 44),
              SizedBox(width: AppSpacing.xl),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    NexaSkeleton(width: 140),
                    SizedBox(height: AppSpacing.sm),
                    NexaSkeleton(width: 88, height: 12),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: AppSpacing.xxl),
          NexaSkeleton(height: 4, radius: AppRadii.pillAll),
          SizedBox(height: AppSpacing.md),
          NexaSkeleton(width: 180, height: 12),
        ],
      ),
    );
  }
}
