import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexago_app/core/theme/app_spacing.dart';

import '../../../domain/tournament_detail_model.dart';
import '../../../domain/tournament_discovery_providers.dart';
import 'tournament_live_stream_player.dart';

/// Bloco da live no topo do detalhe do torneio e da aba Arena do Focus. Some
/// sozinho quando não há live: o doc do torneio chega ao vivo, então o player
/// aparece quando a mídia põe no ar e sai quando ela encerra.
class TournamentLiveStreamSection extends ConsumerWidget {
  const TournamentLiveStreamSection({
    super.key,
    required this.tournament,
    this.padding = const EdgeInsets.fromLTRB(
      AppSpacing.screenH,
      AppSpacing.lg,
      AppSpacing.screenH,
      0,
    ),
  });

  final TournamentDetail tournament;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stream = tournament.liveStream;
    if (stream == null) return const SizedBox.shrink();
    final cards =
        ref.watch(tournamentMatchCardsProvider(tournament.id)).valueOrNull ??
            const [];
    final caption = stream.courtLabel(
      cards
          .map((c) => (courtId: c.match.courtId, courtName: c.match.courtName)),
    );
    return Padding(
      padding: padding,
      child: TournamentLiveStreamPlayer(stream: stream, caption: caption),
    );
  }
}
