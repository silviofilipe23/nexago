import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/auth/auth_providers.dart';
import '../../../../../core/profiles/app_user_profile.dart';
import '../../../../../core/profiles/users_repository.dart';
import '../../tournament_discovery_providers.dart';
import '../tournament_predictions_providers.dart';
import 'prediction_ranking_board.dart';
import 'prediction_ranking_person_logic.dart';
import 'prediction_ranking_view.dart';
import 'prediction_ranking_view_logic.dart';

/// A seção Ranking dos palpites de um torneio, pronta para desenhar.
///
/// Carrega até o ranking E as partidas chegarem: sem elas não se sabe se a
/// disputa já começou. Perfis, torneio e o palpite de quem olha entram quando
/// chegam, e falhar não derruba a tela. Partida que falha também não: o
/// ranking vale sozinho.
///
/// Reler o ranking (a cada palpite salvo) não volta ao esqueleto: o
/// `AsyncValue` guarda o valor anterior enquanto a leitura nova não chega.
final predictionRankingViewProvider = Provider.autoDispose
    .family<AsyncValue<PredictionRankingView>, String>(
      (ref, tournamentId) => ref
          .watch(predictionRankingBoardProvider(tournamentId))
          .whenData(buildPredictionRankingView),
    );

typedef PredictionPersonSheetKey = ({String tournamentId, String userId});

/// A folha de uma pessoa do ranking. Nulo enquanto os dados não chegaram ou
/// quando a pessoa não está no ranking.
final predictionPersonSheetProvider = Provider.autoDispose
    .family<PredictionPersonSheet?, PredictionPersonSheetKey>((ref, key) {
      final board = ref
          .watch(predictionRankingBoardProvider(key.tournamentId))
          .valueOrNull;
      return board == null
          ? null
          : buildPredictionPersonSheet(board, userId: key.userId);
    });

/// O quadro do ranking já cruzado, que a seção "Meus palpites" também lê.
final predictionRankingBoardProvider = Provider.autoDispose
    .family<AsyncValue<PredictionRankingBoard>, String>((ref, tournamentId) {
      final entriesAsync = ref.watch(
        tournamentPredictionLeaderboardProvider(tournamentId),
      );
      final cardsAsync = ref.watch(tournamentMatchCardsProvider(tournamentId));
      // Observados antes das saídas abaixo para as leituras correrem juntas.
      final profiles = ref
          .watch(tournamentPredictionLeaderboardProfilesProvider(tournamentId))
          .valueOrNull;
      final tournament = ref
          .watch(tournamentDetailProvider(tournamentId))
          .valueOrNull;
      final viewerEntry = ref
          .watch(myTournamentPredictionEntryProvider(tournamentId))
          .valueOrNull;

      if (!entriesAsync.hasValue) return _pendingFrom(entriesAsync);
      if (!cardsAsync.hasValue && !cardsAsync.hasError) {
        return const AsyncLoading();
      }

      final entries = entriesAsync.requireValue;
      final viewerId =
          ref.watch(firebaseAuthProvider).currentUser?.uid.trim() ?? '';
      final viewerProfile =
          viewerId.isEmpty || entries.any((e) => e.userId == viewerId)
          ? null
          : ref.watch(appUserPublicProfileProvider(viewerId)).valueOrNull;

      return AsyncData(
        buildPredictionRankingBoard(
          entries: entries,
          cards: cardsAsync.valueOrNull,
          profiles: <String, AppUserProfile>{
            ...?profiles,
            if (viewerProfile != null) viewerId: viewerProfile,
          },
          tournament: tournament,
          viewerId: viewerId,
          viewerEntry: viewerEntry,
        ),
      );
    });

/// Carregando ou erro da fonte que ainda não tem valor.
AsyncValue<PredictionRankingBoard> _pendingFrom(AsyncValue<Object?> source) =>
    switch (source) {
      AsyncError(:final error, :final stackTrace, isLoading: false) =>
        AsyncError(error, stackTrace),
      _ => const AsyncLoading(),
    };
