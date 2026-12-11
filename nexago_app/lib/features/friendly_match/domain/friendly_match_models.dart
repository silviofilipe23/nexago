import 'package:cloud_firestore/cloud_firestore.dart';

/// Bora Jogar — modelos do jogo avulso entre atletas.
///
/// O doc `friendlyMatches/{id}` é escrito SOMENTE pelas Cloud Functions;
/// o app lê e dispara ações via callables. Estes modelos espelham o schema
/// multi-participante do backend (functions/src/friendly-match-*.ts): um
/// organizador + `slots[]` (uma vaga por convidado). O convite 1:1 é o caso
/// `slotsTotal == 1`.

enum FriendlyMatchStatus {
  filling('filling', 'Aguardando resposta'),
  confirmed('confirmed', 'Confirmado'),
  completed('completed', 'Aguardando avaliação'),
  reviewed('reviewed', 'Concluído'),
  cancelled('cancelled', 'Cancelado'),
  noShow('no_show', 'Não realizado'),
  unfilled('unfilled', 'Não fechou');

  const FriendlyMatchStatus(this.firestoreValue, this.label);

  final String firestoreValue;
  final String label;

  static FriendlyMatchStatus? tryParse(Object? raw) {
    if (raw is! String) return null;
    for (final status in FriendlyMatchStatus.values) {
      if (status.firestoreValue == raw) return status;
    }
    return null;
  }

  /// Vagas ainda sendo preenchidas (convites em aberto).
  bool get isPendingResponse => this == FriendlyMatchStatus.filling;

  bool get isTerminal =>
      this == FriendlyMatchStatus.cancelled ||
      this == FriendlyMatchStatus.noShow ||
      this == FriendlyMatchStatus.unfilled ||
      this == FriendlyMatchStatus.reviewed;
}

/// Estado de uma vaga. `declined`/`expired` = vaga aberta: o uid anterior
/// fica registrado até o organizador repor a vaga com outra pessoa.
enum FriendlySlotStatus {
  invited('invited'),
  countered('countered'),
  accepted('accepted'),
  declined('declined'),
  expired('expired');

  const FriendlySlotStatus(this.firestoreValue);

  final String firestoreValue;

  static FriendlySlotStatus? tryParse(Object? raw) {
    if (raw is! String) return null;
    for (final status in FriendlySlotStatus.values) {
      if (status.firestoreValue == raw) return status;
    }
    return null;
  }

  bool get isPending =>
      this == FriendlySlotStatus.invited ||
      this == FriendlySlotStatus.countered;

  bool get isOpen =>
      this == FriendlySlotStatus.declined || this == FriendlySlotStatus.expired;
}

enum FriendlyMatchObjective {
  training('training', 'Treino'),
  friendly('friendly', 'Amistoso'),
  partner('partner', 'Formar dupla');

  const FriendlyMatchObjective(this.firestoreValue, this.label);

  final String firestoreValue;
  final String label;

  static FriendlyMatchObjective? tryParse(Object? raw) {
    if (raw is! String) return null;
    for (final objective in FriendlyMatchObjective.values) {
      if (objective.firestoreValue == raw) return objective;
    }
    return null;
  }
}

class FriendlyMatchLocation {
  const FriendlyMatchLocation({this.arenaId, this.arenaName, this.freeText});

  final String? arenaId;
  final String? arenaName;
  final String? freeText;

  bool get hasArena => arenaId != null && arenaId!.isNotEmpty;

  String get displayLabel {
    if (arenaName != null && arenaName!.isNotEmpty) return arenaName!;
    if (freeText != null && freeText!.isNotEmpty) return freeText!;
    return 'Local a combinar';
  }

  static FriendlyMatchLocation fromMap(Object? raw) {
    final map = raw is Map ? raw : const {};
    return FriendlyMatchLocation(
      arenaId: map['arenaId'] as String?,
      arenaName: map['arenaName'] as String?,
      freeText: map['freeText'] as String?,
    );
  }

