import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../prize_draw/presentation/widgets/prize_draw_atoms.dart';
import '../../domain/raffle.dart';
import '../../domain/raffle_labels.dart';

const double _heroAspectRatio = 16 / 9;
const double _galleryCardWidth = 148;
const double _galleryImageHeight = 112;

/// Foto do topo (capa ou primeira foto de prêmio).
class RaffleHeroImage extends StatelessWidget {
  const RaffleHeroImage({super.key, required this.imageUrl});

  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final placeholder = Container(
      color: colors.surfaceRaised,
      alignment: Alignment.center,
      child: Icon(
        Icons.card_giftcard_rounded,
        size: 40,
        color: colors.brandText,
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: AspectRatio(
        aspectRatio: _heroAspectRatio,
        child: CachedNetworkImage(
          key: const Key('raffle-hero-image'),
          imageUrl: imageUrl,
          fit: BoxFit.cover,
          placeholder: (_, _) => placeholder,
          errorWidget: (_, _, _) => placeholder,
        ),
      ),
    );
  }
}

/// Prêmios do sorteio: um só vira uma linha com foto; vários viram a
/// galeria horizontal (foto, nome e quantidade de cada um).
class RafflePrizeGallery extends StatelessWidget {
  const RafflePrizeGallery({super.key, required this.prizes});

  final List<RafflePrize> prizes;

  @override
  Widget build(BuildContext context) {
    if (prizes.isEmpty) return const SizedBox.shrink();
    if (prizes.length == 1) return _SinglePrize(prize: prizes.single);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const PrizeSectionLabel('Prêmios'),
        const SizedBox(height: 8),
        SizedBox(
          height: _galleryImageHeight + 86,
          child: ListView.separated(
            key: const Key('raffle-prize-gallery'),
            scrollDirection: Axis.horizontal,
            itemCount: prizes.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (_, i) => _GalleryCard(prize: prizes[i]),
          ),
        ),
      ],
    );
  }
}

class _SinglePrize extends StatelessWidget {
  const _SinglePrize({required this.prize});

  final RafflePrize prize;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final sponsor = raffleSponsorLabel(prize);
    return PrizeCard(
      child: Row(
        children: [
          PrizeImage(imageUrl: prize.imageUrl, size: 64),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  prize.name,
                  style: AppTypography.soraRegular(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    rafflePrizeQuantityLabel(prize),
                    if (sponsor != null) sponsor,
                  ].join(' · '),
                  style: AppTypography.bodyS.copyWith(
                    color: colors.onSurfaceMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GalleryCard extends StatelessWidget {
  const _GalleryCard({required this.prize});

  final RafflePrize prize;

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    final sponsor = prize.sponsorName;
    final url = prize.imageUrl;
    final icon = Icon(
      Icons.card_giftcard_rounded,
      size: 34,
      color: colors.brandText,
    );
    return Container(
      key: ValueKey('raffle-prize-${prize.id}'),
      width: _galleryCardWidth,
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.onSurface.withValues(alpha: 0.08)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: _galleryImageHeight,
            width: double.infinity,
            color: colors.surfaceRaised,
            alignment: Alignment.center,
            child: url == null
                ? icon
                : CachedNetworkImage(
                    imageUrl: url,
                    width: double.infinity,
                    height: _galleryImageHeight,
                    fit: BoxFit.cover,
                    placeholder: (_, _) => icon,
                    errorWidget: (_, _, _) => icon,
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  prize.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.soraRegular(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  sponsor == null
                      ? rafflePrizeQuantityLabel(prize)
                      : '${rafflePrizeQuantityLabel(prize)} · $sponsor',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodyS.copyWith(
                    fontSize: 11.5,
                    color: colors.onSurfaceMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
