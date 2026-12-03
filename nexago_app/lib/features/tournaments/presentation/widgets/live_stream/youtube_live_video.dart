import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

/// Monta o vídeo da live. É um provider para os testes de widget trocarem por
/// um quadro simples — o player real precisa de WebView, que não existe no
/// ambiente de teste.
typedef LiveStreamVideoBuilder = Widget Function(
  BuildContext context, {
  required String videoId,
  required bool autoplay,
});

final liveStreamVideoBuilderProvider = Provider<LiveStreamVideoBuilder>(
  (ref) => (context, {required videoId, required autoplay}) =>
      YoutubeLiveVideo(videoId: videoId, autoplay: autoplay),
);

/// Player do YouTube embutido (WebView do `youtube_player_iframe`, no modo
/// `youtube-nocookie`). Autoplay só mudo — é a regra dos navegadores, e quem
/// toca no play ouve o som. Quando a mídia troca o link no painel, carrega o
/// vídeo novo no mesmo player em vez de recriar a WebView.
class YoutubeLiveVideo extends StatefulWidget {
  const YoutubeLiveVideo({
    super.key,
    required this.videoId,
    this.autoplay = false,
  });

  final String videoId;
  final bool autoplay;

  @override
  State<YoutubeLiveVideo> createState() => _YoutubeLiveVideoState();
}

class _YoutubeLiveVideoState extends State<YoutubeLiveVideo> {
  late final YoutubePlayerController _controller =
      YoutubePlayerController.fromVideoId(
    videoId: widget.videoId,
    autoPlay: widget.autoplay,
    params: YoutubePlayerParams(
      mute: widget.autoplay,
      showFullscreenButton: true,
      playsInline: true,
      strictRelatedVideos: true,
    ),
  );

  @override
  void didUpdateWidget(covariant YoutubeLiveVideo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoId == widget.videoId) return;
    // `load` dá play; sem autoplay (detalhe do torneio, Focus) só deixa o vídeo
    // novo pronto — senão a troca de link no painel faria todo mundo ouvir som
    // de repente.
    if (widget.autoplay) {
      _controller.loadVideoById(videoId: widget.videoId);
    } else {
      _controller.cueVideoById(videoId: widget.videoId);
    }
  }

  @override
  void dispose() {
    _controller.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return YoutubePlayer(controller: _controller, aspectRatio: 16 / 9);
  }
}