  Map<String, dynamic> toMap() => {
        if (arenaId != null) 'arenaId': arenaId,
        if (arenaName != null) 'arenaName': arenaName,
        if (freeText != null) 'freeText': freeText,
      };
}

class FriendlyMatchCounterProposal {
  const FriendlyMatchCounterProposal({
    required this.scheduledAt,
    this.alternativeTimes = const [],
    this.location,
    this.message,
    required this.proposedByUid,
  });

  final DateTime scheduledAt;
  final List<DateTime> alternativeTimes;
  final FriendlyMatchLocation? location;
  final String? message;
  final String proposedByUid;

  static FriendlyMatchCounterProposal? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final scheduledAt = _toDateTime(raw['scheduledAt']);
    if (scheduledAt == null) return null;
    return FriendlyMatchCounterProposal(
      scheduledAt: scheduledAt,
      alternativeTimes: _toDateTimeList(raw['alternativeTimes']),
      location: raw['location'] != null
          ? FriendlyMatchLocation.fromMap(raw['location'])
          : null,
      message: raw['message'] as String?,
      proposedByUid: raw['proposedByUid'] as String? ?? '',
    );
  }
}

class FriendlyMatchReview {
  const FriendlyMatchReview(
      {required this.stars, this.tags = const [], this.comment});

  final int stars;
  final List<String> tags;
  final String? comment;

  static FriendlyMatchReview? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final stars = raw['stars'];
    if (stars is! num) return null;
    return FriendlyMatchReview(
      stars: stars.toInt(),
      tags: (raw['tags'] as List?)?.whereType<String>().toList() ?? const [],
      comment: raw['comment'] as String?,
    );
  }
}

/// Uma vaga do jogo: o convidado, o estado da resposta e, só no caso 1:1,
/// a contraproposta de horário/local.
class FriendlyMatchSlot {
  const FriendlyMatchSlot({
    required this.index,
    required this.uid,
    required this.name,
    this.photoUrl,
    required this.status,
    this.invitedAt,
    this.respondedAt,
    this.expiresAt,
    this.scoreAtSend,
    this.counterProposal,
  });

  /// Posição em `slots[]` — é o `slotIndex` que `fillFriendlyMatchSlot` espera.
  final int index;
  final String uid;
  final String name;
  final String? photoUrl;
  final FriendlySlotStatus status;
  final DateTime? invitedAt;
  final DateTime? respondedAt;
  final DateTime? expiresAt;
  final int? scoreAtSend;
  final FriendlyMatchCounterProposal? counterProposal;

  /// Pendente com prazo vencido: a UI já trata como vencida antes do sweeper.
  bool isClientExpired(DateTime now) =>
      status.isPending && expiresAt != null && now.isAfter(expiresAt!);

  /// Vaga aberta para o organizador repor (recusada, expirada ou vencida).
  bool isOpenAt(DateTime now) => status.isOpen || isClientExpired(now);

  static FriendlyMatchSlot? fromMap(int index, Object? raw) {
    if (raw is! Map) return null;
    final uid = raw['uid'];
    final status = FriendlySlotStatus.tryParse(raw['status']);
    if (uid is! String || uid.isEmpty || status == null) return null;
    final name = raw['name'];
    return FriendlyMatchSlot(
      index: index,
      uid: uid,
      name: name is String && name.trim().isNotEmpty ? name : 'Atleta',
      photoUrl: raw['photoUrl'] as String?,
      status: status,
      invitedAt: _toDateTime(raw['invitedAt']),
      respondedAt: _toDateTime(raw['respondedAt']),
      expiresAt: _toDateTime(raw['expiresAt']),
      scoreAtSend: (raw['scoreAtSend'] as num?)?.toInt(),
      counterProposal:
          FriendlyMatchCounterProposal.fromMap(raw['counterProposal']),
    );
  }
}

