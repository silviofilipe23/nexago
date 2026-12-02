import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../data/year_recap_repository.dart';

/// Entrada da retrospectiva na Início. Só aparece com a campanha ligada em
/// `appConfig/yearRecap`; fora disso não ocupa espaço nenhum.
class YearRecapHomeCard extends ConsumerWidget {
  const YearRecapHomeCard({super.key});

  static const Color _ink = Color(0xFFF4F4F5);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final year = ref.watch(yearRecapActiveYearProvider);
    if (year == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenH,
        0,
        AppSpacing.screenH,
        AppSpacing.sectionGap,
      ),
      child: Material(
        borderRadius: AppRadii.lgAll,
        clipBehavior: Clip.antiAlias,
        // Cores fixas (o "Brasa" dos stories): a peça é da campanha, não
        // segue o tema do app.
        child: Ink(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0.9, -1.4),
              radius: 2.2,
              colors: [AppColors.brand, Color(0xFF7A2A05), Color(0xFF120703)],
              stops: [0, 0.45, 1],
            ),
          ),
          child: InkWell(
            key: const Key('year-recap-home-card'),
            onTap: () => context.push(AppRoutes.yearRecapFor(year)),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'RETROSPECTIVA $year',
                          style: AppTypography.mono(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.6,
                            color: _ink,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Seu $year na areia',
                          style: AppTypography.soraRegular(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.7,
                            height: 1.05,
                            color: _ink,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Seu ano em números, pronto para postar.',
                          style: AppTypography.soraRegular(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            height: 1.35,
                            color: _ink.withValues(alpha: 0.86),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Icon(Icons.arrow_forward_rounded, color: _ink),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
