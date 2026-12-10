import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../application/birthday_gift_providers.dart';
import '../../domain/birthday_gift.dart';

/// "Feliz aniversário" na Início enquanto o presente vale. Sem presente, não
/// ocupa espaço nenhum.
class BirthdayGiftHomeCard extends ConsumerWidget {
  const BirthdayGiftHomeCard({super.key});

  static const Color _ink = Color(0xFFF4F4F5);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gift = ref.watch(activeBirthdayGiftProvider);
    if (gift == null) return const SizedBox.shrink();
    final now = ref.watch(birthdayGiftClockProvider)();
    final coupon = gift.coupon;
    final subtitle = coupon == null
        ? 'A equipe nexaGO deseja um ano cheio de jogos.'
        : '${coupon.percent}% na Loja · ${birthdayDaysLeftLabel(gift.daysLeft(now))}';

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
        // Cores fixas: a peça é de comemoração, não segue o tema.
        child: Ink(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.brand, Color(0xFF7A2A05)],
            ),
          ),
          child: InkWell(
            key: const Key('birthday-gift-home-card'),
            onTap: () => context.push(AppRoutes.birthdayGiftFor(gift.year)),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  const Icon(Icons.cake_rounded, color: _ink, size: 34),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          gift.title.isEmpty
                              ? 'Feliz aniversário!'
                              : gift.title,
                          style: AppTypography.soraRegular(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                            height: 1.15,
                            color: _ink,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          style: AppTypography.soraRegular(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            height: 1.35,
                            color: _ink.withValues(alpha: 0.88),
                          ),
                        ),
                        if (coupon != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            'ABRIR MEU PRESENTE',
                            style: AppTypography.mono(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.2,
                              color: _ink,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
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
