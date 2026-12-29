import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../tournaments/presentation/widgets/tournament_cover_image.dart';

/// Fotos do app para quem não tem capa própria.
abstract final class HomePilePhotoAsset {
  static const focus = 'assets/images/sports/match_detail_live_bg.webp';
  static const trophy = 'assets/images/compete/torneios.webp';
  static const podium = 'assets/images/compete/ranking.webp';
}

/// Foto no alto do cartão, saindo da cor da aba em cima e virando [base]
/// embaixo, onde ficam o texto e os botões. Sobre ela o texto é sempre claro.
class HomePilePhoto extends StatelessWidget {
  const HomePilePhoto({
    super.key,
    required this.asset,
    required this.surface,
    this.coverUrl,
    this.sport,
    this.base = defaultBase,
    this.solidFrom = 0.56,
    this.dim = 0.28,
    this.alignment = Alignment.topCenter,
  });

  static const defaultBase = Color(0xFF0D0705);

  final String asset;

  /// Capa do organizador ou, com [sport], a arte do esporte.
  final String? coverUrl;
  final String? sport;

  /// Cor da aba logo acima.
  final Color surface;
  final Color base;

  /// Altura (0 a 1) em que a foto já sumiu.
  final double solidFrom;
  final double dim;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final isDark =
        ThemeData.estimateBrightnessForColor(surface) == Brightness.dark;
    return ExcludeSemantics(
      child: ColoredBox(
        color: base,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Align(
              alignment: Alignment.topCenter,
              child: FractionallySizedBox(
                heightFactor: (solidFrom + 0.16).clamp(0.0, 1.0),
                widthFactor: 1,
                child: _photo(context),
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    base.withValues(alpha: dim),
                    base.withValues(alpha: dim),
                    base,
                  ],
                  stops: [0, solidFrom * 0.35, solidFrom],
                ),
              ),
            ),
            // No escuro a aba escorre para a foto; no claro o papel termina
            // seco, como a borda de uma foto impressa.
            if (isDark)
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [surface, surface.withValues(alpha: 0)],
                    stops: const [0, 0.2],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _photo(BuildContext context) {
    final hasCover = coverUrl?.trim().isNotEmpty ?? false;
    if (!hasCover && sport == null) return _asset();
    return TournamentCoverImage(
      coverUrl: coverUrl,
      sport: sport,
      placeholder: (_) => _asset(),
      artAlignment: const Alignment(0.55, 0),
      memCacheWidth: 900,
    );
  }

  Widget _asset() => Image.asset(
    asset,
    fit: BoxFit.cover,
    alignment: alignment,
    errorBuilder: (_, _, _) => const ColoredBox(color: AppColors.black),
  );
}
