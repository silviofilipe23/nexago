import 'package:nexago_app/features/friendly_match/domain/friendly_match_models.dart';
import 'package:nexago_app/features/friendly_match/domain/hub/invite_ticket_builder.dart';
import 'package:nexago_app/features/friendly_match/domain/hub/invite_ticket_view.dart';

import 'hub_scenario.dart';

/// Construtores enxutos para os casos que o cenário das pranchas não tem.
/// Horários sempre locais, como em `hub_scenario.dart`.

const arena = FriendlyMatchLocation(arenaId: 'areia', arenaName: 'Areia Norte');

/// Horário do jogo dos casos daqui: terça, 29 dez, 19:30.
final gameTime = DateTime(2026, 12, 29, 19, 30);

InviteTicketView ticketOf(
  FriendlyMatch match, {
  InviteHubGroup group = InviteHubGroup.received,
  DateTime? now,
  Set<String> submitted = const {},
}) =>
    buildInviteTicket(
      match: match,
      uid: viewerUid,
      now: now ?? scenarioNow,
      group: group,
      submittedReviewees: submitted,
    );

/// Vaga com o índice ainda por definir: quem numera é [matchWith].
FriendlyMatchSlot person(
  String name,
  FriendlySlotStatus status, {
  DateTime? expiresAt,
  int? score,
  FriendlyMatchCounterProposal? counter,
}) =>
    FriendlyMatchSlot(
      index: 0,
      uid: name.toLowerCase(),
      name: name,
      status: status,
      expiresAt: expiresAt,
      scoreAtSend: score,
      counterProposal: counter,
    );

/// Vaga de quem olha.
FriendlyMatchSlot viewerSlot(
  FriendlySlotStatus status, {
  DateTime? expiresAt,
  int? score,
  FriendlyMatchCounterProposal? counter,
}) =>
    FriendlyMatchSlot(
      index: 0,
      uid: viewerUid,
      name: viewerName,
      status: status,
      expiresAt: expiresAt,
      scoreAtSend: score,
      counterProposal: counter,
    );

/// Jogo com as [slots] numeradas na ordem. Sem [organizer], quem organiza é
/// quem olha; com ele, o uid é o nome em minúsculas.
FriendlyMatch matchWith(
  List<FriendlyMatchSlot> slots, {
  String? organizer,
  FriendlyMatchStatus status = FriendlyMatchStatus.filling,
  DateTime? at,
  List<DateTime> alternatives = const [],
  FriendlyMatchLocation location = arena,
  String? message,
  DateTime? checkInOpenAt,
  DateTime? checkInCloseAt,
  Map<String, DateTime> checkIns = const {},
  Map<String, Map<String, FriendlyMatchReview>> reviews = const {},
}) {
  final organizerUid = organizer?.toLowerCase() ?? viewerUid;
  return FriendlyMatch(
    id: 'jogo',
    organizerUid: organizerUid,
    organizerName: organizer ?? viewerName,
    slotsTotal: slots.length,
    slots: [
      for (final (index, slot) in slots.indexed)
        FriendlyMatchSlot(
          index: index,
          uid: slot.uid,
          name: slot.name,
          status: slot.status,
          expiresAt: slot.expiresAt,
          scoreAtSend: slot.scoreAtSend,
          counterProposal: slot.counterProposal,
        ),
    ],
    participantUids: [
      organizerUid,
      for (final slot in slots)
        if (slot.status == FriendlySlotStatus.accepted) slot.uid,
    ],
    pendingSlotUids: [
      for (final slot in slots)
        if (slot.status.isPending) slot.uid,
    ],
    sport: 'BEACH_TENNIS',
    objective: FriendlyMatchObjective.friendly,
    status: status,
    scheduledAt: at ?? gameTime,
    alternativeTimes: alternatives,
    location: location,
    message: message,
    checkInOpenAt: checkInOpenAt,
    checkInCloseAt: checkInCloseAt,
    checkIns: checkIns,
    reviews: reviews,
  );
}

/// Convite 1:1 de Caio para quem olha, com o prazo em [expiresAt].
FriendlyMatch caioCalls({
  DateTime? at,
  DateTime? expiresAt,
  List<DateTime> alternatives = const [],
  String? message,
  FriendlyMatchLocation location = arena,
}) =>
    matchWith(
      [viewerSlot(FriendlySlotStatus.invited, expiresAt: expiresAt)],
      organizer: 'Caio',
      at: at,
      alternatives: alternatives,
      message: message,
      location: location,
    );

/// Contraproposta para quarta, 30 dez, 10:00.
FriendlyMatchCounterProposal counterBy(
  String uid, {
  String? message,
  FriendlyMatchLocation? location,
}) =>
    FriendlyMatchCounterProposal(
      scheduledAt: DateTime(2026, 12, 30, 10),
      proposedByUid: uid,
      message: message,
      location: location,
    );

/// Jogo confirmado às [at] com a janela de check-in de 30 min antes a 24 h
/// depois. Quem organiza é Nanda; [others] completam o grupo.
FriendlyMatch confirmedGame({
  required DateTime at,
  List<String> others = const [],
  List<String> arrived = const [],
}) =>
    matchWith(
      [
        viewerSlot(FriendlySlotStatus.accepted),
        for (final name in others) person(name, FriendlySlotStatus.accepted),
      ],
      organizer: 'Nanda',
      status: FriendlyMatchStatus.confirmed,
      at: at,
      checkInOpenAt: at.subtract(const Duration(minutes: 30)),
      checkInCloseAt: at.add(const Duration(hours: 24)),
      checkIns: {for (final uid in arrived) uid: at},
    );

List<InviteFaceState> statesOf(List<InviteFaceView> faces) =>
    [for (final face in faces) face.state];

List<String> namesOf(List<InviteFaceView> faces) =>
    [for (final face in faces) face.name];
