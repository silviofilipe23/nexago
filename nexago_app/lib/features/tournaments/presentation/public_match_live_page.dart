import 'package:flutter/material.dart';
import 'package:nexago_app/core/layout/nexa_app_bar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexago_app/core/theme/app_spacing.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/core/theme/app_typography.dart';
import 'package:nexago_app/core/ui/nexa_share.dart';

import '../../organizer/domain/match_ops/match_ops_providers.dart';
import '../../organizer/presentation/match_ops/organizer_match_navigation.dart';
import '../domain/tournament_detail_model.dart';
import '../domain/tournament_discovery_providers.dart';
import '../domain/tournament_live_stream.dart';
import '../domain/tournament_match.dart';
import 'focus/widgets/focus_match_card.dart';
import 'public_koc_round_page.dart';
import 'widgets/follow_match_button.dart';
import 'widgets/live_stream/tournament_live_stream_player.dart';
import '../../../core/errors/friendly_error_message.dart';
import 'package:nexago_app/core/router/navigation_helpers.dart';
import 'package:nexago_app/core/router/routes.dart';

/// Live do torneio que mostra ESTA partida: só com ela em andamento e na
/// quadra da câmera. Partida encerrada ou de outra quadra tocaria o vídeo de
/// outro jogo.
TournamentLiveStream? liveStreamForMatch(
  TournamentDetail? tournament,
  TournamentMatch match,
) {
  final stream = tournament?.liveStream;
  if (stream == null || !match.isInProgress) return null;
  return stream.showsCourt(match.courtId) ? stream : null;
}

/// J2 — Transmissão pública (read-only).
///
/// Reaproveita o card de partida do Modo Focus (fotos, placar por sets,
/// badge AO VIVO) em vez de um layout próprio: é o mesmo desenho, então
/// qualquer ajuste ali já reflete aqui. Com a live do YouTube no ar, o vídeo
/// entra acima do card.
class PublicMatchLivePage extends ConsumerStatefulWidget {
  const PublicMatchLivePage({
    super.key,
    required this.tournamentId,
    required this.matchId,
  });

  final String tournamentId;
  final String matchId;

  @override
  ConsumerState<PublicMatchLivePage> createState() =>
      _PublicMatchLivePageState();
}

class _PublicMatchLivePageState extends ConsumerState<PublicMatchLivePage> {
  /// O vídeo do YouTube chega segundos depois do placar, que sai do Firestore
  /// na hora: quem assiste pode esconder o placar para não saber o ponto antes.
  bool _hideScore = false;

  /// Nome da categoria pela oferta do torneio — mesmo padrão de
  /// `FocusArenaSection._categoryNameOf`.
  String _categoryNameOf(TournamentDetail tournament, String categoryId) {
    final id = categoryId.trim();
    if (id.isEmpty) return '';
    for (final offer in tournament.categoryOffers) {
      if (offer.id.trim() == id) return offer.name;
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final tournamentId = widget.tournamentId;
    final matchId = widget.matchId;
    final cardsAsync = ref.watch(organizerMatchCardsByIdProvider(tournamentId));
    final tournament =
        ref.watch(tournamentDetailProvider(tournamentId)).valueOrNull;

    // A partida vem do mesmo stream do corpo; enquanto ela não chega, o botão
    // de seguir simplesmente não aparece na barra.
    final match = cardsAsync.valueOrNull?[matchId]?.match;

    return Scaffold(
      appBar: NexaAppBar(
        leading: rootBackButton(context, AppRoutes.home),
        title: Text(tournament?.name ?? 'Ao vivo'),
        actions: [
          if (match != null) FollowMatchButton(match: match, compact: true),
          IconButton(
            tooltip: 'Compartilhar',
            icon: const Icon(Icons.share_rounded),
            onPressed: () => nexaShareText(
              context,
              publicMatchLivePath(tournamentId, matchId),
            ),
          ),
        ],
      ),
      body: cardsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Text(
            friendlyErrorMessage(
              e,
              action: 'Não foi possível carregar a partida',
              logReason: 'partida_ao_vivo:carregar',
            ),
            textAlign: TextAlign.center,
          ),
        ),
        data: (cards) {
          final card = cards[matchId];
          if (card == null) {
            return const Center(child: Text('Partida não encontrada'));
          }
          // Rodada KOTC não tem placar por sets nem dois lados: o card de duelo
          // sairia vazio. O telão dela é outro desenho.
          if (card.match.isKingOfCourt) {
            return PublicKocRoundPage(
              matchId: matchId,
              match: card.match,
            );
          }
          final categoryName = tournament == null
              ? ''
              : _categoryNameOf(tournament, card.match.categoryId);
          final scoreCard =
              FocusMatchCard(viewModel: card, categoryName: categoryName);
          final stream = liveStreamForMatch(tournament, card.match);
          if (stream == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.screenH),
                child: scoreCard,
              ),
            );
          }
          return SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.screenH),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TournamentLiveStreamPlayer(
                  stream: stream,
                  caption: card.match.courtName ?? '',
                  autoplay: true,
                ),
                const SizedBox(height: AppSpacing.sm),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: _hideScore,
                  onChanged: (value) => setState(() => _hideScore = value),
                  title: const Text('Esconder placar'),
                  subtitle: const Text(
                    'O vídeo chega alguns segundos depois do placar.',
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                if (_hideScore) const _HiddenScore() else scoreCard,
              ],
            ),
          );
        },
      ),
    );
  }
}

class _HiddenScore extends StatelessWidget {
  const _HiddenScore();

  @override
  Widget build(BuildContext context) {
    final colors = context.themeColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceRaised,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Text(
          'Placar escondido para não adiantar o vídeo.',
          textAlign: TextAlign.center,
          style: AppTypography.bodyM.copyWith(color: colors.onSurfaceMuted),
        ),
      ),
    );
  }
}
