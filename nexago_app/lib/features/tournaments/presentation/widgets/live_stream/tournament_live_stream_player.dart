import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexago_app/core/links/open_external_url.dart';
import 'package:nexago_app/core/theme/app_spacing.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';

import '../../../domain/tournament_live_stream.dart';
import '../tournament_match_live_badge.dart';
import 'youtube_live_video.dart';

/// Live do torneio no app: selo AO VIVO, o vídeo do YouTube embutido (16:9) e
/// "Abrir no YouTube" sempre à mão — o player embutido falha quando o canal
/// desliga a incorporação ou marca o vídeo como "para crianças", e a WebView
/// não avisa o app. Mesmo desenho do `nx-live-stream-player` dos portais.
class TournamentLiveStreamPlayer extends ConsumerWidget {
  const TournamentLiveStreamPlayer({
    super.key,
    required this.stream,
    this.caption = '',
    this.autoplay = false,
  });

  final TournamentLiveStream stream;

  /// Linha ao lado do selo, ex.: "Quadra 1".
  final String caption;
  final bool autoplay;

  Future<void> _openOnYoutube(BuildContext context) async {
    final opened = await openExternalUrl(stream.watchUri.toString());
    if (opened || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Não foi possível abrir o YouTube.')),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.themeColors;
    final buildVideo = ref.watch(liveStreamVideoBuilderProvider);
    return Semantics(
      container: true,
      label: 'Transmissão ao vivo',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              _LiveTag(color: colors.live),
              if (caption.isNotEmpty) ...[
                const SizedBox(width: AppSpacing.sm),
                Flexible(
                  child: Text(
                    caption,
                    style: AppTypography.labelS
                        .copyWith(color: colors.onSurfaceMuted),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: ColoredBox(
                color: Colors.black,
                child: buildVideo(
                  context,
                  videoId: stream.videoId,
                  autoplay: autoplay,
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _openOnYoutube(context),
              icon: const Icon(Icons.open_in_new_rounded, size: 16),
              label: const Text('Abrir no YouTube'),
            ),
          ),
        ],
      ),
    );
  }
}

class _LiveTag extends StatelessWidget {
  const _LiveTag({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const TournamentMatchCardLiveDot(color: Colors.white),
            const SizedBox(width: 6),
            Text(
              'AO VIVO',
              style: AppTypography.eyebrow.copyWith(color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}
