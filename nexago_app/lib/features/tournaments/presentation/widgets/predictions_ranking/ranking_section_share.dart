import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/auth/auth_providers.dart';
import '../../../domain/predictions/prediction_share_text.dart';
import '../../../domain/predictions/tournament_prediction_entry.dart';
import '../../../domain/predictions/tournament_predictions_logic.dart';
import '../../../domain/predictions/tournament_predictions_providers.dart';
import '../../../domain/tournament_discovery_providers.dart';
import '../predictions/prediction_share_capture.dart';

/// Como terminou o pedido de compartilhar o ranking.
enum RankingShareOutcome {
  shared,

  /// Ninguém palpitou ainda: não há imagem para gerar.
  empty,

  /// O aparelho não devolveu a imagem.
  noImage,
}

/// Gera a imagem do ranking de palpites e abre a folha do aparelho. O que
/// falhar no caminho sobe para quem chamou.
Future<RankingShareOutcome> shareTournamentPredictionRanking(
  BuildContext context,
  WidgetRef ref,
  String tournamentId,
) async {
  // Espera a leitura: "ninguém palpitou" só vale com o ranking carregado.
  final List<TournamentPredictionEntry> entries =
      ref
          .read(tournamentPredictionLeaderboardProvider(tournamentId))
          .valueOrNull ??
      await ref.read(
        tournamentPredictionLeaderboardProvider(tournamentId).future,
      );
  if (!context.mounted) return RankingShareOutcome.shared;
  final rows = _leaderboardRows(ref, tournamentId, entries);
  if (rows.isEmpty) return RankingShareOutcome.empty;

  final url = predictionShareUrl(tournamentId);
  final data = buildPredictionShareData(
    tournamentName: ref
        .read(tournamentDetailProvider(tournamentId))
        .valueOrNull
        ?.name,
    leaderboard: rows,
    url: url,
  );

  final file = await capturePredictionSharePng(data);
  if (file == null) return RankingShareOutcome.noImage;
  if (!context.mounted) return RankingShareOutcome.shared;
  await sharePredictionRankingPng(
    context,
    file,
    predictionShareText(data, url),
  );
  return RankingShareOutcome.shared;
}

List<PredictionLeaderboardRow> _leaderboardRows(
  WidgetRef ref,
  String tournamentId,
  List<TournamentPredictionEntry> entries,
) {
  final cards =
      ref.read(tournamentMatchCardsProvider(tournamentId)).valueOrNull ??
      const [];
  return buildPredictionLeaderboard(
    entries,
    profiles:
        ref
            .read(tournamentPredictionLeaderboardProfilesProvider(tournamentId))
            .valueOrNull ??
        const {},
    matches: [for (final card in cards) card.match],
    currentUserId: ref.read(firebaseAuthProvider).currentUser?.uid,
  );
}
