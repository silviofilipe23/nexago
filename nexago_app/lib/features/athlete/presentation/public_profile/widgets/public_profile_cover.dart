import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../../widgets/athlete_profile_cover_image.dart';
import 'public_profile_metrics.dart';
import 'public_profile_palette.dart';
import 'public_profile_sheet_controller.dart';

/// A capa de borda a borda: sobe devagar, aproxima e escurece enquanto a folha
/// avança, e estica quando a folha é puxada para baixo.
class PublicProfileCover extends StatelessWidget {
  const PublicProfileCover({
    super.key,
    required this.photoUrl,
    required this.sportFirestoreId,
    required this.metrics,
    required this.sheet,
  });

  static const double _rise = 96;
  static const double _zoom = 1.12;
  static const double _stretch = 620;
  static const double _veil = 0.62;

  /// O degradê do pé acompanha a identidade, que é ancorada na folha.
  static const double _footReach = 354;
  static const double _topShade = 150;

  /// Folga para a foto subir sem mostrar o fundo.
  static const double _bleed = 17;

  /// Cama do título, do ranking e do nome completo, brancos nos dois temas.
  static const footGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color(0x00020203),
      Color(0x9E020203),
      Color(0xE6020203),
      PublicProfileStageColors.ground,
    ],
    stops: [0, 0.38, 0.68, 0.86],
  );

  static const _topGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0x9E020203), Color(0x00020203)],
  );

  final String? photoUrl;
  final String? sportFirestoreId;
  final PublicProfileMetrics metrics;
  final PublicProfileSheetController sheet;

  @override
  Widget build(BuildContext context) => ClipRect(
        child: SizedBox(
          height: metrics.coverHeight,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: metrics.coverHeight + _bleed,
                child: AnimatedBuilder(
                  animation: sheet.scroll,
                  builder: (_, child) {
                    final q = sheet.motion;
                    return Transform.translate(
                      offset: Offset(0, -_rise * q),
                      child: Transform.scale(
                        alignment: Alignment.topCenter,
                        scale: (1 + sheet.pull / _stretch) *
                            lerpDouble(1, _zoom, q)!,
                        child: child,
                      ),
                    );
                  },
                  child: RepaintBoundary(
                    child: AthleteProfileCoverImage(
                      coverPhotoUrl: photoUrl,
                      sportFirestoreId: sportFirestoreId,
                      // Nas artes o atleta mora no terço direito.
                      artAlignment: const Alignment(0.82, 0),
                    ),
                  ),
                ),
              ),
              const Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: _topShade,
                child: DecoratedBox(
                  decoration: BoxDecoration(gradient: _topGradient),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: metrics.restTop - _footReach,
                bottom: 0,
                child: const DecoratedBox(
                  decoration: BoxDecoration(gradient: footGradient),
                ),
              ),
              AnimatedBuilder(
                animation: sheet.scroll,
                builder: (_, _) => ColoredBox(
                  color: PublicProfileStageColors.ground
                      .withValues(alpha: _veil * sheet.progress),
                ),
              ),
            ],
          ),
        ),
      );
}
