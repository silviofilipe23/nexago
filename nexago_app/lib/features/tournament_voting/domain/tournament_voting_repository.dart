import 'tournament_voting.dart';

/// Leitura ao vivo da votação. Escrita só pela callable ([TournamentVotingService]).
abstract interface class TournamentVotingRepository {
  /// `null` = torneio sem votação.
  Stream<VotingConfig?> watchConfig(String tournamentId);

  /// Standings públicos de todas as categorias, por `categoryId`.
  Stream<Map<String, VotingStandings>> watchStandings(String tournamentId);

  /// Meu voto na categoria; `null` sem voto. Nunca erra: o doc ainda não
  /// existe antes do 1º voto e a rule nega a leitura (RD5).
  Stream<VotingBallot?> watchBallot({
    required String tournamentId,
    required String categoryId,
    required String uid,
  });

  /// Prêmios do atleta, do mais recente para o mais antigo.
  Future<List<VotingAward>> fetchAwards(String uid);
}

abstract interface class TournamentVotingService {
  Future<CastVoteResult> castVote({
    required String tournamentId,
    required String categoryId,
    required String candidateUid,
  });
}