class FriendlyMatch {
  const FriendlyMatch({
    required this.id,
    required this.organizerUid,
    required this.organizerName,
    this.organizerPhotoUrl,
    this.slotsTotal = 1,
    this.slots = const [],
    this.participantUids = const [],
    this.pendingSlotUids = const [],
    required this.sport,
    required this.objective,
    required this.status,
    required this.scheduledAt,
    this.alternativeTimes = const [],
    required this.location,
    this.message,
    this.confirmedTime,
    this.checkInOpenAt,
    this.checkInCloseAt,
    this.checkIns = const {},
    this.cancelledByUid,
    this.cancelPenalized = false,
    this.noShowUids = const [],
    this.completedAt,
    this.reviewRevealAt,
    this.reviews = const {},
    this.createdAt,
  });

  final String id;
  final String organizerUid;
  final String organizerName;
  final String? organizerPhotoUrl;

  /// Vagas além do organizador (1 = convite 1:1).
  final int slotsTotal;
  final List<FriendlyMatchSlot> slots;

  /// Organizador + quem aceitou (congelado quando o jogo confirma).
  final List<String> participantUids;

  /// Convidados com vaga `invited`/`countered` (leitura liberada pelas rules).
  final List<String> pendingSlotUids;
  final String sport;
  final FriendlyMatchObjective objective;
  final FriendlyMatchStatus status;
  final DateTime scheduledAt;
  final List<DateTime> alternativeTimes;
  final FriendlyMatchLocation location;
  final String? message;
  final DateTime? confirmedTime;
  final DateTime? checkInOpenAt;
  final DateTime? checkInCloseAt;
  final Map<String, DateTime> checkIns;
  final String? cancelledByUid;
  final bool cancelPenalized;
  final List<String> noShowUids;
  final DateTime? completedAt;
  final DateTime? reviewRevealAt;

  /// Avaliações reveladas, por par: `reviews[avaliador][avaliado]`.
  final Map<String, Map<String, FriendlyMatchReview>> reviews;
  final DateTime? createdAt;

  bool get isOneOnOne => slotsTotal <= 1;

  bool isOrganizer(String uid) => uid.isNotEmpty && uid == organizerUid;

  FriendlyMatchSlot? slotOf(String uid) {
    for (final slot in slots) {
      if (slot.uid == uid) return slot;
    }
    return null;
  }

  /// Quem pode abrir o jogo: organizador, participante ou convidado.
  bool involves(String uid) =>
      uid.isNotEmpty &&
      (isOrganizer(uid) ||
          participantUids.contains(uid) ||
          slotOf(uid) != null);

  /// Vaga cuja proposta vigente ESTE uid responde: o convidado em `invited`,
  /// o organizador em `countered` (contraproposta do convidado, só no 1:1).
  FriendlyMatchSlot? respondingSlotFor(String uid) {
    if (status != FriendlyMatchStatus.filling || uid.isEmpty) return null;
    for (final slot in slots) {
      if (slot.status == FriendlySlotStatus.invited && slot.uid == uid) {
        return slot;
      }
      if (slot.status == FriendlySlotStatus.countered && isOrganizer(uid)) {
        return slot;
      }
    }
    return null;
  }

  /// Contraproposta vigente (só existe no 1:1).
  FriendlyMatchCounterProposal? get counterProposal {
    for (final slot in slots) {
      if (slot.status == FriendlySlotStatus.countered) {
        return slot.counterProposal;
      }
    }
    return null;
  }

  bool get isCountered => counterProposal != null;

  int get acceptedCount =>
      slots.where((s) => s.status == FriendlySlotStatus.accepted).length;

  /// Vagas que ainda não têm alguém confirmado.
  int get missingCount => (slotsTotal - acceptedCount).clamp(0, slotsTotal);

  List<FriendlyMatchSlot> openSlotsAt(DateTime now) =>
      slots.where((s) => s.isOpenAt(now)).toList();

  String nameOf(String uid) {
    if (isOrganizer(uid)) return organizerName;
    return slotOf(uid)?.name ?? 'Atleta';
  }

  String? photoUrlOf(String uid) {
    if (isOrganizer(uid)) return organizerPhotoUrl;
    return slotOf(uid)?.photoUrl;
  }

