import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/discovery_spotlight_models.dart';
import 'spotlight_tone.dart';

/// Bloco de vagas (torneio) ou de etapas (liga) do painel.
class SpotlightCapacityBlock extends StatelessWidget {
  const SpotlightCapacityBlock({super.key, required this.capacity});

  final SpotlightCapacity capacity;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final bars = capacity.bars;
    final moreLabel = capacity.moreLabel;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                capacity.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.mono(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: colors.onSurfaceMuted,
                  letterSpacing: 0.4,
                  height: 16 / 11,
                ),
              ),
            ),
            if (capacity.valueLabel.isNotEmpty) ...[
              const SizedBox(width: 8),
              Text(
                capacity.valueLabel,
                maxLines: 1,
                style: AppTypography.mono(
                  fontSize: 13,
                  color: colors.onSurface,
                  height: 20 / 13,
                ),
              ),
            ],
          ],
        ),
        if (capacity.steps.isNotEmpty) ...[
          const SizedBox(height: 8),
          _StepsRuler(steps: capacity.steps),
        ] else if (bars.length == 1) ...[
          const SizedBox(height: 8),
          _FillBar(fill: bars.first.fill, tone: bars.first.tone),
        ] else if (bars.length > 1) ...[
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < bars.length; i++) ...[
                if (i > 0) const SizedBox(width: 12),
                Expanded(child: _CategoryBar(bar: bars[i])),
              ],
            ],
          ),
        ],
        if (moreLabel != null && moreLabel.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            moreLabel,
            style: AppTypography.soraRegular(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: colors.onSurfaceMuted,
              height: 16 / 12,
            ),
          ),
        ],
      ],
    );
  }
}

/// Uma categoria: barra, nome com o número ao lado e o nível embaixo.
class _CategoryBar extends StatelessWidget {
  const _CategoryBar({required this.bar});

  final SpotlightCapacityBar bar;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final title = bar.title ?? '';
    final value = bar.valueLabel ?? '';
    final subtitle = bar.subtitle ?? '';

    return Semantics(
      label: [
        title,
        subtitle,
        value,
      ].where((part) => part.isNotEmpty).join(', '),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _FillBar(fill: bar.fill, tone: bar.tone),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.soraRegular(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: colors.onSurface,
                    height: 16 / 13,
                  ),
                ),
              ),
              if (value.isNotEmpty) ...[
                const SizedBox(width: 4),
                Text(
                  value,
                  maxLines: 1,
                  style: AppTypography.mono(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colors.onSurface,
                    height: 16 / 12,
                  ),
                ),
              ],
            ],
          ),
          if (subtitle.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.soraRegular(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: colors.onSurfaceMuted,
                height: 16 / 12,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FillBar extends StatelessWidget {
  const _FillBar({required this.fill, required this.tone});

  final double fill;
  final SpotlightTone tone;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return ClipRRect(
      borderRadius: AppRadii.pillAll,
      child: SizedBox(
        height: 4,
        child: ColoredBox(
          color: colors.onSurface.withValues(alpha: 0.12),
          child: FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: fill.clamp(0.0, 1.0),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: spotlightToneColor(context, tone),
                borderRadius: AppRadii.pillAll,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Régua de etapas da liga: feita (cheia), atual (contorno) e futura.
class _StepsRuler extends StatelessWidget {
  const _StepsRuler({required this.steps});

  final List<SpotlightStepState> steps;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final track = colors.onSurface.withValues(alpha: 0.12);
    return ExcludeSemantics(
      child: Row(
        children: [
          for (var i = 0; i < steps.length; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: Container(
                height: 4,
                decoration: BoxDecoration(
                  borderRadius: AppRadii.pillAll,
                  color: switch (steps[i]) {
                    SpotlightStepState.done => AppColors.brand,
                    SpotlightStepState.current => Colors.transparent,
                    SpotlightStepState.upcoming => track,
                  },
                  border: steps[i] == SpotlightStepState.current
                      ? Border.all(color: AppColors.brand)
                      : null,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
