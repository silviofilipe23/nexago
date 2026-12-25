import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../professor_links/domain/professor_link_rules.dart';
import '../../../../professor_links/presentation/widgets/professor_links_ui.dart';
import '../../../../professor_mode/domain/professor_evaluations.dart';
import '../../../domain/training_evolution.dart';

/// O que o professor escreveu na avaliação: comentário, focos e nível.
class EvolutionNotes extends StatelessWidget {
  const EvolutionNotes({super.key, required this.evaluation});

  final ProfessorEvaluation evaluation;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final e = evaluation;
    final level = kEvaluationLevels[e.suggestedLevel];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (e.comment.isNotEmpty) ...[
          const SizedBox(height: 30),
          _SectionTitle(
            'Comentário de ${evolutionMonthName(e.period).toLowerCase()}',
          ),
          const SizedBox(height: 16),
          EvolutionComment(evaluation: e),
        ],
        if (e.focus.isNotEmpty) ...[
          const SizedBox(height: 24),
          const _SectionTitle('Foco do próximo mês'),
          const SizedBox(height: 4),
          for (final f in e.focus)
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                children: [
                  Icon(Icons.flag_outlined, size: 18, color: colors.brandText),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      f,
                      style: AppTypography.bodyM.copyWith(
                        fontWeight: FontWeight.w600,
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
        if (level != null) ...[
          const SizedBox(height: 16),
          Text.rich(
            TextSpan(
              text: 'Nível sugerido: ',
              children: [
                TextSpan(
                  text: level,
                  style: TextStyle(
                    color: colors.invite,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            key: const Key('evolution-level'),
            style: AppTypography.bodyM.copyWith(color: colors.onSurfaceMuted),
          ),
        ],
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
        header: true,
        child: Text(
          text,
          style: AppTypography.titleM.copyWith(
            color: context.themeColors.onSurface,
          ),
        ),
      );
}

/// Iniciais, nome do professor e o comentário inteiro.
class EvolutionComment extends StatelessWidget {
  const EvolutionComment({super.key, required this.evaluation});

  final ProfessorEvaluation evaluation;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.onSurface.withValues(alpha: 0.10),
              shape: BoxShape.circle,
            ),
            child: Text(
              professorArenaInitials(evaluation.professorName),
              textScaler: TextScaler.noScaling,
              style: ProfessorLinksStyle.display(
                12,
                weight: FontWeight.w700,
                color: colors.onSurface,
              ).copyWith(letterSpacing: 0),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                evaluation.professorName,
                style: AppTypography.bodyS.copyWith(
                  fontWeight: FontWeight.w600,
                  color: colors.onSurfaceMuted,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                evaluation.comment,
                style: AppTypography.bodyM.copyWith(
                  height: 1.55,
                  color: colors.onSurface.withValues(alpha: 0.88),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
