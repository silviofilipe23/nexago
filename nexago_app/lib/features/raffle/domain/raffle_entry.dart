/// Entrada do atleta `raffles/{raffleId}/entries/{uid}` e as respostas das
/// callables `getRaffleEligibility` e `joinRaffle`.
library;

import 'raffle_parsing.dart';

class RaffleEntry {
  const RaffleEntry({
    required this.uid,
    required this.luckyNumber,
    required this.refCode,
    this.tickets = 1,
    this.referralCount = 0,
    this.publicName = '',
    this.instagramHandle,
    this.declaredRequirementIds = const {},
  });

  factory RaffleEntry.fromMap(String uid, Map<Object?, Object?> map) {
    final resolvedUid = readString(map['uid']);
    return RaffleEntry(
      uid: resolvedUid.isEmpty ? uid : resolvedUid,
      luckyNumber: readInt(map['luckyNumber']),
      tickets: readInt(map['tickets'], fallback: 1),
      refCode: readString(map['refCode']),
      referralCount: readInt(map['referralCount']),
      publicName: readString(map['publicName']),
      instagramHandle: readOptionalString(map['instagramHandle']),
      declaredRequirementIds: Set.unmodifiable(
        readMap(map['declarations']).keys.whereType<String>(),
      ),
    );
  }

  final String uid;
  final int luckyNumber;

  /// 1 + bônus de indicação (com teto).
  final int tickets;

  /// Código do link pessoal de indicação (`?ref=`).
  final String refCode;
  final int referralCount;
  final String publicName;
  final String? instagramHandle;
  final Set<String> declaredRequirementIds;

  /// Chances que vieram de amigos (`tickets - 1`).
  int get bonusTickets => tickets > 1 ? tickets - 1 : 0;
}

/// Resultado de um requisito no `getRaffleEligibility`.
class RaffleRequirementCheck {
  const RaffleRequirementCheck({
    required this.requirementId,
    required this.met,
    this.progress,
  });

  static RaffleRequirementCheck? fromMap(Map<Object?, Object?> map) {
    final id = readString(map['requirementId']);
    if (id.isEmpty) return null;
    final met = map['met'];
    return RaffleRequirementCheck(
      requirementId: id,
      met: met is bool ? met : null,
      progress: readOptionalString(map['progress']),
    );
  }

  final String requirementId;

  /// `null` = requisito declarado (quem responde é o atleta).
  final bool? met;

  /// Ex.: "1 de 2 torneios".
  final String? progress;
}

class RaffleEligibility {
  const RaffleEligibility({
    this.checks = const [],
    this.eligible = false,
    this.entry,
  });

  factory RaffleEligibility.fromMap(String uid, Object? raw) {
    final map = readMap(raw);
    final entry = map['entry'];
    return RaffleEligibility(
      checks: List.unmodifiable(
        readMapList(map['checks'])
            .map(RaffleRequirementCheck.fromMap)
            .whereType<RaffleRequirementCheck>(),
      ),
      eligible: map['eligible'] == true,
      entry: entry is Map<Object?, Object?>
          ? RaffleEntry.fromMap(uid, entry)
          : null,
    );
  }

  final List<RaffleRequirementCheck> checks;

  /// Considera só os automáticos.
  final bool eligible;
  final RaffleEntry? entry;

  RaffleRequirementCheck? checkFor(String requirementId) {
    for (final check in checks) {
      if (check.requirementId == requirementId) return check;
    }
    return null;
  }
}

class JoinRaffleResult {
  const JoinRaffleResult({required this.entry, this.alreadyJoined = false});

  /// `null` quando a resposta não trouxe a entrada (o stream da entrada
  /// chega logo depois).
  static JoinRaffleResult fromMap(String uid, Object? raw) {
    final map = readMap(raw);
    final entry = map['entry'];
    return JoinRaffleResult(
      entry: entry is Map<Object?, Object?>
          ? RaffleEntry.fromMap(uid, entry)
          : null,
      alreadyJoined: map['alreadyJoined'] == true,
    );
  }

  final RaffleEntry? entry;
  final bool alreadyJoined;
}

/// `details.reason` do `failed-precondition` do `joinRaffle`.
enum RaffleJoinRejection {
  notOpen('not_open'),
  closed('closed'),
  requirementsUnmet('requirements_unmet'),
  missingDeclarations('missing_declarations'),
  missingInstagram('missing_instagram');

  const RaffleJoinRejection(this.key);

  final String key;

  static RaffleJoinRejection? fromKey(Object? raw) {
    for (final reason in values) {
      if (reason.key == raw) return reason;
    }
    return null;
  }
}

/// Recusa de regra de negócio do `joinRaffle`. O [message] é a frase pronta
/// para a tela (o `toString` também, para o `friendlyErrorMessage`).
class RaffleJoinException implements Exception {
  const RaffleJoinException(
    this.reason, {
    required this.message,
    this.unmetRequirementIds = const [],
  });

  final RaffleJoinRejection reason;
  final String message;
  final List<String> unmetRequirementIds;

  @override
  String toString() => message;
}
