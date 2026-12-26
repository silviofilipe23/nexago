import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/auth/auth_providers.dart';
import '../../tournament_discovery_providers.dart';
import '../ranking/prediction_ranking_providers.dart';
import 'prediction_duel_source.dart';

/// Os dados da seção "Meus palpites" de um torneio.
///
/// Carrega só até as partidas chegarem. Ranking, perfis e torneio entram
/// quando chegam, e falhar neles não derruba a seção: ela fica sem posição e
/// sem torcida. Depois do primeiro valor, releitura ou erro não a esvaziam.
///
/// O palpite salvo de quem olha não vem aqui: quem monta a sessão espera
/// também `myTournamentPredictionEntryProvider`, porque a ordem da fila é
/// fixada na chegada e depende dele.
final predictionDuelSourceProvider = Provider.autoDispose
    .family<AsyncValue<PredictionDuelSource>, String>((ref, tournamentId) {
      final cardsAsync = ref.watch(tournamentMatchCardsProvider(tournamentId));
      // Observados antes da saída abaixo para as leituras correrem juntas.
      final board = ref
          .watch(predictionRankingBoardProvider(tournamentId))
          .valueOrNull;
      final tournament = ref
          .watch(tournamentDetailProvider(tournamentId))
          .valueOrNull;

      if (!cardsAsync.hasValue) {
        return switch (cardsAsync) {
          AsyncError(:final error, :final stackTrace, isLoading: false) =>
            AsyncError(error, stackTrace),
          _ => const AsyncLoading(),
        };
      }
      return AsyncData(
        PredictionDuelSource(
          allCards: cardsAsync.requireValue,
          tournament: tournament,
          board: board,
          viewerId:
              ref.watch(firebaseAuthProvider).currentUser?.uid.trim() ?? '',
        ),
      );
    });
