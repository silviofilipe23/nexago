import 'package:cloud_functions/cloud_functions.dart';

import '../../../core/firebase/functions_region.dart';
import '../domain/ladder_group.dart';
import '../domain/ladder_parsing.dart';
import '../domain/ladder_repository.dart';

/// `ladderAthleteAction` (southamerica-east1): uma callable com `action`.
class CallableLadderService implements LadderService {
  CallableLadderService({FirebaseFunctions? functions})
      : _functionsOverride = functions;

  final FirebaseFunctions? _functionsOverride;

  FirebaseFunctions get _functions => _functionsOverride ?? nexagoFunctions;

  Future<Object?> _call(
    String action,
    String ladderId,
    String groupId, [
    Map<String, Object?> extra = const {},
  ]) async {
    final result = await _functions.httpsCallable('ladderAthleteAction').call(
      <String, Object?>{
        'action': action,
        'ladderId': ladderId,
        'groupId': groupId,
        ...extra,
      },
    );
    return result.data;
  }

  @override
  Future<void> join({
    required String ladderId,
    required String divisionId,
  }) =>
      _functions.httpsCallable('ladderAthleteAction').call<Object?>(
        <String, Object?>{
          'action': 'join',
          'ladderId': ladderId,
          'divisionId': divisionId,
        },
      );

  @override
  Future<void> proposeDate({
    required String ladderId,
    required String groupId,
    required DateTime startsAt,
    required String place,
  }) =>
      _call('proposeDate', ladderId, groupId, {
        'startsAtMs': startsAt.millisecondsSinceEpoch,
        'place': place,
      });

  @override
  Future<void> answerProposal({
    required String ladderId,
    required String groupId,
    required String proposalId,
    required LadderAnswer answer,
  }) =>
      _call('answerProposal', ladderId, groupId, {
        'proposalId': proposalId,
        'answer': answer == LadderAnswer.yes ? 'yes' : 'no',
      });

  @override
  Future<void> fixDate({
    required String ladderId,
    required String groupId,
    required String proposalId,
  }) =>
      _call('fixDate', ladderId, groupId, {'proposalId': proposalId});

  @override
  Future<void> reportResult({
    required String ladderId,
    required String groupId,
    required List<Map<String, Object?>> games,
  }) =>
      _call('reportResult', ladderId, groupId, {'games': games});

  @override
  Future<void> contestResult({
    required String ladderId,
    required String groupId,
    required String reason,
  }) =>
      _call('contestResult', ladderId, groupId, {'reason': reason});

  @override
  Future<void> reportTiebreak({
    required String ladderId,
    required String groupId,
    required List<String> order,
  }) =>
      _call('reportTiebreak', ladderId, groupId, {'order': order});

  @override
  Future<List<LadderContact>> groupContacts({
    required String ladderId,
    required String groupId,
  }) async {
    final data = readMap(await _call('groupContacts', ladderId, groupId));
    return List.unmodifiable(
      readMapList(data['contacts'])
          .map((c) => LadderContact(
                uid: readString(c['uid']),
                whatsapp: readString(c['whatsapp']),
              ))
          .where((c) => c.uid.isNotEmpty && c.whatsapp.isNotEmpty),
    );
  }
}
