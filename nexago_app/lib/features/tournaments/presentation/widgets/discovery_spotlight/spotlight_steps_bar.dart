import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/discovery_spotlight_models.dart';

const double _barHeight = 4;

/// Trilho fino com a parte ocupada pintada.
class SpotlightFillBar extends StatelessWidget {
  const SpotlightFillBar({super.key, required this.fill, required this.color});

  /// 0–1.
  final double fill;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: AppRadii.pillAll,
      child: SizedBox(
        height: _barHeight,
        child: ColoredBox(
          color: context.themeColors.onSurface.withValues(alpha: 0.12),
          child: FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: fill.clamp(0.0, 1.0),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: color,
                borderRadius: AppRadii.pillAll,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Régua de etapas da liga: feita cheia, atual vazada, futura apagada.
class SpotlightStepsBar extends StatelessWidget {
  const SpotlightStepsBar({super.key, required this.steps});

  final List<SpotlightStepState> steps;

  /// Acima disto os segmentos viram pontinhos ilegíveis: a régua passa a ser
  /// uma barra contínua.
  static const int maxSegments = 20;
  static const double _gap = 3;

  @override
  Widget build(BuildContext context) {
    if (steps.isEmpty) return const SizedBox(height: _barHeight);
    if (steps.length > maxSegments) {
      final done = steps.where((s) => s == SpotlightStepState.done).length;
      return SpotlightFillBar(
        fill: done / steps.length,
        color: AppColors.brand,
      );
    }
    return Row(
      children: [
        for (var i = 0; i < steps.length; i++) ...[
          if (i > 0) const SizedBox(width: _gap),
          Expanded(child: _StepSegment(state: steps[i])),
        ],
      ],
    );
  }
}

class _StepSegment extends StatelessWidget {
  const _StepSegment({required this.state});

  final SpotlightStepState state;

  @override
  Widget build(BuildContext context) {
    final isUpcoming = state == SpotlightStepState.upcoming;
    return Container(
      height: _barHeight,
      decoration: BoxDecoration(
        borderRadius: AppRadii.pillAll,
        color: switch (state) {
          SpotlightStepState.done => AppColors.brand,
          SpotlightStepState.current => null,
          SpotlightStepState.upcoming =>
            context.themeColors.onSurface.withValues(alpha: 0.14),
        },
        border: isUpcoming ? null : Border.all(color: AppColors.brand),
      ),
    );
  }
}