  /// As outras pessoas do jogo, do ponto de vista de [uid]. Antes de fechar:
  /// organizador + convidados com vaga não aberta; depois: os participantes.
  List<String> otherUids(String uid) {
    final people =
        status == FriendlyMatchStatus.filling || participantUids.length < 2
            ? <String>[
                organizerUid,
                for (final slot in slots)
                  if (!slot.status.isOpen) slot.uid,
              ]
            : participantUids;
    return [
      for (final p in people)
        if (p.isNotEmpty && p != uid) p,
    ];
  }

  /// "Ana Lima", "Ana e Bia", "Ana, Bia e mais 2".
  String othersLabel(String uid) {
    final others = otherUids(uid);
    if (others.isEmpty) return 'Atleta';
    if (others.length == 1) return nameOf(others.first);
    final firstNames = others.map((p) => _firstName(nameOf(p))).toList();
    if (firstNames.length == 2) return '${firstNames[0]} e ${firstNames[1]}';
    return '${firstNames[0]}, ${firstNames[1]} e mais ${firstNames.length - 2}';
  }

  /// Rosto do card: a primeira outra pessoa do jogo.
  String? primaryOtherUid(String uid) {
    final others = otherUids(uid);
    return others.isEmpty ? null : others.first;
  }

  /// Compatibilidade calculada no envio: a da própria vaga para o convidado;
  /// para o organizador, só faz sentido no 1:1.
  int? scoreFor(String uid) {
    final own = slotOf(uid);
    if (own != null) return own.scoreAtSend;
    if (isOrganizer(uid) && isOneOnOne && slots.isNotEmpty) {
      return slots.first.scoreAtSend;
    }
    return null;
  }

  bool hasCheckedIn(String uid) => checkIns.containsKey(uid);

  /// Participantes que [uid] ainda não viu revelados. O app não lê as notas
  /// privadas, então "já avaliei e aguardo o reveal" aparece aqui também.
  List<String> unrevealedReviewTargetsFor(String uid) => [
        for (final other in participantUids)
          if (other != uid && reviews[uid]?[other] == null) other,
      ];

  /// Avaliações reveladas que [uid] recebeu, por avaliador.
  Map<String, FriendlyMatchReview> reviewsReceivedBy(String uid) => {
        for (final entry in reviews.entries)
          if (entry.key != uid && entry.value[uid] != null)
            entry.key: entry.value[uid]!,
      };

  static FriendlyMatch? fromDoc(String id, Map<String, dynamic>? data) {
    if (data == null) return null;
    final status = FriendlyMatchStatus.tryParse(data['status']);
    final objective = FriendlyMatchObjective.tryParse(data['objective']);
    final scheduledAt = _toDateTime(data['scheduledAt']);
    if (status == null || objective == null || scheduledAt == null) return null;

    final checkIns = <String, DateTime>{};
    final rawCheckIns = data['checkIns'];
    if (rawCheckIns is Map) {
      for (final entry in rawCheckIns.entries) {
        final at = _toDateTime(entry.value);
        if (at != null) checkIns[entry.key as String] = at;
      }
    }

    final slots = <FriendlyMatchSlot>[];
    final rawSlots = data['slots'];
    if (rawSlots is List) {
      for (var i = 0; i < rawSlots.length; i++) {
        final slot = FriendlyMatchSlot.fromMap(i, rawSlots[i]);
        if (slot != null) slots.add(slot);
      }
    }
    final rawSlotsTotal = data['slotsTotal'];

    return FriendlyMatch(
      id: id,
      organizerUid: data['organizerUid'] as String? ?? '',
      organizerName: data['organizerName'] as String? ?? 'Atleta',
      organizerPhotoUrl: data['organizerPhotoUrl'] as String?,
      slotsTotal: rawSlotsTotal is num && rawSlotsTotal > 0
          ? rawSlotsTotal.toInt()
          : (slots.isEmpty ? 1 : slots.length),
      slots: slots,
      participantUids: _toStringList(data['participantUids']),
      pendingSlotUids: _toStringList(data['pendingSlotUids']),
      sport: data['sport'] as String? ?? '',
      objective: objective,
      status: status,
      scheduledAt: scheduledAt,
      alternativeTimes: _toDateTimeList(data['alternativeTimes']),
      location: FriendlyMatchLocation.fromMap(data['location']),
      message: data['message'] as String?,
      confirmedTime: _toDateTime(data['confirmedTime']),
      checkInOpenAt: _toDateTime(data['checkInOpenAt']),
      checkInCloseAt: _toDateTime(data['checkInCloseAt']),
      checkIns: checkIns,
      cancelledByUid: data['cancelledByUid'] as String?,
      cancelPenalized: data['cancelPenalized'] == true,
      noShowUids: _toStringList(data['noShowUids']),
      completedAt: _toDateTime(data['completedAt']),
      reviewRevealAt: _toDateTime(data['reviewRevealAt']),
      reviews: _parseReviews(data['reviews']),
      createdAt: _toDateTime(data['createdAt']),
    );
  }
}

