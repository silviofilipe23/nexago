import 'package:cloud_functions/cloud_functions.dart';

import '../../../core/firebase/functions_region.dart';
import '../domain/raffle_entry.dart';
import '../domain/raffle_labels.dart';
import '../domain/raffle_parsing.dart';
import '../domain/raffle_repository.dart';

/// Callables do atleta: `getRaffleEligibility` e `joinRaffle`.
class CallableRaffleService implements RaffleService {
  CallableRaffleService({FirebaseFunctions? functions})
    : _functionsOverride = functions;

  final FirebaseFunctions? _functionsOverride;

  FirebaseFunctions get _functions => _functionsOverride ?? nexagoFunctions;

  @override
  Future<RaffleEligibility> eligibility({
    required String raffleId,
    required String uid,
  }) async {
    final result = await _functions.httpsCallable('getRaffleEligibility').call(
      <String, dynamic>{'raffleId': raffleId},
    );
    return RaffleEligibility.fromMap(uid, result.data);
  }

  @override
  Future<JoinRaffleResult> join({
    required String raffleId,
    required String uid,
    List<String> declaredRequirementIds = const [],
    String? instagramHandle,
    String? ref,
  }) async {
    try {
      final result = await _functions
          .httpsCallable('joinRaffle')
          .call(<String, dynamic>{
            'raffleId': raffleId,
            'declaredRequirementIds': declaredRequirementIds,
            if (instagramHandle != null) 'instagramHandle': instagramHandle,
            if (ref != null && ref.isNotEmpty) 'ref': ref,
          });
      return JoinRaffleResult.fromMap(uid, result.data);
    } on FirebaseFunctionsException catch (error) {
      final rejection = raffleJoinExceptionFrom(error);
      if (rejection != null) throw rejection;
      rethrow;
    }
  }
}

/// `failed-precondition` com `details.reason` conhecido → recusa de regra de
/// negócio; o resto segue como veio (o `friendlyErrorMessage` trata).
RaffleJoinException? raffleJoinExceptionFrom(FirebaseFunctionsException error) {
  if (error.code != 'failed-precondition') return null;
  final details = readMap(error.details);
  final reason = RaffleJoinRejection.fromKey(details['reason']);
  if (reason == null) return null;
  return RaffleJoinException(
    reason,
    message: raffleJoinRejectionMessage(reason),
    unmetRequirementIds: readStringList(details['unmet']),
  );
}
