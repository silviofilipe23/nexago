import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../prize_draw/presentation/widgets/prize_draw_atoms.dart';
import '../../domain/raffle.dart';
import '../../domain/raffle_entry.dart';
import '../../domain/raffle_labels.dart';
import '../../domain/raffle_logic.dart';

/// Tela A3: "Você ganhou!" (quando é o caso) e o resultado público, por
/// prêmio.
class RaffleResultView extends StatelessWidget {
  const RaffleResultView({
    super.key,
    required this.raffle,
    required this.myWins,
    required this.entry,
    this.onShareWin,
  });

  final Raffle raffle;
  final List<RaffleWinner> myWins;

  /// A entrada do atleta (para o "não foi dessa vez" com o número dele).
  final RaffleEntry? entry;
  final VoidCallback? onShareWin;

  @override
  Widget build(BuildContext context) {
    final results = raffleResultsByPrize(raffle);
    final myEntry = entry;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final win in myWins) ...[
          _YouWonCard(
            win: win,
            prize: raffle.prizeById(win.prizeId),
            drawnAt: raffle.drawnAt,
          ),
          const SizedBox(height: 12),
        ],
        if (myWins.isEmpty && myEntry != null) ...[
          PrizeNotice(
            icon: Icons.confirmation_number_outlined,
            text:
                'Não foi dessa vez. Seu número da sorte era '
                '${formatRaffleLuckyNumber(myEntry.luckyNumber)}. '
                'Fique de olho nos próximos sorteios!',
          ),
          const SizedBox(height: 12),
        ],
        const PrizeSectionLabel('Resultado público'),
        const SizedBox(height: 8),
        if (results.isEmpty)
          const PrizeNotice(
            icon: Icons.hourglass_empty_rounded,
            text: 'O resultado ainda não foi publicado.',
          )
        else
          PrizeCard(
            child: Column(
              children: [
                for (final result in results)
                  for (final winner in result.winners)
                    _WinnerRow(
                      winner: winner,
                      prize: result.prize,
                      isMe: myWins.contains(winner),
                    ),
              ],
            ),
          ),
        if (myWins.isNotEmpty && onShareWin != null) ...[
          const SizedBox(height: 14),
          OutlinedButton.icon(
            key: const Key('raffle-share-win'),
            onPressed: onShareWin,
            icon: const Icon(Icons.ios_share_rounded, size: 18),
            label: const Text('Compartilhar que ganhei'),
          ),
        ],
      ],
    );
  }
}

class _YouWonCard extends StatelessWidget {
  const _YouWonCard({
    required this.win,
    required this.prize,
    required this.drawnAt,
  });

  final RaffleWinner win;
  final RafflePrize? prize;
  final DateTime? drawnAt;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final date = drawnAt;
    final luckyNumber = win.luckyNumber;
    return PrizeCard(
      highlight: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (date != null)
            PrizeSectionLabel('Resultado · ${raffleShortDateLabel(date)}'),
          const SizedBox(height: 4),
          Row(
            children: [
              PrizeImage(imageUrl: prize?.imageUrl, size: 56),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Você ganhou!',
                      key: const Key('raffle-you-won'),
                      style: AppTypography.soraRegular(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: colors.brandText,
                      ),
                    ),
                    Text(
                      prize?.name ?? 'Prêmio do sorteio',
                      style: AppTypography.soraRegular(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: colors.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
              if (luckyNumber != null)
                Text(
                  formatRaffleLuckyNumber(luckyNumber),
                  style: AppTypography.mono(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: colors.brandText,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            win.status == RaffleWinnerStatus.delivered
                ? 'Prêmio entregue. Aproveite!'
                : 'A equipe nexaGO vai chamar você no WhatsApp cadastrado '
                      'para combinar a entrega.',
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

class _WinnerRow extends StatelessWidget {
  const _WinnerRow({
    required this.winner,
    required this.prize,
    required this.isMe,
  });

  final RaffleWinner winner;
  final RafflePrize prize;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final luckyNumber = winner.luckyNumber;
    return Padding(
      key: ValueKey('raffle-winner-${winner.slot}'),
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          _WinnerAvatar(photoUrl: winner.photoUrl, name: winner.publicName),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isMe ? '${winner.publicName} (você)' : winner.publicName,
                  style: AppTypography.soraRegular(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: isMe ? AppColors.brand : colors.onSurface,
                  ),
                ),
                Text(
                  prize.name,
                  style: AppTypography.bodyS.copyWith(
                    color: colors.onSurfaceMuted,
                  ),
                ),
              ],
            ),
          ),
          // Modo "todo mundo": sem número da sorte.
          if (luckyNumber != null)
            Text(
              formatRaffleLuckyNumber(luckyNumber),
              style: AppTypography.mono(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: colors.onSurface,
              ),
            ),
        ],
      ),
    );
  }
}

const double _avatarSize = 36;

/// Foto redonda do ganhador; sem foto, as iniciais ("MS").
class _WinnerAvatar extends StatelessWidget {
  const _WinnerAvatar({required this.photoUrl, required this.name});

  final String? photoUrl;
  final String name;

  String get _initials {
    final parts = name
        .replaceAll('.', '')
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2);
    return parts.map((p) => p[0].toUpperCase()).join();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final initials = Center(
      child: Text(
        _initials,
        style: AppTypography.soraRegular(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: colors.brandText,
        ),
      ),
    );
    final url = photoUrl;
    return Container(
      width: _avatarSize,
      height: _avatarSize,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colors.surfaceRaised,
        border: Border.all(color: AppColors.brand.withValues(alpha: 0.6)),
      ),
      clipBehavior: Clip.antiAlias,
      child: url == null
          ? initials
          : CachedNetworkImage(
              imageUrl: url,
              fit: BoxFit.cover,
              placeholder: (_, _) => initials,
              errorWidget: (_, _, _) => initials,
            ),
    );
  }
}
