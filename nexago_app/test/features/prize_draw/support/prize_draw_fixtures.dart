import 'package:nexago_app/features/prize_draw/domain/prize_draw.dart';
import 'package:nexago_app/features/prize_draw/domain/prize_draw_entry.dart';
import 'package:nexago_app/features/prize_draw/domain/prize_draw_repository.dart';

const testUid = 'athlete-1';
const testTournamentId = 'tour-1';

Map<String, Object?> prizeMap({
  required String id,
  String name = 'Brinde',
  int quantity = 1,
  String eligibility = 'all',
  String status = 'published',
  List<Map<String, Object?>> requirements = const [],
  List<Map<String, Object?>> awards = const [],
  String? sponsorName,
}) =>
    {
      'id': id,
      'name': name,
      'quantity': quantity,
      'eligibility': eligibility,
      'status': status,
      'requirements': requirements,
      'awards': awards,
      'sponsorName': sponsorName,
      'imageUrl': null,
    };

Map<String, Object?> followRequirement(String id, {String handle = '@apoio'}) =>
    {'id': id, 'type': 'follow', 'handle': handle, 'url': null, 'text': null};

Map<String, Object?> awardMap({
  required int index,
  String uid = testUid,
  String displayName = 'Marina Costa',
  int luckyNumber = 47,
  String status = 'pending',
  DateTime? drawnAt,
}) =>
    {
      'index': index,
      'uid': uid,
      'displayName': displayName,
      'photoUrl': null,
      'luckyNumber': luckyNumber,
      'drawnAt': drawnAt ?? DateTime(2026, 12, 5, 18, 2),
      'status': status,
      'resolvedAt': null,
      'unmetRequirementId': null,
      'checkedRequirementIds': <String>[],
    };

PrizeDraw drawOf(
  List<Map<String, Object?>> prizes, {
  String status = 'open',
  Map<String, int> counts = const {},
}) =>
    PrizeDraw.fromMap(testTournamentId, {
      'tournamentId': testTournamentId,
      'status': status,
      'rules': {'onePrizePerAthlete': true, 'requirePresence': true},
      'drawAt': DateTime(2026, 12, 5, 18),
      'prizes': prizes,
      'entrantCounts': counts,
    });

PrizeDrawEntry entryOf({
  List<String> prizeIds = const [],
  List<Map<String, Object?>> wins = const [],
  String? instagramHandle,
  int luckyNumber = 47,
}) =>
    PrizeDrawEntry.fromMap(testUid, {
      'uid': testUid,
      'displayName': 'Marina Costa',
      'luckyNumber': luckyNumber,
      'instagramHandle': instagramHandle,
      'prizeIds': prizeIds,
      'declarations': <String, Object?>{},
      'wins': wins,
    });

/// Repositório em memória: [draws] e [entries] empurram novos valores.
class FakePrizeDrawRepository implements PrizeDrawRepository {
  FakePrizeDrawRepository({PrizeDraw? draw, PrizeDrawEntry? entry, this.saved})
      : _draw = draw,
        _entry = entry;

  final PrizeDraw? _draw;
  final PrizeDrawEntry? _entry;
  final String? saved;

  @override
  Stream<PrizeDraw?> watchDraw(String tournamentId) => Stream.value(_draw);

  @override
  Stream<PrizeDrawEntry?> watchEntry({
    required String tournamentId,
    required String uid,
  }) =>
      Stream.value(_entry);

  @override
  Future<String?> fetchSavedInstagramHandle(String uid) async => saved;
}

typedef JoinCall = ({
  List<String> prizeIds,
  Map<String, List<String>> declared,
  String? instagramHandle,
});

/// Callables sem Firebase: guarda as chamadas e devolve [result].
class FakePrizeDrawService implements PrizeDrawService {
  final joins = <JoinCall>[];
  final leaves = <String>[];
  JoinPrizeDrawResult? result;
  Exception? error;

  @override
  Future<JoinPrizeDrawResult> join({
    required String tournamentId,
    required List<String> prizeIds,
    Map<String, List<String>> declaredRequirementIds = const {},
    String? instagramHandle,
  }) async {
    joins.add((
      prizeIds: prizeIds,
      declared: declaredRequirementIds,
      instagramHandle: instagramHandle,
    ));
    final failure = error;
    if (failure != null) throw failure;
    return result ??
        JoinPrizeDrawResult(luckyNumber: 47, joined: List.of(prizeIds));
  }

  @override
  Future<void> leave({
    required String tournamentId,
    required String prizeId,
  }) async {
    leaves.add(prizeId);
  }
}
