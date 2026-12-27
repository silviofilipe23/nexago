import '../friendly_match_logic.dart';
import '../friendly_match_models.dart';
import 'invite_ticket_names.dart';

/// Linha de apoio do corpo: o trecho forte e o resto.
class InviteTicketNote {
  const InviteTicketNote({this.strong, this.rest});

  static const none = InviteTicketNote();

  final String? strong;
  final String? rest;
}

/// Nota de quem organiza um grupo que ainda não fechou. O 1:1 não tem: o
/// estado do canhoto já diz tudo.
InviteTicketNote inviteOrganizerNote(FriendlyMatch match, DateTime now) {
  if (match.isOneOnOne || match.missingCount == 0) return InviteTicketNote.none;
  return InviteTicketNote(
    strong: '${friendlyMatchMissingSlotsLabel(match)}.',
    rest: match.openSlotsAt(now).isEmpty
        ? _whoAccepted(match)
        : _whoIsSilent(match, now),
  );
}

String? _whoAccepted(FriendlyMatch match) {
  final names = [
    for (final slot in match.slots)
      if (slot.status == FriendlySlotStatus.accepted) slot.name,
  ];
  if (names.isEmpty) return null;
  final verb = names.length == 1 ? 'já aceitou' : 'já aceitaram';
  return '${invitePeople(names)} $verb.';
}

String? _whoIsSilent(FriendlyMatch match, DateTime now) {
  final names = [
    for (final slot in match.slots)
      if (slot.status.isPending && !slot.isOpenAt(now)) slot.name,
  ];
  if (names.isEmpty) return null;
  final verb = names.length == 1 ? 'não respondeu' : 'não responderam';
  return '${invitePeople(names)} $verb.';
}

/// Nota de um jogo já fechado, com as [others] pessoas dele.
InviteTicketNote inviteGameNote(
  FriendlyMatch match,
  List<String> others,
  FriendlyMatchNextAction action,
) {
  List<String> named({required bool arrived}) => [
        for (final other in others)
          if (match.hasCheckedIn(other) == arrived) match.nameOf(other),
      ];
  return switch (action) {
    FriendlyMatchNextAction.checkInAvailable =>
      _whoArrived(named(arrived: true)),
    FriendlyMatchNextAction.checkInWaitingOther =>
      _whoIsMissing(named(arrived: true), named(arrived: false)),
    FriendlyMatchNextAction.reviewWaitingOther => InviteTicketNote(
        strong: 'Fica oculta',
        rest: switch (others) {
          [final only] =>
            'até ${inviteFirstName(match.nameOf(only))} também avaliar.',
          _ => 'até os outros avaliarem.',
        },
      ),
    _ => InviteTicketNote.none,
  };
}

InviteTicketNote _whoArrived(List<String> arrived) {
  if (arrived.isEmpty) return InviteTicketNote.none;
  return InviteTicketNote(
    strong: invitePeople(arrived),
    rest: arrived.length == 1 ? 'já fez check-in.' : 'já fizeram check-in.',
  );
}

InviteTicketNote _whoIsMissing(List<String> arrived, List<String> missing) {
  final present = inviteNameList(['Você', ...arrived]);
  return InviteTicketNote(
    strong: arrived.isEmpty ? 'Você chegou.' : '$present chegaram.',
    rest: switch (missing) {
      [] => null,
      [final only] => 'Falta ${inviteFirstName(only)}.',
      _ => 'Faltam ${invitePeople(missing)}.',
    },
  );
}
