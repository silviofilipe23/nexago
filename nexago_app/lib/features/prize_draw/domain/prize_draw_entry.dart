/// Entrada do atleta `prizeDraws/{tournamentId}/entries/{uid}` e a resposta
/// da callable `joinPrizeDraw`.
library;

import 'prize_draw_parsing.dart';

/// Um brinde ganho: o [pickupCode] só existe aqui (o doc público não tem).
class PrizeWin {
  const PrizeWin({
    required this.prizeId,
    required this.awardIndex,
    required this.pickupCode,
  });

  static PrizeWin? fromMap(Map<Object?, Object?> map) {
    final prizeId = readString(map['prizeId']);
    final awardIndex = readOptionalInt(map['awardIndex']);
    if (prizeId.isEmpty || awardIndex == null) return null;
    return PrizeWin(
      prizeId: prizeId,
      awardIndex: awardIndex,
      pickupCode: readString(map['pickupCode']),
    );
  }

  final String prizeId;
  final int awardIndex;
  final String pickupCode;
}

class PrizeDrawEntry {
  const PrizeDrawEntry({
    required this.uid,
    required this.luckyNumber,
    this.displayName = '',
    this.photoUrl,
    this.instagramHandle,
    this.prizeIds = const [],
    this.declarations = const {},
    this.wins = const [],
  });

  factory PrizeDrawEntry.fromMap(String uid, Map<Object?, Object?> map) {
    final rawDeclarations = readMap(map['declarations']);
    return PrizeDrawEntry(
      uid: uid,
      displayName: readString(map['displayName']),
      photoUrl: readOptionalString(map['photoUrl']),
      luckyNumber: readInt(map['luckyNumber']),
      instagramHandle: readOptionalString(map['instagramHandle']),
      prizeIds: readStringList(map['prizeIds']),
      declarations: Map.unmodifiable({
        for (final entry in rawDeclarations.entries)
          if (entry.key is String)
            entry.key as String: Set<String>.unmodifiable(
              readMap(entry.value).keys.whereType<String>(),
            ),
      }),
      wins: List.unmodifiable(
        readMapList(map['wins']).map(PrizeWin.fromMap).whereType<PrizeWin>(),
      ),
    );
  }

  final String uid;
  final String displayName;
  final String? photoUrl;
  final int luckyNumber;
  final String? instagramHandle;
  final List<String> prizeIds;

  /// `prizeId` → ids dos requisitos declarados.
  final Map<String, Set<String>> declarations;
  final List<PrizeWin> wins;

  bool isIn(String prizeId) => prizeIds.contains(prizeId);

  Set<String> declaredFor(String prizeId) =>
      declarations[prizeId] ?? const <String>{};
}

/// Motivo de recusa de um brinde no `joinPrizeDraw`.
enum JoinRejectionReason {
  notRegistered('not_registered'),
  missingRequirements('missing_requirements'),
  missingInstagram('missing_instagram'),
  notPublished('not_published'),
  closed('closed'),
  unknown('');

  const JoinRejectionReason(this.key);

  final String key;

  static JoinRejectionReason fromKey(Object? raw) {
    for (final reason in values) {
      if (reason.key == raw && reason != unknown) return reason;
    }
    return JoinRejectionReason.unknown;
  }
}

class JoinRejection {
  const JoinRejection({required this.prizeId, required this.reason});

  final String prizeId;
  final JoinRejectionReason reason;
}

class JoinPrizeDrawResult {
  const JoinPrizeDrawResult({
    required this.luckyNumber,
    this.joined = const [],
    this.rejected = const [],
  });

  factory JoinPrizeDrawResult.fromMap(Object? raw) {
    final map = readMap(raw);
    return JoinPrizeDrawResult(
      luckyNumber: readInt(map['luckyNumber']),
      joined: readStringList(map['joined']),
      rejected: List.unmodifiable(
        readMapList(map['rejected'])
            .map(
              (r) => JoinRejection(
                prizeId: readString(r['prizeId']),
                reason: JoinRejectionReason.fromKey(r['reason']),
              ),
            )
            .where((r) => r.prizeId.isNotEmpty),
      ),
    );
  }

  final int luckyNumber;
  final List<String> joined;
  final List<JoinRejection> rejected;
}
