import 'dart:async';

import 'package:nexago_app/features/raffle/domain/raffle.dart';
import 'package:nexago_app/features/raffle/domain/raffle_entry.dart';
import 'package:nexago_app/features/raffle/domain/raffle_repository.dart';

const testUid = 'athlete-1';
const testRaffleId = 'r7Kq2AbCdE';

/// "Agora" dos testes: antes do prazo de [raffleMap].
final testNow = DateTime(2026, 12, 10, 12);

Map<String, Object?> prizeMap({
  required String id,
  String name = 'Raquete',
  int quantity = 1,
  String? imageUrl,
  String? sponsorName,
}) => {
  'id': id,
  'name': name,
  'quantity': quantity,
  'sponsorName': sponsorName,
  'imageUrl': imageUrl,
};

Map<String, Object?> requirementMap(
  String id,
  String kind, {
  List<String>? sports,
  String? state,
  String? city,
  int? min,
  DateTime? before,
  String? handle,
  String? url,
  String? text,
  String? gender,
}) => {
  'id': id,
  'kind': kind,
  'sports': sports,
  'state': state,
  'city': city,
  'min': min,
  'before': before,
  'handle': handle,
  'url': url,
  'text': text,
  'gender': gender,
};

Map<String, Object?> winnerMap({
  required int slot,
  required String prizeId,
  String uid = 'other',
  String publicName = 'Pedro A.',
  int? luckyNumber = 12,
  String status = 'pending',
}) => {
  'slot': slot,
  'prizeId': prizeId,
  'uid': uid,
  'publicName': publicName,
  'photoUrl': null,
  'luckyNumber': luckyNumber,
  'tickets': 1,
  'status': status,
  'fromAlternate': false,
  'reason': null,
  'resolvedAt': null,
};

Map<String, Object?> raffleMap({
  String status = 'open',
  List<Map<String, Object?>>? prizes,
  List<Map<String, Object?>> requirements = const [],
  List<Map<String, Object?>> winners = const [],
  bool referral = true,
  String? coverUrl,
  String? cancelReason,
  DateTime? closesAt,
  String? entryMode,
  int? drawEntrantCount,
}) => {
  'id': testRaffleId,
  if (entryMode != null) 'entryMode': entryMode,
  'title': 'Kit Drop Shot de verão',
  'description': 'Sorteio para a comunidade.',
  'coverUrl': coverUrl,
  'status': status,
  'closesAt': closesAt ?? DateTime(2026, 12, 20, 23, 59),
  'drawAt': DateTime(2026, 12, 21, 20),
  'drawnAt': status == 'drawn' ? DateTime(2026, 12, 21, 20, 5) : null,
  'prizes':
      prizes ??
      [
        prizeMap(id: 'p1', name: 'Raquete Conqueror 11.0'),
        prizeMap(id: 'p2', name: 'Tubo de bolas', quantity: 2),
      ],
  'requirements': requirements,
  'referral': {
    'enabled': referral,
    'ticketsPerReferral': 1,
    'maxBonusTickets': 10,
  },
  'alternates': 2,
  'entrantCount': entryMode == 'everyone' ? 0 : 120,
  'ticketCount': entryMode == 'everyone' ? 0 : 180,
  'nextLuckyNumber': 121,
  'winners': winners,
  'alternatesList': const <Object?>[],
  'drawProof': drawEntrantCount == null
      ? null
      : {
          'entriesDigest': 'abc',
          'entrantCount': drawEntrantCount,
          'ticketCount': drawEntrantCount,
        },
  'cancelReason': cancelReason,
};

