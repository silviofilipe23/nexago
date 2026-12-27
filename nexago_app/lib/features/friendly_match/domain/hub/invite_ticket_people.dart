import '../friendly_match_logic.dart';
import '../friendly_match_models.dart';
import 'invite_ticket_names.dart';
import 'invite_ticket_notes.dart';
import 'invite_ticket_slots.dart';
import 'invite_ticket_view.dart';

/// Quem aparece no bilhete e o que se diz dessas pessoas.
class InviteTicketPeople {
  const InviteTicketPeople({
    required this.faces,
    required this.title,
    this.slotFaces = const [],
    this.slotsHeadline,
    this.slotsDetail,
    this.note = InviteTicketNote.none,
  });

  factory InviteTicketPeople.of({
    required FriendlyMatch match,
    required String uid,
    required DateTime now,
    required FriendlyMatchNextAction action,
  }) {
    if (match.status != FriendlyMatchStatus.filling) {
      return _gamePeople(match, uid, now, action);
    }
    return match.isOrganizer(uid)
        ? _organizerPeople(match, uid, now)
        : _guestPeople(match, uid, now);
  }

  final List<InviteFaceView> faces;
  final String title;
  final List<InviteFaceView> slotFaces;
  final String? slotsHeadline;
  final String? slotsDetail;
  final InviteTicketNote note;

  /// Elo e compatibilidade são de uma pessoa: com a pilha, não aparecem.
  bool get isSinglePerson => faces.length == 1;

  String? get rankHolderUid => isSinglePerson ? faces.first.uid : null;
}

/// Convidado num jogo que ainda monta o grupo: o rosto é o de quem chamou.
InviteTicketPeople _guestPeople(
  FriendlyMatch match,
  String uid,
  DateTime now,
) {
  final organizer = InviteFaceView(
    uid: match.organizerUid,
    name: inviteFirstName(match.organizerName),
    photoUrl: match.organizerPhotoUrl,
  );
  final title = inviteTicketTitle([match.organizerName]);
  if (match.isOneOnOne) {
    return InviteTicketPeople(faces: [organizer], title: title);
  }
  final slots = InviteTicketSlots.now(match, uid, now);
  return InviteTicketPeople(
    faces: [organizer],
    title: title,
    slotFaces: slots.faces,
    slotsHeadline: slots.headline,
    slotsDetail: slots.detail,
  );
}

/// Organizador de um jogo que ainda monta o grupo: todas as vagas.
InviteTicketPeople _organizerPeople(
  FriendlyMatch match,
  String uid,
  DateTime now,
) {
  return InviteTicketPeople(
    faces: inviteSlotFaces(match, uid, now),
    title: inviteTicketTitle([for (final slot in match.slots) slot.name]),
    note: inviteOrganizerNote(match, now),
  );
}

/// Jogo fechado ou encerrado: as outras pessoas, com o selo de chegada
/// enquanto a janela de check-in está aberta.
InviteTicketPeople _gamePeople(
  FriendlyMatch match,
  String uid,
  DateTime now,
  FriendlyMatchNextAction action,
) {
  final others = _gameOthers(match, uid);
  final showsArrivals = match.status == FriendlyMatchStatus.confirmed &&
      checkInWindowState(match, now) == FriendlyMatchCheckInWindow.open;
  return InviteTicketPeople(
    faces: [
      for (final other in others)
        InviteFaceView(
          uid: other,
          name: inviteFirstName(match.nameOf(other)),
          photoUrl: match.photoUrlOf(other),
          state: showsArrivals && match.hasCheckedIn(other)
              ? InviteFaceState.arrived
              : InviteFaceState.none,
        ),
    ],
    title: inviteTicketTitle([for (final other in others) match.nameOf(other)]),
    note: inviteGameNote(match, others, action),
  );
}

/// [FriendlyMatch.otherUids] tira quem recusou. Se não sobrou ninguém (o
/// convite recusado que não fechou), o histórico ainda diz quem era.
List<String> _gameOthers(FriendlyMatch match, String uid) {
  final others = match.otherUids(uid);
  if (others.isNotEmpty) return others;
  return [
    for (final slot in match.slots)
      if (slot.uid != uid) slot.uid,
  ];
}
