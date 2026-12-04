import 'package:cloud_functions/cloud_functions.dart';

import '../../../core/firebase/functions_region.dart';
import '../domain/prize_draw_entry.dart';
import '../domain/prize_draw_repository.dart';

/// Callables do atleta: `joinPrizeDraw` e `leavePrizeDraw`.
class CallablePrizeDrawService implements PrizeDrawService {
  CallablePrizeDrawService({FirebaseFunctions? functions})
      : _functionsOverride = functions;

  final FirebaseFunctions? _functionsOverride;

  FirebaseFunctions get _functions => _functionsOverride ?? nexagoFunctions;

  @override
  Future<JoinPrizeDrawResult> join({
    required String tournamentId,
    required List<String> prizeIds,
    Map<String, List<String>> declaredRequirementIds = const {},
    String? instagramHandle,
  }) async {
    final result = await _functions.httpsCallable('joinPrizeDraw').call(
      <String, dynamic>{
        'tournamentId': tournamentId,
        'prizeIds': prizeIds,
        'declaredRequirementIds': declaredRequirementIds,
        if (instagramHandle != null) 'instagramHandle': instagramHandle,
      },
    );
    return JoinPrizeDrawResult.fromMap(result.data);
  }

  @override
  Future<void> leave({
    required String tournamentId,
    required String prizeId,
  }) async {
    await _functions.httpsCallable('leavePrizeDraw').call(<String, dynamic>{
      'tournamentId': tournamentId,
      'prizeId': prizeId,
    });
  }
}
