import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../domain/podium/tournament_podium_view.dart';
import 'podium_palette.dart';
import 'podium_stage_metrics.dart';

/// Disco com foto ou iniciais, anel e, por fora, um respiro na cor do fundo.
class PodiumAvatarDisc extends StatelessWidget {
  const PodiumAvatarDisc({
    super.key,
    required this.athlete,
    required this.size,
    required this.initialsSize,
    required this.fill,
    required this.ring,
    this.ringWidth = 1,
    this.gap = 0,
    this.gapColor,
    this.cacheSize,
  });

  static const double _initialsPadding = 0.12;

  final PodiumAthleteView athlete;

  /// Diâmetro do rosto; o anel e o respiro ficam por fora dele.
  final double size;
  final double initialsSize;
  final Color fill;
  final Color ring;
  final double ringWidth;
  final double gap;
  final Color? gapColor;

  /// Tamanho pedido ao cache: fixo, para a foto não recarregar encolhendo.
  final double? cacheSize;

  @override
  Widget build(BuildContext context) {
    final url = athlete.photoUrl?.trim() ?? '';
    final initials = Center(
      child: Padding(
        padding: EdgeInsets.all(size * _initialsPadding),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            athlete.initials,
            maxLines: 1,
            style: AppTypography.soraRegular(
              fontSize: initialsSize,
              color: PodiumPalette.of(context).ink,
              height: 1.2,
            ).copyWith(leadingDistribution: TextLeadingDistribution.even),
          ),
        ),
      ),
    );
    final cacheWidth =
        ((cacheSize ?? size) * MediaQuery.devicePixelRatioOf(context)).round();

    return Container(
      width: size + 2 * (ringWidth + gap),
      height: size + 2 * (ringWidth + gap),
      padding: EdgeInsets.all(gap),
      decoration: BoxDecoration(shape: BoxShape.circle, color: gapColor),
      child: Container(
        padding: EdgeInsets.all(ringWidth),
        decoration: BoxDecoration(shape: BoxShape.circle, color: ring),
        child: ClipOval(
          child: ColoredBox(
            color: fill,
            child: url.isEmpty
                ? initials
                : CachedNetworkImage(
                    imageUrl: url,
                    fit: BoxFit.cover,
                    memCacheWidth: cacheWidth,
                    placeholder: (_, __) => initials,
                    errorWidget: (_, __, ___) => initials,
                  ),
          ),
        ),
      ),
    );
  }
}

/// Os rostos em cima do bloco: lado a lado até dois, em grade com três ou
/// quatro. O tamanho do widget é o dos discos; anel e respiro vazam.
class PodiumAvatarGroup extends StatelessWidget {
  const PodiumAvatarGroup({
    super.key,
    required this.athletes,
    required this.size,
    required this.initialsSize,
    required this.ring,
    this.ringWidth = 2,
    this.scale = 1,
  });

  static const int maxShown = 4;
  static const double _pairOverlap = 0.1;
  static const double _gridGap = 8;
  static const double _gridRowOverlap = 4;
  static const double _outerGap = 3;

  final List<PodiumAthleteView> athletes;

  /// Diâmetro com o palco inteiro; [scale] encolhe tudo junto.
  final double size;
  final double initialsSize;
  final Color ring;
  final double ringWidth;
  final double scale;

  /// Largura ocupada, sem a escala.
  static double widthOf(int count, double size) {
    final shown = math.min(count, maxShown);
    if (shown == 0) return 0;
    if (shown >= PodiumStepSizes.gridFrom) return size * 2 + _gridGap;
    return size + (shown - 1) * size * (1 - _pairOverlap);
  }

  /// Altura ocupada, sem a escala.
  static double heightOf(int count, double size) {
    if (count == 0) return 0;
    return count >= PodiumStepSizes.gridFrom
        ? size * 2 - _gridRowOverlap
        : size;
  }

  static Offset _offsetOf(int index, int count, double size) {
    if (count < PodiumStepSizes.gridFrom) {
      return Offset(index * size * (1 - _pairOverlap), 0);
    }
    final columnStep = size + _gridGap;
    final rowStep = size - _gridRowOverlap;
    // Trio: um em cima, dois embaixo.
    if (count == 3) {
      return index == 0
          ? Offset(columnStep / 2, 0)
          : Offset((index - 1) * columnStep, rowStep);
    }
    return Offset((index % 2) * columnStep, (index ~/ 2) * rowStep);
  }

  @override
  Widget build(BuildContext context) {
    final palette = PodiumPalette.of(context);
    final shown = athletes.take(maxShown).toList(growable: false);
    final outer = (ringWidth + _outerGap) * scale;

    return SizedBox(
      width: widthOf(shown.length, size) * scale,
      height: heightOf(shown.length, size) * scale,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (final (i, athlete) in shown.indexed)
            Positioned(
              left: _offsetOf(i, shown.length, size).dx * scale - outer,
              top: _offsetOf(i, shown.length, size).dy * scale - outer,
              child: PodiumAvatarDisc(
                athlete: athlete,
                size: size * scale,
                cacheSize: size,
                initialsSize: initialsSize * scale,
                fill: palette.avatarFill,
                ring: ring,
                ringWidth: ringWidth * scale,
                gap: _outerGap * scale,
                gapColor: palette.ground,
              ),
            ),
        ],
      ),
    );
  }
}
