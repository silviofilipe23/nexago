import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';

import '../../../domain/arena_detail_profile_logic.dart';
import '../../../domain/arena_promotion.dart';
import '../../../domain/arena_promotion_display.dart';
import '../../../domain/slots_providers.dart';
import 'arena_detail_strip.dart';

/// Promoções ativas da arena no topo do perfil, uma faixa de uma linha cada
/// ("Manhã em promoção  −25%  Seg–Sex · 8h–12h"). Tocar abre a
/// grade. Nada aparece enquanto carrega, sem promoção ou com erro.
class ArenaDetailPromotions extends ConsumerWidget {
  const ArenaDetailPromotions({
    super.key,
    required this.arenaId,
    required this.onOpenSlots,
    this.now,
  });

  /// Máximo de faixas no perfil; o resto aparece na grade.
  static const int maxVisible = 2;

  final String arenaId;
  final VoidCallback onOpenSlots;

  /// Relógio injetável para teste.
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(arenaPromotionsProvider(arenaId)).valueOrNull;
    if (all == null) return const SizedBox.shrink();
    final promos = visibleArenaPromotions(all, now ?? DateTime.now());
    if (promos.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final promo in promos.take(maxVisible)) ...[
          const SizedBox(height: 8),
          _PromotionStrip(promotion: promo, onTap: onOpenSlots),
        ],
      ],
    );
  }
}

class _PromotionStrip extends StatelessWidget {
  const _PromotionStrip({required this.promotion, required this.onTap});

  final ArenaPromotion promotion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = promotion.label.trim();
    final title = label.isEmpty ? 'Promoção' : label;
    final labels = arenaPromotionStripLabels(promotion);
    final discount = labels.accent;
    final schedule = labels.schedule;

    return ArenaDetailStrip(
      icon: Icons.local_offer_outlined,
      title: title,
      accent: discount,
      accentColor: context.themeColors.brandText,
      detail: schedule,
      tinted: true,
      semanticsLabel:
          'Promoção: $title, $discount, $schedule. '
          'Ver horários',
      onTap: onTap,
    );
  }
}
