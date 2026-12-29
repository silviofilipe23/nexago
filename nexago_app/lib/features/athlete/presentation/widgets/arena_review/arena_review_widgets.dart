import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';

import '../../../../../core/router/routes.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/arena_review_eligibility.dart';
import '../../../domain/arena_review_providers.dart';
import 'arena_review_origin.dart';

/// Query da nota já escolhida (estrela tocada na ilha da Agenda).
const String arenaReviewRatingQuery = 'nota';

/// Abre "Avaliar a arena" (`/booking/:bookingId/review`). [rating] chega da estrela
/// tocada na ilha da Agenda e já vem marcada na tela; [origin] diz de onde na tela ela
/// se abre.
void openArenaReview(
  BuildContext context,
  String bookingId, {
  int? rating,
  ArenaReviewOrigin? origin,
}) {
  context.pushNamed(
    AppRouteNames.bookingArenaReview,
    pathParameters: {'bookingId': bookingId},
    queryParameters: {
      if (rating != null && rating >= 1 && rating <= 5)
        arenaReviewRatingQuery: '$rating',
    },
    extra: origin,
  );
}

/// Lê a nota da query; fora de 1–5 vira null.
int? parseArenaReviewRatingQuery(String? raw) {
  final value = int.tryParse(raw?.trim() ?? '');
  if (value == null || value < 1 || value > 5) return null;
  return value;
}

/// Selo "+10 XP" em mono. [onBrand] é a versão sobre o botão laranja.
class ArenaReviewXpChip extends StatelessWidget {
  const ArenaReviewXpChip({super.key, this.onBrand = false});

  final bool onBrand;

  @override
  Widget build(BuildContext context) {
    final fg = onBrand ? AppColors.black : context.themeColors.brandText;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: onBrand
            ? AppColors.black.withValues(alpha: 0.12)
            : AppColors.brand.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: onBrand
              ? AppColors.black.withValues(alpha: 0.25)
              : AppColors.brand.withValues(alpha: 0.45),
        ),
      ),
      child: Text(
        '+$arenaReviewXp XP',
        style: AppTypography.mono(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: fg,
        ),
      ),
    );
  }
}

/// Entrada da avaliação no detalhe da reserva: "Avaliar experiência" enquanto não
/// avaliou; depois, o selo "Avaliada". Some quando a reserva não é avaliável.
class ArenaReviewEntryCard extends ConsumerWidget {
  const ArenaReviewEntryCard({super.key, required this.bookingId, this.onOpen});

  final String bookingId;

  /// Quem abre a tela de avaliar; padrão: empurra a rota. A folha de Minhas reservas
  /// fecha antes de navegar.
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.themeColors;
    final status =
        ref.watch(arenaBookingReviewStatusProvider(bookingId)).valueOrNull;
    if (status == null) return const SizedBox.shrink();
    if (status == ArenaBookingReviewStatus.reviewed) {
      return Container(
        key: const ValueKey('arena-review-done'),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: colors.win.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.win.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Icon(Icons.star_rounded, size: 18, color: colors.win),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: 'Avaliada. ',
                      style: TextStyle(
                          fontWeight: FontWeight.w700, color: colors.win),
                    ),
                    const TextSpan(
                        text: 'Obrigado por contar como foi o jogo.'),
                  ],
                ),
                style: TextStyle(
                    fontSize: 13,
                    color: colors.onSurface.withValues(alpha: 0.8)),
              ),
            ),
          ],
        ),
      );
    }
    return SizedBox(
      height: 52,
      child: FilledButton(
        key: const ValueKey('arena-review-open'),
        onPressed: onOpen ?? () => openArenaReview(context, bookingId),
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.brand,
          foregroundColor: AppColors.black,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.star_rounded, size: 18),
            SizedBox(width: 8),
            Flexible(
              child: Text(
                'Avaliar experiência',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
            ),
            SizedBox(width: 8),
            ArenaReviewXpChip(onBrand: true),
          ],
        ),
      ),
    );
  }
}
