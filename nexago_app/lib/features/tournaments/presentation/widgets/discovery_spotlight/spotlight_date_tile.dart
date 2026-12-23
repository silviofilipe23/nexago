import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/discovery_spotlight_models.dart';
import 'spotlight_list_cover.dart';
import 'spotlight_tone.dart';

/// Miniatura da linha: a capa com a data por cima ("17–18" / "JAN").
class SpotlightDateTile extends StatelessWidget {
  const SpotlightDateTile({
    super.key,
    required this.coverUrl,
    required this.sport,
    required this.dateBig,
    required this.dateMonth,
    this.dimmed = false,
  });

  static const double width = 64;
  static const double height = 88;

  /// O atleta das artes de esporte fica à direita da foto.
  static const Alignment _coverAlignment = Alignment(0.84, 0);

  final String? coverUrl;
  final String sport;
  final String dateBig;
  final String dateMonth;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: ClipRRect(
        borderRadius: AppRadii.mdAll,
        child: Stack(
          fit: StackFit.expand,
          children: [
            SpotlightListCover(
              coverUrl: coverUrl,
              sport: sport,
              width: width,
              height: height,
              alignment: _coverAlignment,
              dimmed: dimmed,
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: AppRadii.mdAll,
                border: Border.all(
                  color: AppColors.white.withValues(alpha: 0.12),
                ),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.34, 0.72],
                  colors: [
                    AppColors.canvas.withValues(alpha: 0),
                    AppColors.canvas.withValues(alpha: 0.84),
                  ],
                ),
              ),
            ),
            if (dateBig.isNotEmpty || dateMonth.isNotEmpty)
              Positioned(left: 4, right: 4, bottom: 8, child: _date()),
          ],
        ),
      ),
    );
  }

  Widget _date() {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dateBig.isNotEmpty)
            Text(
              dateBig,
              maxLines: 1,
              style: AppTypography.soraRegular(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
                height: 18 / 16,
                color: dimmed ? AppColors.onSurfaceMuted : AppColors.onSurface,
              ),
            ),
          if (dateMonth.isNotEmpty)
            Text(
              dateMonth,
              maxLines: 1,
              style: AppTypography.monoMeta.copyWith(
                height: 14 / 11,
                color: spotlightToneOnPhoto(SpotlightTone.muted),
              ),
            ),
        ],
      ),
    );
  }
}
