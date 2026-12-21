import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_providers.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../../tournaments/domain/tournament_discovery_providers.dart';
import '../domain/tournament_voting.dart';
import '../domain/tournament_voting_repository.dart';
import '../infrastructure/callable_tournament_voting_service.dart';
import '../infrastructure/firestore_tournament_voting_repository.dart';

typedef VotingKey = ({String tournamentId, String categoryId});

final tournamentVotingRepositoryProvider = Provider<TournamentVotingRepository>(
  (ref) => FirestoreTournamentVotingRepository(ref.watch(firestoreProvider)),
);

final tournamentVotingServiceProvider = Provider<TournamentVotingService>(
  (ref) => CallableTournamentVotingService(),
);

/// Uid da sessão; vazio deslogado.
final votingUidProvider = Provider.autoDispose<String>(
  (ref) => ref.watch(authProvider).valueOrNull?.uid.trim() ?? '',
);

/// Config da votação do torneio. `null` = torneio sem votação.
final votingConfigProvider =
    StreamProvider.autoDispose.family<VotingConfig?, String>(
  (ref, tournamentId) =>
      ref.watch(tournamentVotingRepositoryProvider).watchConfig(tournamentId),
);

/// Standings de todas as categorias do torneio, por `categoryId`.
final votingStandingsByCategoryProvider =
    StreamProvider.autoDispose.family<Map<String, VotingStandings>, String>(
  (ref, tournamentId) => ref
      .watch(tournamentVotingRepositoryProvider)
      .watchStandings(tournamentId),
);

/// Standings de uma categoria; `null` = sem votação (doc ausente).
final votingStandingProvider =
    Provider.autoDispose.family<AsyncValue<VotingStandings?>, VotingKey>(
  (ref, key) => ref
      .watch(votingStandingsByCategoryProvider(key.tournamentId))
      .whenData((all) => all[key.categoryId]),
);

/// Meu voto na categoria. `null` sem voto ou deslogado. Erros do stream
/// (a rule nega a leitura do doc ainda inexistente) viram `null` (RD5).
///
/// Depois de `castVote`, a tela deve chamar
/// `ref.invalidate(myVotingBallotProvider(key))` para reabrir o listener,
/// que a rule derrubou quando o doc ainda não existia.
final myVotingBallotProvider =
    StreamProvider.autoDispose.family<VotingBallot?, VotingKey>((ref, key) {
  final uid = ref.watch(votingUidProvider);
  if (uid.isEmpty) return Stream.value(null);
  return ref.watch(tournamentVotingRepositoryProvider).watchBallot(
        tournamentId: key.tournamentId,
        categoryId: key.categoryId,
        uid: uid,
      );
});

/// Prêmios de destaque do atleta (selo no perfil), do mais recente ao mais antigo.
final athleteVotingAwardsProvider =
    FutureProvider.autoDispose.family<List<VotingAward>, String>(
  (ref, uid) => uid.isEmpty
      ? Future.value(const <VotingAward>[])
      : ref.watch(tournamentVotingRepositoryProvider).fetchAwards(uid),
);

/// Nome do torneio (card para compartilhar); vazio enquanto carrega.
final votingTournamentNameProvider =
    Provider.autoDispose.family<String, String>(
  (ref, tournamentId) =>
      ref
          .watch(tournamentDetailProvider(tournamentId))
          .valueOrNull
          ?.name
          .trim() ??
      '',
);

/// O detalhe do torneio (nomes do card) já respondeu — com dado ou com erro:
/// o card não sai com o nome em branco enquanto carrega.
final votingNamesReadyProvider = Provider.autoDispose.family<bool, String>(
  (ref, tournamentId) =>
      !ref.watch(tournamentDetailProvider(tournamentId)).isLoading,
);

const _categoryFallback = 'Categoria';

/// Nome da categoria no torneio (nunca o id cru): "Categoria" sem o nome.
final votingCategoryNameProvider =
    Provider.autoDispose.family<String, VotingKey>((ref, key) {
  final offers = ref
          .watch(tournamentDetailProvider(key.tournamentId))
          .valueOrNull
          ?.categoryOffers ??
      const [];
  final name = offers
      .where((c) => c.id == key.categoryId)
      .map((c) => c.name.trim())
      .where((n) => n.isNotEmpty)
      .firstOrNull;
  return name ?? _categoryFallback;
});
