import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_motion.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../professor_links/presentation/widgets/professor_links_ui.dart';
import '../../../../professor_mode/domain/professor_evaluations.dart';
import '../../../domain/training_evolution.dart';

/// Fileira de avaliações, da mais antiga à mais recente. Quando todas cabem,
/// arrastar o dedo passa por elas; quando não, a fileira rola.
class EvolutionSelector extends StatelessWidget {
  const EvolutionSelector({
    super.key,
    required this.evaluations,
    required this.selectedId,
    required this.onSelected,
  });

  /// Em ordem cronológica.
  final List<ProfessorEvaluation> evaluations;
  final String selectedId;
  final ValueChanged<ProfessorEvaluation> onSelected;

  static const double _padding = 3;
  static const double _pillHeight = 50;
  static const double _minPillWidth = 44;
  static const double _scrollPillWidth = 56;
  static const double _maxTextScale = 1.3;

  @override
  Widget build(BuildContext context) {
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: _maxTextScale,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final count = evaluations.length;
          final available = constraints.maxWidth - _padding * 2;
          final fits = available / count >= _minPillWidth;
          // Com uma ou duas, a pílula não estica pela tela toda.
          final pill =
              fits ? available / math.max(count, 3) : _scrollPillWidth;
          final row = _row(context, pill);
          return Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.all(_padding),
              decoration: BoxDecoration(
                color: context.themeColors.surfaceRaised,
                borderRadius: AppRadii.lgAll,
              ),
              child: ClipRRect(
                borderRadius: AppRadii.mdAll,
                child: fits
                    ? GestureDetector(
                        key: const Key('evolution-selector-scrub'),
                        excludeFromSemantics: true,
                        onHorizontalDragStart: (d) =>
                            _scrub(d.localPosition.dx, pill),
                        onHorizontalDragUpdate: (d) =>
                            _scrub(d.localPosition.dx, pill),
                        child: row,
                      )
                    : SingleChildScrollView(
                        key: const Key('evolution-selector-scroll'),
                        scrollDirection: Axis.horizontal,
                        // Abre no fim, na mais recente.
                        reverse: true,
                        child: row,
                      ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _scrub(double dx, double pill) {
    final i = (dx / pill).floor().clamp(0, evaluations.length - 1);
    if (evaluations[i].id != selectedId) onSelected(evaluations[i]);
  }

  Widget _row(BuildContext context, double pill) {
    final colors = context.themeColors;
    final selected = evaluations.indexWhere((e) => e.id == selectedId);
    return SizedBox(
      width: pill * evaluations.length,
      height: _pillHeight,
      child: Stack(
        children: [
          if (selected >= 0)
            AnimatedPositioned(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : AppMotion.base,
              curve: AppMotion.curve,
              left: pill * selected,
              width: pill,
              top: 0,
              bottom: 0,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.brand,
                  borderRadius: AppRadii.mdAll,
                ),
              ),
            ),
          Row(
            children: [
              for (final (i, e) in evaluations.indexed)
                _Pill(
                  key: Key('evolution-pill-${e.id}'),
                  evaluation: e,
                  width: pill,
                  selected: i == selected,
                  color: i == selected
                      ? ProfessorLinksStyle.onBrand
                      : colors.onSurfaceMuted,
                  onTap: () => onSelected(e),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    super.key,
    required this.evaluation,
    required this.width,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final ProfessorEvaluation evaluation;
  final double width;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final e = evaluation;
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      // Duas avaliações do mesmo mês só diferem no professor.
      label: '${evaluationPeriodLabel(e.period)}, nota geral '
          '${evolutionScoreLabel(e.overall)}, ${e.professorName}',
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: width,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                evolutionMonthShort(e.period),
                maxLines: 1,
                style: ProfessorLinksStyle.display(
                  13,
                  weight: FontWeight.w700,
                  color: color,
                ).copyWith(letterSpacing: 0),
              ),
              const SizedBox(height: 2),
              Text(
                evolutionScoreLabel(e.overall),
                maxLines: 1,
                style: ProfessorLinksStyle.mono(11, color: color)
                    .copyWith(height: 1.2),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
