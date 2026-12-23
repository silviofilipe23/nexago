import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radii.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../domain/discovery_spotlight_models.dart';
import '../tournament_cover_image.dart';
import 'spotlight_pill.dart';
import 'spotlight_tone.dart';

/// Pôster de um torneio ou liga: capa em tela cheia do card, selo no alto e
/// o nome grande embaixo.
///
/// É sempre foto escurecida com texto claro, nos dois temas: quem dá o
/// contraste é o degradê, não a superfície do tema.
class SpotlightPosterCard extends StatelessWidget {
  const SpotlightPosterCard({
    super.key,
    required this.item,
    required this.isCurrent,
    required this.onTap,
  });

  /// Abaixo destas alturas (na escala 1x do texto) o pôster aperta a
  /// tipografia e, no menor, abre mão do subtítulo para o nome caber.
  static const double _compactHeight = 280;
  static const double _tightHeight = 200;

  /// Os tamanhos do pôster são fixos: acima disto o nome não caberia.
  static const double _maxTextScale = 1.5;

  /// Largura de decodificação da capa: cobre o pôster em 3x sem carregar a
  /// foto de câmera em resolução cheia.
  static const int _coverCacheWidth = 960;

  static const Color _scrim = AppColors.canvas;
  static const Color _subtitleInk = Color(0xFFC2C2CA);

  final SpotlightItem item;
  final bool isCurrent;
  final VoidCallback onTap;

  String get _semanticsLabel => [
        item.title,
        if (item.badgeLabel.isNotEmpty) item.badgeLabel,
        if (item.statusLabel.isNotEmpty) item.statusLabel,
        '${item.dateBig} ${item.dateMonth}'.trim(),
      ].where((part) => part.isNotEmpty).join('. ');

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: isCurrent,
      label: _semanticsLabel,
      onTap: onTap,
      excludeSemantics: true,
      child: ClipRRect(
        borderRadius: AppRadii.xlAll,
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: _maxTextScale,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final textScale = MediaQuery.textScalerOf(context).scale(1);
              final roomy = constraints.maxHeight / textScale;
              final density = roomy < _tightHeight
                  ? _PosterDensity.tight
                  : roomy < _compactHeight
                      ? _PosterDensity.compact
                      : _PosterDensity.regular;
              final compact = density != _PosterDensity.regular;
              return Stack(
                fit: StackFit.expand,
                children: [
                  TournamentCoverImage(
                    coverUrl: item.coverUrl,
                    sport: item.sport,
                    memCacheWidth: _coverCacheWidth,
                    placeholder: (_) => const _PosterFallback(),
                  ),
                  const _PosterScrim(),
                  Padding(
                    padding: EdgeInsets.fromLTRB(20, 16, 20, compact ? 16 : 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (item.badgeLabel.isEmpty)
                          const SizedBox(height: 24)
                        else
                          SpotlightPill(
                            label: item.badgeLabel,
                            color: spotlightToneOnPhoto(item.badgeTone),
                            background: _scrim.withValues(alpha: 0.82),
                          ),
                        _PosterTitles(item: item, density: density),
                      ],
                    ),
                  ),
                  Positioned.fill(
                    child: Material(
                      type: MaterialType.transparency,
                      child: InkWell(onTap: onTap),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

enum _PosterDensity { regular, compact, tight }

class _PosterTitles extends StatelessWidget {
  const _PosterTitles({required this.item, required this.density});

  final SpotlightItem item;
  final _PosterDensity density;

  @override
  Widget build(BuildContext context) {
    final compact = density != _PosterDensity.regular;
    final tight = density == _PosterDensity.tight;
    final titleSize = compact ? 22.0 : 28.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (item.eyebrow.isNotEmpty)
          Text(
            item.eyebrow,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.mono(
              fontSize: 11,
              color: AppColors.brandHover,
              letterSpacing: 1.2,
              height: 16 / 11,
            ),
          ),
        const SizedBox(height: 4),
        Text(
          item.title,
          maxLines: tight ? 1 : (compact ? 2 : 3),
          overflow: TextOverflow.ellipsis,
          style: AppTypography.soraRegular(
            fontSize: titleSize,
            fontWeight: FontWeight.w800,
            color: AppColors.onSurface,
            letterSpacing: -0.7,
            height: compact ? 26 / 22 : 32 / 28,
          ),
        ),
        if (!tight && item.posterSubtitle.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            item.posterSubtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.soraRegular(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: SpotlightPosterCard._subtitleInk,
              height: 20 / 13,
            ),
          ),
        ],
      ],
    );
  }
}

/// Escurece o topo (selo) e o terço de baixo (nome) e desenha o fio claro
/// da borda.
class _PosterScrim extends StatelessWidget {
  const _PosterScrim();

  @override
  Widget build(BuildContext context) {
    const scrim = SpotlightPosterCard._scrim;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: AppRadii.xlAll,
        border: Border.all(color: AppColors.white.withValues(alpha: 0.14)),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0, 0.24, 0.46, 0.74, 1],
          colors: [
            scrim.withValues(alpha: 0.30),
            scrim.withValues(alpha: 0),
            scrim.withValues(alpha: 0),
            scrim.withValues(alpha: 0.84),
            scrim.withValues(alpha: 0.96),
          ],
        ),
      ),
    );
  }
}

/// Fundo do pôster quando não há capa nem arte do esporte.
class _PosterFallback extends StatelessWidget {
  const _PosterFallback();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF3A1A08), AppColors.surfaceCard],
        ),
      ),
    );
  }
}
