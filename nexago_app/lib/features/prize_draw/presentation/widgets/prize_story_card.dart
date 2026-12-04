import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../arenas/domain/booking_story.dart';
import '../../../arenas/presentation/widgets/booking_story/booking_story_card.dart';
import '../../domain/prize_story.dart';
import 'prize_story_parts.dart';

/// A arte 9:16 do ganhador na base 360×640 (capturada em 3× = 1080×1920).
/// Cores fixas: é peça para o Instagram, não segue o tema do app. O topo
/// começa em [topSafe] e o conteúdo termina [bottomSafe] antes da base —
/// ~14% de zona livre para a barra de perfil e a caixa de resposta.
class PrizeStoryCard extends StatelessWidget {
  const PrizeStoryCard({
    super.key,
    required this.data,
    required this.variant,
    this.photo,
    this.photoTransform,
  });

  static const Size size = Size(360, 640);
  static const double topSafe = 92;
  static const double bottomSafe = 100;

  final PrizeStoryData data;
  final PrizeStoryVariant variant;

  /// Fundo da variação com foto (fica só no aparelho).
  final Uint8List? photo;

  /// Enquadramento da foto (arrastar/pinçar), compartilhado com a prévia.
  final TransformationController? photoTransform;

  @override
  Widget build(BuildContext context) {
    final bytes = photo;
    final withPhoto = variant == PrizeStoryVariant.photo && bytes != null;
    // Texto fora do AppTextScaler: a arte sai igual em qualquer aparelho.
    return MediaQuery(
      data: (MediaQuery.maybeOf(context) ?? const MediaQueryData()).copyWith(
        textScaler: TextScaler.noScaling,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: SizedBox.fromSize(
          size: size,
          child: ClipRect(
            child: withPhoto
                ? _PhotoLayout(
                    data: data,
                    photo: bytes,
                    transform: photoTransform,
                  )
                : _StandardLayout(data: data),
          ),
        ),
      ),
    );
  }
}

/// 06: fundo escuro com brasa, avatar e o brinde no centro.
class _StandardLayout extends StatelessWidget {
  const _StandardLayout({required this.data});

  final PrizeStoryData data;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            color: Color(0xFF0B0B0C),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF3A1A08), Color(0xFF0B0B0C), Color(0xFF050505)],
              stops: [0, 0.55, 1],
            ),
          ),
        ),
        Positioned(
          top: PrizeStoryCard.topSafe,
          left: 24,
          right: 24,
          bottom: PrizeStoryCard.bottomSafe,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const BookingStoryWordmark(light: false, ink: storyInk),
              const SizedBox(height: 12),
              StoryKicker(
                data.tournamentName.isEmpty
                    ? 'Sorteio de brindes'
                    : 'Sorteio de brindes · ${data.tournamentName}',
                maxLines: 2,
              ),
              const Spacer(),
              const StoryHeadline(fontSize: 66),
              const SizedBox(height: 18),
              StoryPrizeBlock(data: data),
              const Spacer(),
              _AthleteRow(data: data),
            ],
          ),
        ),
      ],
    );
  }
}

class _AthleteRow extends StatelessWidget {
  const _AthleteRow({required this.data});

  final PrizeStoryData data;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        BookingStoryAvatar(
          person: BookingStoryPerson(
            firstName: data.athleteName,
            initials: data.initials,
            avatarUrl: data.athletePhotoUrl,
          ),
          hue: BookingStoryAvatar.hues.first,
          borderColor: AppColors.brand,
          size: 46,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            data.athleteName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: storyText(fontSize: 16, fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(width: 10),
        StoryLuckyNumber(label: data.luckyNumberLabel),
      ],
    );
  }
}

/// 06c: a foto ocupa tudo, o texto desce para a base sobre um degradê, o
/// brinde vira uma faixa compacta e o avatar sai.
class _PhotoLayout extends StatelessWidget {
  const _PhotoLayout({
    required this.data,
    required this.photo,
    required this.transform,
  });

  final PrizeStoryData data;
  final Uint8List photo;
  final TransformationController? transform;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Color(0xFF050505)),
        InteractiveViewer(
          transformationController: transform,
          minScale: 1,
          maxScale: 5,
          clipBehavior: Clip.hardEdge,
          child: SizedBox.fromSize(
            size: PrizeStoryCard.size,
            child:
                Image.memory(photo, fit: BoxFit.cover, gaplessPlayback: true),
          ),
        ),
        const IgnorePointer(child: StoryPhotoScrims()),
        Positioned(
          top: PrizeStoryCard.topSafe,
          left: 24,
          right: 24,
          child: IgnorePointer(
            child: Row(
              children: [
                const BookingStoryWordmark(light: false, ink: storyInk),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    data.tournamentName,
                    textAlign: TextAlign.right,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: storyText(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ),
        Positioned(
          left: 24,
          right: 24,
          bottom: PrizeStoryCard.bottomSafe,
          child: IgnorePointer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const StoryKicker('Sorteio de brindes'),
                const SizedBox(height: 4),
                const StoryHeadline(fontSize: 56),
                const SizedBox(height: 12),
                StoryPrizeStrip(data: data),
                const SizedBox(height: 12),
                Text(
                  '${data.athleteName} · NÚMERO DA SORTE '
                  '${data.luckyNumberLabel}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: storyMono(fontSize: 11, letterSpacing: 1.1),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
