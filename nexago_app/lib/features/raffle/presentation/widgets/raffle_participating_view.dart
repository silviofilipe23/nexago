import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../prize_draw/presentation/widgets/prize_draw_atoms.dart';
import '../../domain/raffle.dart';
import '../../domain/raffle_entry.dart';
import '../../domain/raffle_labels.dart';

/// Tela A2: número da sorte, chances e o link pessoal de convite. No modo
/// "atletas escolhidos", avisa que a equipe incluiu o atleta.
class RaffleParticipatingView extends StatelessWidget {
  const RaffleParticipatingView({
    super.key,
    required this.raffle,
    required this.entry,
    required this.referralLink,
    required this.onShare,
    required this.onCopy,
  });

  final Raffle raffle;
  final RaffleEntry entry;
  final String referralLink;
  final VoidCallback onShare;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (raffle.isSelected) ...[
          PrizeNotice(
            key: const Key('raffle-selected-included'),
            icon: Icons.verified_rounded,
            text: raffleSelectedIncludedNotice,
            tone: context.themeColors.win,
          ),
          const SizedBox(height: 12),
        ],
        RaffleLuckyNumberCard(raffle: raffle, entry: entry),
        const SizedBox(height: 12),
        _TicketsCard(raffle: raffle, entry: entry),
        if (raffle.referral.enabled) ...[
          const SizedBox(height: 12),
          _ReferralCard(
            referral: raffle.referral,
            link: referralLink,
            onShare: onShare,
            onCopy: onCopy,
          ),
        ],
      ],
    );
  }
}

/// "Você está participando" + o número da sorte com 4 dígitos.
class RaffleLuckyNumberCard extends StatelessWidget {
  const RaffleLuckyNumberCard({
    super.key,
    required this.raffle,
    required this.entry,
  });

  final Raffle raffle;
  final RaffleEntry entry;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final drawAt = raffle.drawAt;
    return PrizeCard(
      highlight: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.check_circle_rounded, size: 18, color: colors.win),
              const SizedBox(width: 6),
              Text(
                'Você está participando',
                style: AppTypography.soraRegular(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: colors.onSurface,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const PrizeSectionLabel('Seu número da sorte'),
          Text(
            formatRaffleLuckyNumber(entry.luckyNumber),
            key: const Key('raffle-lucky-number'),
            style: AppTypography.mono(
              fontSize: 44,
              fontWeight: FontWeight.w700,
              letterSpacing: 3.5,
              color: colors.brandText,
            ),
          ),
          Text(
            drawAt == null
                ? 'Avisamos por notificação quando sair o resultado.'
                : 'Sorteio ${raffleDateTimeLabel(drawAt)}. Avisamos por '
                      'notificação.',
            style: AppTypography.bodyS.copyWith(
              color: colors.onSurfaceMuted,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _TicketsCard extends StatelessWidget {
  const _TicketsCard({required this.raffle, required this.entry});

  final Raffle raffle;
  final RaffleEntry entry;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final left = raffleBonusLeftLabel(raffle, entry);
    return PrizeCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const PrizeSectionLabel('Suas chances'),
                const SizedBox(height: 4),
                Text(
                  left == null
                      ? raffleTicketsExplanation(entry)
                      : '${raffleTicketsExplanation(entry)} $left',
                  style: AppTypography.bodyS.copyWith(
                    color: colors.onSurfaceMuted,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            '${entry.tickets}',
            key: const Key('raffle-tickets'),
            style: AppTypography.mono(
              fontSize: 34,
              fontWeight: FontWeight.w700,
              color: colors.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReferralCard extends StatelessWidget {
  const _ReferralCard({
    required this.referral,
    required this.link,
    required this.onShare,
    required this.onCopy,
  });

  final RaffleReferral referral;
  final String link;
  final VoidCallback onShare;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return PrizeCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Convide e ganhe chances',
            style: AppTypography.soraRegular(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            raffleReferralRuleLabel(referral),
            style: AppTypography.bodyS.copyWith(color: colors.onSurfaceMuted),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: colors.surfaceRaised,
              borderRadius: BorderRadius.circular(12),
            ),
            child: SelectableText(
              link,
              key: const Key('raffle-referral-link'),
              style: AppTypography.mono(fontSize: 12, color: colors.onSurface),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  key: const Key('raffle-share-link'),
                  onPressed: onShare,
                  icon: const Icon(Icons.ios_share_rounded, size: 18),
                  label: const Text('Compartilhar'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('raffle-copy-link'),
                  onPressed: onCopy,
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: const Text('Copiar'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Só conta amigo que cumpre os requisitos e entra no sorteio.',
            style: AppTypography.bodyS.copyWith(
              fontSize: 11.5,
              color: colors.onSurfaceMuted,
            ),
          ),
        ],
      ),
    );
  }
}
