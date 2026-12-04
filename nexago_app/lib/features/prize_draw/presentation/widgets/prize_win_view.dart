import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/prize_draw.dart';
import '../../domain/prize_draw_labels.dart';
import '../../domain/prize_draw_results.dart';
import 'prize_draw_atoms.dart';
import 'prize_draw_buttons.dart';

/// Tela 05: "Você ganhou!" com o código de retirada.
class PrizeWinView extends StatelessWidget {
  const PrizeWinView({
    super.key,
    required this.win,
    required this.rules,
    required this.onShareStory,
    required this.onSeeResults,
  });

  final MyPrizeWin win;
  final PrizeDrawRules rules;
  final VoidCallback onShareStory;
  final VoidCallback onSeeResults;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final delivered = win.award.status == PrizeAwardStatus.delivered;
    final sponsor = sponsorLabel(win.prize);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: PrizeTag(
            label: 'Número ${formatLuckyNumber(win.award.luckyNumber)}',
            tone: PrizeTagTone.registered,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Você ganhou!',
          style: AppTypography.soraRegular(
            fontSize: 30,
            fontWeight: FontWeight.w800,
            color: colors.onSurface,
          ),
        ),
        const SizedBox(height: 16),
        Center(child: PrizeImage(imageUrl: win.prize.imageUrl, size: 132)),
        const SizedBox(height: 14),
        Text(
          win.prize.name,
          textAlign: TextAlign.center,
          style: AppTypography.soraRegular(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: colors.onSurface,
          ),
        ),
        if (sponsor != null)
          Text(
            sponsor,
            textAlign: TextAlign.center,
            style: AppTypography.bodyS.copyWith(color: colors.onSurfaceMuted),
          ),
        const SizedBox(height: 16),
        _PickupCode(code: win.pickupCode, delivered: delivered),
        const SizedBox(height: 12),
        if (delivered)
          PrizeNotice(
            icon: Icons.check_circle_outline_rounded,
            tone: colors.win,
            text: 'Brinde retirado. Aproveite!',
          )
        else ...[
          PrizeNotice(
            icon: Icons.schedule_rounded,
            tone: colors.pending,
            text: rules.requirePresence
                ? 'Retire agora na mesa da organização. Se você não aparecer, '
                    'o brinde pode ser sorteado de novo.'
                : 'Retire na mesa da organização.',
          ),
          if (win.prize.hasRequirements) ...[
            const SizedBox(height: 8),
            const PrizeNotice(
              icon: Icons.verified_outlined,
              text: 'Mostre este código. A organização confere os requisitos '
                  'do apoiador e confirma a entrega.',
            ),
          ],
        ],
        const SizedBox(height: 18),
        PrizePrimaryButton(
          key: const Key('prize-share-story'),
          label: 'Compartilhar no story',
          icon: Icons.ios_share_rounded,
          onPressed: onShareStory,
        ),
        const SizedBox(height: 10),
        PrizeGhostButton(
          key: const Key('prize-see-results'),
          label: 'Ver resultado do sorteio',
          onPressed: onSeeResults,
        ),
      ],
    );
  }
}

class _PickupCode extends StatelessWidget {
  const _PickupCode({required this.code, required this.delivered});

  final String code;
  final bool delivered;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return PrizeCard(
      highlight: !delivered,
      child: Column(
        children: [
          const PrizeSectionLabel('Código de retirada'),
          const SizedBox(height: 6),
          Text(
            code.isEmpty ? '—' : code,
            key: const Key('prize-pickup-code'),
            style: AppTypography.mono(
              fontSize: 34,
              fontWeight: FontWeight.w700,
              letterSpacing: 3,
              color: delivered ? colors.onSurfaceMuted : colors.brandText,
            ),
          ),
        ],
      ),
    );
  }
}