Map<String, Map<String, FriendlyMatchReview>> _parseReviews(Object? raw) {
  final reviews = <String, Map<String, FriendlyMatchReview>>{};
  if (raw is! Map) return reviews;
  for (final byReviewer in raw.entries) {
    final reviewer = byReviewer.key;
    final targets = byReviewer.value;
    if (reviewer is! String || targets is! Map) continue;
    final parsed = <String, FriendlyMatchReview>{};
    for (final byReviewee in targets.entries) {
      final review = FriendlyMatchReview.fromMap(byReviewee.value);
      if (byReviewee.key is String && review != null) {
        parsed[byReviewee.key as String] = review;
      }
    }
    if (parsed.isNotEmpty) reviews[reviewer] = parsed;
  }
  return reviews;
}

String _firstName(String name) {
  final parts = name.trim().split(RegExp(r'\s+'));
  return parts.first.isEmpty ? name : parts.first;
}

List<String> _toStringList(Object? raw) =>
    (raw as List?)?.whereType<String>().toList() ?? const [];

/// Config do recurso — doc `appConfig/friendlyMatch`. Defaults espelham o
/// backend (friendly-match-config.ts); valores inválidos caem no default.
class FriendlyMatchConfig {
  const FriendlyMatchConfig({
    this.enabled = false,
    this.inviteExpirationHours = 24,
    this.cancellationPenaltyWindowHours = 6,
    this.reviewRevealHours = 72,
    this.checkInBeforeMinutes = 30,
    this.checkInAfterHours = 24,
  });

  final bool enabled;
  final int inviteExpirationHours;
  final int cancellationPenaltyWindowHours;
  final int reviewRevealHours;
  final int checkInBeforeMinutes;
  final int checkInAfterHours;

  static const FriendlyMatchConfig defaults = FriendlyMatchConfig();

  static FriendlyMatchConfig fromMap(Map<String, dynamic>? data) {
    if (data == null) return defaults;
    final window = data['checkInWindow'];
    return FriendlyMatchConfig(
      enabled: data['enabled'] == true,
      inviteExpirationHours: _positiveInt(
          data['inviteExpirationHours'], defaults.inviteExpirationHours),
      cancellationPenaltyWindowHours: _positiveInt(
          data['cancellationPenaltyWindowHours'],
          defaults.cancellationPenaltyWindowHours),
      reviewRevealHours:
          _positiveInt(data['reviewRevealHours'], defaults.reviewRevealHours),
      checkInBeforeMinutes: _positiveInt(
          window is Map ? window['beforeMinutes'] : null,
          defaults.checkInBeforeMinutes),
      checkInAfterHours: _positiveInt(
          window is Map ? window['afterHours'] : null,
          defaults.checkInAfterHours),
    );
  }
}

int _positiveInt(Object? raw, int fallback) {
  if (raw is num && raw.isFinite && raw > 0) return raw.toInt();
  return fallback;
}

DateTime? _toDateTime(Object? raw) {
  if (raw is Timestamp) return raw.toDate();
  if (raw is DateTime) return raw;
  return null;
}

List<DateTime> _toDateTimeList(Object? raw) {
  if (raw is! List) return const [];
  return raw.map(_toDateTime).whereType<DateTime>().toList();
}
