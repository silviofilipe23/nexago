import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/routes.dart';
import '../../../../core/theme/app_colors.dart';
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
        borderRadius: BorderRadius.circular(24),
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
              padding: const EdgeInsets.fromLTRB(20, 18, 18, 18),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: _ink.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'Retrospectiva $year',
                            style: AppTypography.ui(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: _ink,
                              height: 1,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Seu $year na areia',
                          style: AppTypography.soraRegular(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.4,
                            height: 1.27,
                            color: _ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Seu ano em números, pronto para postar.',
                          style: AppTypography.ui(
                            fontSize: 13,
                            height: 1.35,
                            color: _ink.withValues(alpha: 0.8),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    width: 44,
                    height: 44,
                    decoration: const BoxDecoration(
                      color: AppColors.brand,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.arrow_forward_rounded,
                      color: AppColors.black,
                      size: 22,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
