import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../domain/predictions/duel/prediction_duel_view.dart';
import '../predictions_ranking/ranking_palette.dart';

/// O disco de um atleta em quadra: foto ou iniciais, com aro e sombra.
class DuelAthleteDisc extends StatelessWidget {
  const DuelAthleteDisc({
    super.key,
    required this.athlete,
    required this.size,
    required this.color,
    required this.ring,
  });

  /// A foto é sempre pedida ao cache neste tamanho, para não recarregar quando
  /// a quadra muda de altura.
  static const double _cacheSize = 96;
  static const double _ringWidth = 2;
  static const double _initialsFactor = 0.38;
  static const double _initialsPadding = 0.12;
  static const Color _shadow = Color(0x66020203);

  final PredictionDuelAthlete athlete;
  final double size;
  final Color color;
  final Color ring;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        boxShadow: [
          const BoxShadow(color: _shadow, offset: Offset(0, 6), blurRadius: 14),
          // O aro é translúcido: por baixo dele vai a areia, não a sombra.
          BoxShadow(color: ring, spreadRadius: _ringWidth),
        ],
      ),
      child: _face(context),
    );
  }

  Widget _face(BuildContext context) {
    final initials = Center(
      child: Padding(
        padding: EdgeInsets.all(size * _initialsPadding),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            athlete.initials,
            maxLines: 1,
            textScaler: TextScaler.noScaling,
            style: AppTypography.soraRegular(
              fontSize: size * _initialsFactor,
              color: RankingPalette.ink,
              height: 1,
            ).copyWith(leadingDistribution: TextLeadingDistribution.even),
          ),
        ),
      ),
    );
    final url = athlete.photoUrl?.trim() ?? '';
    if (url.isEmpty) return initials;
    return ClipOval(
      child: CachedNetworkImage(
        imageUrl: url,
        fit: BoxFit.cover,
        width: size,
        height: size,
        memCacheWidth: (_cacheSize * MediaQuery.devicePixelRatioOf(context))
            .round(),
        placeholder: (_, _) => initials,
        errorWidget: (_, _, _) => initials,
      ),
    );
  }
}
