import 'package:cloud_functions/cloud_functions.dart';

import '../../../core/firebase/functions_region.dart';
import '../domain/tournament_voting.dart';
import '../domain/tournament_voting_repository.dart';

/// Callable do atleta: `castTournamentVote`.
class CallableTournamentVotingService implements TournamentVotingService {
  CallableTournamentVotingService({FirebaseFunctions? functions})
      : _functionsOverride = functions;

  final FirebaseFunctions? _functionsOverride;

  FirebaseFunctions get _functions => _functionsOverride ?? nexagoFunctions;

  @override
  Future<CastVoteResult> castVote({
    required String tournamentId,
    required String categoryId,
    required String candidateUid,
  }) async {
    final result = await _functions
        .httpsCallable('castTournamentVote')
        .call(<String, dynamic>{
      'tournamentId': tournamentId,
      'categoryId': categoryId,
      'candidateUid': candidateUid,
    });
    return CastVoteResult.fromMap(result.data);
  }
}
