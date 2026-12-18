import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../application/birthday_gift_providers.dart';
import '../../domain/birthday_gift.dart';

/// "Feliz aniversário" na Início enquanto o presente vale. Sem presente, não
/// ocupa espaço nenhum.
class BirthdayGiftHomeCard extends ConsumerWidget {
  const BirthdayGiftHomeCard({super.key});

  static const Color _ink = Color(0xFFF4F4F5);
  static const Color _fill = Color(0xFF2A1F12);
  static const Color _accent = Color(0xFFFF8A4A);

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
        // Cores fixas: a peça é de comemoração, não segue o tema.
        color: _fill,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('birthday-gift-home-card'),
          onTap: () => context.push(AppRoutes.birthdayGiftFor(gift.year)),
          child: Stack(
            children: [
              Positioned(
                right: -10,
                top: -10,
                child: Container(
                  width: 130,
                  height: 130,
                  decoration: BoxDecoration(
                    color: AppColors.brand.withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              const Positioned(
                right: 22,
                top: 26,
                child: Icon(Icons.cake_rounded, color: _accent, size: 56),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 110, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      gift.title.isEmpty ? 'Feliz aniversário!' : gift.title,
                      style: AppTypography.soraRegular(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                        height: 1.3,
                        color: _ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: AppTypography.ui(
                        fontSize: 13,
                        height: 1.35,
                        color: _ink.withValues(alpha: 0.8),
                      ),
                    ),
                    if (coupon != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.brand,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Text(
                          'Abrir meu presente',
                          style: AppTypography.ui(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.black,
                            height: 1,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
