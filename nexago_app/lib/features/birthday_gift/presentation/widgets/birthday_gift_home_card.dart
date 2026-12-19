import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/routes.dart';
import '../../../athlete/presentation/widgets/athlete_home/athlete_home_moment_card.dart';
import '../../application/birthday_gift_providers.dart';
import '../../domain/birthday_gift.dart';

/// "Feliz aniversário" na Início enquanto o presente vale, no card de momento.
/// Sem presente, não ocupa espaço nenhum.
class BirthdayGiftHomeCard extends ConsumerWidget {
  const BirthdayGiftHomeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gift = ref.watch(activeBirthdayGiftProvider);
    if (gift == null) return const SizedBox.shrink();
    final now = ref.watch(birthdayGiftClockProvider)();
    final coupon = gift.coupon;
    final subtitle = coupon == null
        ? 'A equipe nexaGO deseja um ano cheio de jogos.'
        : '${coupon.percent}% na Loja · ${birthdayDaysLeftLabel(gift.daysLeft(now))}';

    return AthleteHomeMomentCard(
      tapKey: const Key('birthday-gift-home-card'),
      pill: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cake_rounded, size: 14, color: Color(0xFFFF8A4A)),
          const SizedBox(width: 5),
          Text(coupon == null ? 'Aniversário' : 'Seu presente'),
        ],
      ),
      title: Text(gift.title.isEmpty ? 'Feliz aniversário!' : gift.title),
      subtitle: subtitle,
      onTap: () => context.push(AppRoutes.birthdayGiftFor(gift.year)),
    );
  }
}
