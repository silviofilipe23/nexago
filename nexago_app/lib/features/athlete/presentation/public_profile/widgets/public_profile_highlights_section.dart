import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../../core/theme/app_spacing.dart';
import '../../../../tournaments/presentation/widgets/tournament_poster/poster_atoms.dart';
import 'profile_photo_viewer.dart';
import 'public_profile_palette.dart';
import 'public_profile_section_parts.dart';
import 'public_profile_snap_strip.dart';

/// Fotos de destaque numa faixa que encaixa; o toque abre em tela cheia.
///
/// Não aparece sem foto: nada de placeholder para quem nunca adicionou.
class PublicProfileHighlightsSection extends StatelessWidget {
  const PublicProfileHighlightsSection({super.key, required this.photoUrls});

  static const double _width = 186;
  static const double _height = 248;

  final List<String> photoUrls;

  @override
  Widget build(BuildContext context) {
    if (photoUrls.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: kPublicProfileSectionGap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const PublicProfileSectionTitle('Destaques'),
          const SizedBox(height: AppSpacing.md),
          PublicProfileSnapStrip(
            label: 'Fotos em destaque',
            itemExtent: _width,
            gap: AppSpacing.sm,
            margin: kPublicProfileCardMargin,
            children: [
              for (final (i, url) in photoUrls.indexed)
                PosterPressable(
                  semanticLabel: 'Abrir foto ${i + 1} de ${photoUrls.length}',
                  onTap: () => openProfilePhotoViewer(
                    context,
                    photoUrls: photoUrls,
                    initialIndex: i,
                  ),
                  child: _Photo(url: url),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Photo extends StatelessWidget {
  const _Photo({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    final blank = ColoredBox(color: PublicProfilePalette.of(context).tile);
    return ClipRRect(
      borderRadius: BorderRadius.circular(kPublicProfileCardRadius),
      child: SizedBox(
        height: PublicProfileHighlightsSection._height,
        child: CachedNetworkImage(
          imageUrl: url,
          fit: BoxFit.cover,
          placeholder: (_, _) => blank,
          errorWidget: (_, _, _) => blank,
        ),
      ),
    );
  }
}
