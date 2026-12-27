import '../friendly_match_models.dart';
import 'invite_ticket_names.dart';
import 'invite_ticket_view.dart';

/// As vagas do grupo vistas por um convidado: rostos, quantas faltam e quem
/// vai jogar.
class InviteTicketSlots {
  const InviteTicketSlots({required this.faces, this.headline, this.detail});

  /// Como as vagas estão agora. Depois que quem olha aceitou, a conta de
  /// confirmados passa para o canhoto e [detail] fica só com quem vai.
  factory InviteTicketSlots.now(
    FriendlyMatch match,
    String uid,
    DateTime now,
  ) {
    final viewerAccepted =
        match.slotOf(uid)?.status == FriendlySlotStatus.accepted;
    return InviteTicketSlots(
      faces: inviteSlotFaces(match, uid, now),
      headline: inviteMissingSlots(match.missingCount),
      detail: [
        if (!viewerAccepted)
          inviteConfirmedCount(match.acceptedCount, match.slotsTotal),
        ..._going(match, uid, viewerGoes: viewerAccepted),
      ].join(_separator),
    );
  }

  /// Como as vagas ficam assim que quem olha aceita a sua. Sem a conta de
  /// confirmados: a manchete já diz quantas faltam, e as duas juntas quebram
  /// a linha.
  factory InviteTicketSlots.afterAccept(
    FriendlyMatch match,
    String uid,
    DateTime now,
  ) {
    return InviteTicketSlots(
      faces: [
        for (final face in inviteSlotFaces(match, uid, now))
          face.isViewer ? _acceptedFace(face) : face,
      ],
      headline: inviteMissingSlots(match.missingCount - 1),
      detail: _going(match, uid, viewerGoes: true).join(),
    );
  }

  final List<InviteFaceView> faces;

  /// "Faltam 2 vagas"; nulo com o grupo completo.
  final String? headline;

  /// "1/3 confirmados · Léo vai jogar" ou só "Você e Léo vão jogar".
  final String? detail;
}

const _separator = ' · ';

/// "2/3 confirmados".
String inviteConfirmedCount(int accepted, int total) =>
    '$accepted/$total confirmados';

/// "Falta 1 vaga", "Faltam 2 vagas"; nulo quando não falta nenhuma.
String? inviteMissingSlots(int missing) => switch (missing) {
      <= 0 => null,
      1 => 'Falta 1 vaga',
      _ => 'Faltam $missing vagas',
    };

/// "Léo vai jogar", "Você e Léo vão jogar"; vazio se ninguém aceitou.
List<String> _going(
  FriendlyMatch match,
  String uid, {
  required bool viewerGoes,
}) {
  final names = [
    if (viewerGoes) 'Você',
    for (final slot in match.slots)
      if (slot.uid != uid && slot.status == FriendlySlotStatus.accepted)
        slot.name,
  ];
  if (names.isEmpty) return const [];
  return [
    '${inviteNameList(names)} ${names.length == 1 ? 'vai' : 'vão'} jogar'
  ];
}

InviteFaceView _acceptedFace(InviteFaceView face) => InviteFaceView(
      uid: face.uid,
      name: face.name,
      photoUrl: face.photoUrl,
      state: InviteFaceState.accepted,
      isViewer: face.isViewer,
    );

/// Todas as vagas na ordem do jogo, cada uma com o seu selo.
List<InviteFaceView> inviteSlotFaces(
  FriendlyMatch match,
  String uid,
  DateTime now,
) =>
    [
      for (final slot in match.slots)
        InviteFaceView(
          uid: slot.uid,
          name: inviteFirstName(slot.name),
          photoUrl: slot.photoUrl,
          state: _slotState(match, slot, uid, now),
          isViewer: slot.uid == uid,
        ),
    ];

InviteFaceState _slotState(
  FriendlyMatch match,
  FriendlyMatchSlot slot,
  String uid,
  DateTime now,
) {
  if (slot.isOpenAt(now)) return InviteFaceState.declined;
  if (slot.status == FriendlySlotStatus.accepted) {
    return InviteFaceState.accepted;
  }
  if (slot.uid == uid) return InviteFaceState.mine;
  // No 1:1 o canhoto já diz por quem se espera.
  return match.isOneOnOne ? InviteFaceState.none : InviteFaceState.waiting;
}