Raffle raffleOf({
  String status = 'open',
  List<Map<String, Object?>>? prizes,
  List<Map<String, Object?>> requirements = const [],
  List<Map<String, Object?>> winners = const [],
  bool referral = true,
  String? coverUrl,
  String? cancelReason,
  DateTime? closesAt,
  String? entryMode,
  int? drawEntrantCount,
}) => Raffle.fromMap(
  testRaffleId,
  raffleMap(
    status: status,
    prizes: prizes,
    requirements: requirements,
    winners: winners,
    referral: referral,
    coverUrl: coverUrl,
    cancelReason: cancelReason,
    closesAt: closesAt,
    entryMode: entryMode,
    drawEntrantCount: drawEntrantCount,
  ),
);

/// Checagem do modo "todo mundo" (com o item `app_installed`).
RaffleEligibility everyoneEligibility({
  Map<String, bool> requirements = const {},
  bool appInstalled = true,
  bool? participating,
}) {
  final eligible = appInstalled && !requirements.values.contains(false);
  return RaffleEligibility(
    entryMode: RaffleEntryMode.everyone,
    checks: [
      for (final e in requirements.entries)
        RaffleRequirementCheck(requirementId: e.key, met: e.value),
      RaffleRequirementCheck(
        requirementId: raffleAppInstalledCheckId,
        met: appInstalled,
      ),
    ],
    eligible: eligible,
    participating: participating ?? eligible,
  );
}

RaffleEntry entryOf({int luckyNumber = 427, int tickets = 3}) =>
    RaffleEntry.fromMap(testUid, {
      'uid': testUid,
      'displayName': 'Mariana Souza',
      'publicName': 'Mariana S.',
      'photoUrl': null,
      'luckyNumber': luckyNumber,
      'tickets': tickets,
      'refCode': 'MARI7Q',
      'referredBy': null,
      'referralCount': tickets - 1,
      'instagramHandle': '@mari.bt',
      'declarations': {'d1': 1765000000000},
      'createdAt': 1765000000000,
      'updatedAt': 1765000000000,
    });

class FakeRaffleRepository implements RaffleRepository {
  FakeRaffleRepository({this.raffle, this.raffles = const [], this.entry});

  Raffle? raffle;
  List<Raffle> raffles;
  RaffleEntry? entry;
  final _entryController = StreamController<RaffleEntry?>.broadcast();

  /// Simula a entrada que o Firestore publica depois do `joinRaffle`.
  void emitEntry(RaffleEntry? value) {
    entry = value;
    _entryController.add(value);
  }

  @override
  Stream<List<Raffle>> watchRaffles() => Stream.value(raffles);

  @override
  Stream<Raffle?> watchRaffle(String raffleId) => Stream.value(raffle);

  @override
  Stream<RaffleEntry?> watchEntry({
    required String raffleId,
    required String uid,
  }) async* {
    yield entry;
    yield* _entryController.stream;
  }

  @override
  Future<String?> fetchSavedInstagramHandle(String uid) async => null;
}

class RecordedJoin {
  const RecordedJoin({
    required this.declared,
    required this.instagramHandle,
    required this.ref,
  });

  final List<String> declared;
  final String? instagramHandle;
  final String? ref;
}

class FakeRaffleService implements RaffleService {
  FakeRaffleService({this.eligibilityResult, this.joinError, this.onJoin});

  RaffleEligibility? eligibilityResult;
  Exception? joinError;
  final void Function()? onJoin;
  final joins = <RecordedJoin>[];

  @override
  Future<RaffleEligibility> eligibility({
    required String raffleId,
    required String uid,
  }) async => eligibilityResult ?? const RaffleEligibility(eligible: true);

  @override
  Future<JoinRaffleResult> join({
    required String raffleId,
    required String uid,
    List<String> declaredRequirementIds = const [],
    String? instagramHandle,
    String? ref,
  }) async {
    joins.add(
      RecordedJoin(
        declared: declaredRequirementIds,
        instagramHandle: instagramHandle,
        ref: ref,
      ),
    );
    final error = joinError;
    if (error != null) throw error;
    onJoin?.call();
    return JoinRaffleResult(entry: entryOf(tickets: 1));
  }
}
