import 'package:nexago_app/features/friendly_match/domain/friendly_match_models.dart';

/// Construtores enxutos do schema multi-participante para os testes.
FriendlyMatchSlot testSlot(
  String uid,
  String name, {
  int index = 0,
  FriendlySlotStatus status = FriendlySlotStatus.invited,
  DateTime? expiresAt,
  DateTime? respondedAt,
  int? scoreAtSend,
  FriendlyMatchCounterProposal? counterProposal,
}) {
  return FriendlyMatchSlot(
    index: index,
    uid: uid,
    name: name,
    status: status,
    expiresAt: expiresAt,
    respondedAt: respondedAt,
    scoreAtSend: scoreAtSend,
    counterProposal: counterProposal,
  );
}

/// Jogo do organizador `a` (Ana). Sem [slots], é o 1:1 com `b` (Bia).
FriendlyMatch testMatch({
  String id = 'm1',
  FriendlyMatchStatus status = FriendlyMatchStatus.filling,
  List<FriendlyMatchSlot>? slots,
  List<String>? participantUids,
  String sport = 'VOLEI_PRAIA',
  DateTime? scheduledAt,
  DateTime? createdAt,
  FriendlyMatchLocation location =
      const FriendlyMatchLocation(freeText: 'Praia'),
  DateTime? checkInOpenAt,
  DateTime? checkInCloseAt,
  Map<String, DateTime> checkIns = const {},
  Map<String, Map<String, FriendlyMatchReview>> reviews = const {},
  List<String> noShowUids = const [],
  String? cancelledByUid,
}) {
  final resolvedSlots = slots ?? [testSlot('b', 'Bia')];
  return FriendlyMatch(
    id: id,
    organizerUid: 'a',
    organizerName: 'Ana',
    slotsTotal: resolvedSlots.length,
    slots: resolvedSlots,
    participantUids: participantUids ??
        [
          'a',
          for (final s in resolvedSlots)
            if (s.status == FriendlySlotStatus.accepted) s.uid,
        ],
    pendingSlotUids: [
      for (final s in resolvedSlots)
        if (s.status.isPending) s.uid,
    ],
    sport: sport,
    objective: FriendlyMatchObjective.friendly,
    status: status,
    scheduledAt: scheduledAt ?? DateTime.utc(2026, 7, 12, 18),
    location: location,
    checkInOpenAt: checkInOpenAt,
    checkInCloseAt: checkInCloseAt,
    checkIns: checkIns,
    reviews: reviews,
    noShowUids: noShowUids,
    cancelledByUid: cancelledByUid,
    createdAt: createdAt,
  );
}
