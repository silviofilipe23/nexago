import 'package:flutter/material.dart';

import '../../../../../core/theme/app_theme_colors.dart';
import '../../../domain/public_professor.dart';
import 'professor_profile_style.dart';

/// Um plano de particular: nome e apoio à esquerda, o valor grande à direita.
class ProfessorProfilePlanRow extends StatelessWidget {
  const ProfessorProfilePlanRow({super.key, required this.plan});

  final PublicProfessorPlan plan;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final support = professorPlanSupport(plan);
    return MergeSemantics(
      child: Container(
        constraints: const BoxConstraints(minHeight: 62),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: LayoutBuilder(
          builder: (context, box) => Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      plan.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: ProfessorProfileStyle.text(
                        16,
                        line: 20,
                        weight: FontWeight.w700,
                        spacing: -0.4,
                        color: colors.onSurface,
                      ),
                    ),
                    if (support.isNotEmpty) ...[
                      const SizedBox(height: 1),
                      Text(
                        support,
                        style: ProfessorProfileStyle.text(
                          12.5,
                          line: 17,
                          color: colors.onSurfaceMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              // Valor comprido encolhe; o nome fica com pelo menos 40%.
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: box.maxWidth * 0.6 - 12),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        r'R$',
                        style: ProfessorProfileStyle.text(
                          16,
                          line: 20,
                          weight: FontWeight.w700,
                          color: colors.onSurfaceMuted,
                        ),
                      ),
                      const SizedBox(width: 7),
                      ProfessorProfileNumber(
                        professorPlanPrice(plan.priceReais),
                        size: 44,
                        line: 48,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
