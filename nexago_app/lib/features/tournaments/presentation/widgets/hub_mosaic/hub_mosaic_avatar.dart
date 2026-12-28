import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:nexago_app/core/text/safe_display_text.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_palette.dart';

/// Uma pessoa numa pilha de avatares do mosaico.
@immutable
class HubMosaicPerson {
  const HubMosaicPerson({
    required this.initials,
    required this.color,
    this.imageUrl,
    this.isOnline = false,
  });

  final String initials;
  final Color color;
  final String? imageUrl;
  final bool isOnline;
}

/// Tinta das iniciais: as cores de atleta são claras nos dois temas.
const Color _avatarInk = Color(0xFF0A0A0A);

/// Pilha de avatares que se cobrem da direita para a esquerda. Quem fica por
/// baixo tem as iniciais puxadas para a parte que aparece.
class HubMosaicAvatarStack extends StatelessWidget {
  const HubMosaicAvatarStack({
    super.key,
    required this.people,
    required this.density,
    this.overlap,
  });

  final List<HubMosaicPerson> people;
  final HubMosaicDensity density;

  /// Quanto cada avatar cobre do anterior; `null` usa o da fileira de cinco.
  final double? overlap;

  static double diameterOf(HubMosaicDensity density) =>
      density == HubMosaicDensity.compact ? 32 : 36;

  /// Menor pedaço visível de quem está por baixo: abaixo disso as iniciais
  /// somem, e é melhor mostrar menos gente.
  static const double _minStep = 25;

  @override
  Widget build(BuildContext context) {
    final overlap =
        this.overlap ?? (density == HubMosaicDensity.compact ? 5 : 9);
    return LayoutBuilder(
      builder: (context, constraints) {
        // Com a letra do sistema maior sobra menos altura: a bola encolhe.
        final diameter = math.min(diameterOf(density), constraints.maxHeight);
        final free = constraints.maxWidth - diameter;
        final fitting =
            free.isFinite ? (free / _minStep).floor() + 1 : people.length;
        final count = people.length.clamp(0, fitting < 1 ? 1 : fitting);
        if (count == 0) return const SizedBox.shrink();
        final natural = diameter - overlap;
        final step = count == 1 || !free.isFinite
            ? natural
            : (free / (count - 1)).clamp(0.0, natural);
        return SizedBox(
          width: diameter + step * (count - 1),
          height: diameter,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (var i = 0; i < count; i++)
                Positioned(
                  left: step * i,
                  child: HubMosaicAvatar(
                    person: people[i],
                    diameter: diameter,
                    covered: i == count - 1 ? 0 : diameter - step,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Avatar redondo com aro na cor da peça: foto quando há, senão iniciais.
class HubMosaicAvatar extends StatelessWidget {
  const HubMosaicAvatar({
    super.key,
    required this.person,
    required this.diameter,
    this.covered = 0,
  });

  final HubMosaicPerson person;
  final double diameter;

  /// Faixa da direita que o próximo avatar cobre.
  final double covered;

  static const double _ring = 2;
  static const double _dot = 11;
  static const double _initialsSize = 11;

  /// Só a bola encolhida (letra do sistema grande) reduz as iniciais.
  static const double _initialsRatio = 0.35;

  @override
  Widget build(BuildContext context) {
    final palette = HubMosaicPalette.of(context);
    final ring = Color.lerp(palette.tileTop, palette.tileBottom, 0.5) ??
        palette.tileBottom;
    final url = person.imageUrl?.trim() ?? '';
    return SizedBox.square(
      dimension: diameter,
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(color: ring, shape: BoxShape.circle),
            child: Padding(
              padding: const EdgeInsets.all(_ring),
              child: ClipOval(
                child: ColoredBox(
                  color: person.color,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _initials(),
                      if (url.isNotEmpty) _photo(context, url),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (person.isOnline)
            // À esquerda: à direita ficaria sob o próximo avatar.
            Positioned(
              left: -_ring,
              bottom: -_ring,
              child: Container(
                key: const Key('hub-mosaic-avatar-online'),
                width: _dot,
                height: _dot,
                decoration: BoxDecoration(
                  color: palette.online,
                  shape: BoxShape.circle,
                  border: Border.all(color: ring, width: _ring),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _initials() => Padding(
        padding: EdgeInsets.only(right: covered <= 0 ? 0 : covered - _ring),
        child: Center(
          child: Text(
            sanitizeUtf16(person.initials),
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.visible,
            textScaler: TextScaler.noScaling,
            style: AppTypography.soraRegular(
              fontSize: math.min(_initialsSize, diameter * _initialsRatio),
              fontWeight: FontWeight.w700,
              color: _avatarInk,
              letterSpacing: -0.2,
              height: 1,
            ),
          ),
        ),
      );

  /// Decodifica no tamanho exibido. Sem rede, ficam as iniciais de baixo.
  Widget _photo(BuildContext context, String url) => CachedNetworkImage(
        imageUrl: url,
        fit: BoxFit.cover,
        memCacheWidth:
            (diameter * MediaQuery.devicePixelRatioOf(context)).round(),
        errorWidget: (_, _, _) => const SizedBox.shrink(),
      );
}
