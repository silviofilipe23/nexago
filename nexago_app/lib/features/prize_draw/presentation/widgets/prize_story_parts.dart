import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/prize_story.dart';

/// Tinta clara das artes (fundo sempre escuro).
const Color storyInk = Color(0xFFF4F4F5);

TextStyle storyText({
  required double fontSize,
  FontWeight fontWeight = FontWeight.w500,
  Color color = storyInk,
  double? height,
}) =>
    AppTypography.soraRegular(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
    );

TextStyle storyMono({
  required double fontSize,
  double letterSpacing = 1.4,
  FontWeight fontWeight = FontWeight.w600,
  Color color = const Color(0xC7F4F4F5),
}) =>
    AppTypography.mono(
      fontSize: fontSize,
      letterSpacing: letterSpacing,
      fontWeight: fontWeight,
      color: color,
    );

class StoryKicker extends StatelessWidget {
  const StoryKicker(this.text, {super.key, this.maxLines = 1});

  final String text;
  final int maxLines;

  @override
  Widget build(BuildContext context) => Text(
        text.toUpperCase(),
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: storyMono(fontSize: 10.5, color: AppColors.brandHover),
      );
}

/// "Ganhei!" — encolhe se precisar, nunca quebra.
class StoryHeadline extends StatelessWidget {
  const StoryHeadline({super.key, required this.fontSize});

  final double fontSize;

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          'Ganhei!',
          maxLines: 1,
          style: AppTypography.soraRegular(
            fontSize: fontSize,
            fontWeight: FontWeight.w800,
            letterSpacing: -fontSize * 0.04,
            height: 0.95,
            color: storyInk,
          ),
        ),
      );
}

/// Foto do brinde (sem fade: a captura sai com o que estiver pintado) ou o
/// ícone de presente.
class StoryPrizePicture extends StatelessWidget {
  const StoryPrizePicture({super.key, required this.url, required this.size});

  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final icon = Icon(
      Icons.card_giftcard_rounded,
      size: size * 0.46,
      color: AppColors.brandHover,
    );
    final link = url;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFF1B1B1F),
        borderRadius: BorderRadius.circular(size * 0.2),
        border: Border.all(color: const Color(0x24FFFFFF)),
      ),
      clipBehavior: Clip.antiAlias,
      child: link == null
          ? icon
          : Image(
              image: CachedNetworkImageProvider(link),
              fit: BoxFit.cover,
              frameBuilder: (_, child, frame, sync) =>
                  frame == null && !sync ? icon : child,
              errorBuilder: (_, _, _) => icon,
            ),
    );
  }
}

/// Bloco do brinde na arte padrão: foto grande, nome e apoiador.
class StoryPrizeBlock extends StatelessWidget {
  const StoryPrizeBlock({super.key, required this.data});

  final PrizeStoryData data;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0x14FFFFFF),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.brand.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          StoryPrizePicture(url: data.prizeImageUrl, size: 96),
          const SizedBox(width: 14),
          Expanded(child: _PrizeText(data: data, nameSize: 19, maxLines: 3)),
        ],
      ),
    );
  }
}

/// Faixa compacta do brinde na arte com foto.
class StoryPrizeStrip extends StatelessWidget {
  const StoryPrizeStrip({super.key, required this.data});

  final PrizeStoryData data;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0x8C050505),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x2EFFFFFF)),
      ),
      child: Row(
        children: [
          StoryPrizePicture(url: data.prizeImageUrl, size: 44),
          const SizedBox(width: 10),
          Expanded(child: _PrizeText(data: data, nameSize: 14, maxLines: 2)),
        ],
      ),
    );
  }
}

class _PrizeText extends StatelessWidget {
  const _PrizeText({
    required this.data,
    required this.nameSize,
    required this.maxLines,
  });

  final PrizeStoryData data;
  final double nameSize;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final sponsor = data.sponsorLabel;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          data.prizeName,
          maxLines: maxLines,
          overflow: TextOverflow.ellipsis,
          style: storyText(
            fontSize: nameSize,
            fontWeight: FontWeight.w800,
            height: 1.15,
          ),
        ),
        if (sponsor != null) ...[
          const SizedBox(height: 4),
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'Oferecido por '),
                TextSpan(
                  text: sponsor,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: storyText(
              fontSize: nameSize * 0.68,
              color: const Color(0xC7F4F4F5),
            ),
          ),
        ],
      ],
    );
  }
}

/// "NÚMERO DA SORTE 047".
class StoryLuckyNumber extends StatelessWidget {
  const StoryLuckyNumber({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('NÚMERO DA SORTE', style: storyMono(fontSize: 8.5)),
        Text(
          label,
          style: storyMono(
            fontSize: 26,
            fontWeight: FontWeight.w700,
            letterSpacing: 2,
            color: AppColors.brandHover,
          ),
        ),
      ],
    );
  }
}

/// Degradês da arte com foto: um leve no topo (marca) e um escuro na base
/// (texto).
class StoryPhotoScrims extends StatelessWidget {
  const StoryPhotoScrims({super.key});

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0x99000000),
            Color(0x00000000),
            Color(0x00000000),
            Color(0xB3000000),
            Color(0xF2000000),
          ],
          stops: [0, 0.26, 0.42, 0.68, 1],
        ),
      ),
    );
  }
}
