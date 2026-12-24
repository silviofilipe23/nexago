import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../domain/predictions/ranking/prediction_ranking_view.dart';
import 'ranking_palette.dart';

/// Um rosto do ranking: foto redonda ou iniciais. Decorativo, fora da leitura
/// de tela (quem fala o nome é o bloco em volta).
class RankingAvatar extends StatelessWidget {
  const RankingAvatar({
    super.key,
    required PredictionRankingPerson this.person,
    required this.size,
    this.ringColor,
    this.haloColor,
  }) : label = null;

  /// Disco só com texto, para o "+4" da fileira de quem já entrou.
  const RankingAvatar.label({
    super.key,
    required String this.label,
    required this.size,
    this.haloColor,
  }) : person = null,
       ringColor = null;

  /// Maior disco da seção. A foto é sempre pedida ao cache neste tamanho,
  /// para não recarregar quando o palco encolhe e o rosto muda de tamanho.
  static const double maxSize = 80;
  static const double _ringWidth = 2;
  static const double _haloWidth = 2;
  static const double _initialsFactor = 0.32;
  static const double _initialsPadding = 0.12;

  final PredictionRankingPerson? person;
  final String? label;
  final double size;

  /// Anel de medalha, por fora de [size]. Sem ele, um contorno fino.
  final Color? ringColor;

  /// Anel de respiro na cor do que está atrás, por fora do [ringColor]: separa
  /// discos sobrepostos e solta o disco do palco.
  final Color? haloColor;

  @override
  Widget build(BuildContext context) {
    final ring = ringColor;
    final halo = haloColor;
    final ringSpread = ring == null ? 0.0 : _ringWidth;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: RankingPalette.raised,
          boxShadow: [
            if (halo != null)
              BoxShadow(color: halo, spreadRadius: ringSpread + _haloWidth),
            if (ring != null) BoxShadow(color: ring, spreadRadius: ringSpread),
          ],
        ),
        foregroundDecoration: ring != null
            ? null
            : BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: RankingPalette.discOutline),
              ),
        child: _face(context),
      ),
    );
  }

  Widget _face(BuildContext context) {
    final person = this.person;
    final text = Center(
      child: Padding(
        padding: EdgeInsets.all(size * _initialsPadding),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            person?.initials ?? label ?? '',
            maxLines: 1,
            style: AppTypography.soraRegular(
              fontSize: size * _initialsFactor,
              fontWeight: FontWeight.w700,
              color: RankingPalette.ink,
              height: 1.2,
              letterSpacing: -0.3,
            ).copyWith(leadingDistribution: TextLeadingDistribution.even),
          ),
        ),
      ),
    );
    final url = person?.photoUrl?.trim() ?? '';
    if (url.isEmpty) return text;
    return ClipOval(
      child: CachedNetworkImage(
        imageUrl: url,
        fit: BoxFit.cover,
        memCacheWidth: (maxSize * MediaQuery.devicePixelRatioOf(context))
            .round(),
        placeholder: (_, __) => text,
        errorWidget: (_, __, ___) => text,
      ),
    );
  }
}
