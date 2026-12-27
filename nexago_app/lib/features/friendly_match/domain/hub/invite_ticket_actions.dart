import '../friendly_match_logic.dart';
import '../friendly_match_models.dart';
import 'invite_ticket_labels.dart';
import 'invite_ticket_names.dart';
import 'invite_ticket_slots.dart';
import 'invite_ticket_view.dart';

/// O botão único do bilhete, quando a ação é uma só.
InviteTicketAction? inviteTicketAction({
  required FriendlyMatch match,
  required String uid,
  required DateTime now,
  required FriendlyMatchNextAction action,
  required Set<String> submittedReviewees,
}) {
  switch (action) {
    case FriendlyMatchNextAction.fillOpenSlot:
      return InviteTicketAction(
        kind: InviteTicketActionKind.fillSlot,
        label: 'Repor vaga',
        slotIndex: match.openSlotsAt(now).firstOrNull?.index,
      );
    case FriendlyMatchNextAction.checkInAvailable:
      return const InviteTicketAction(
        kind: InviteTicketActionKind.checkIn,
        label: 'Fazer check-in',
      );
    case FriendlyMatchNextAction.review:
      final target = pendingReviewTargets(
        match,
        uid,
        submittedReviewees: submittedReviewees,
      ).firstOrNull;
      if (target == null) return null;
      return InviteTicketAction(
        kind: InviteTicketActionKind.review,
        label: 'Avaliar ${inviteFirstName(match.nameOf(target))}',
        revieweeUid: target,
      );
    default:
      return null;
  }
}

/// A confirmação no lugar dos botões: a última vaga fecha o jogo; antes
/// disso, só a presença de quem aceitou fica confirmada. As vagas do grupo já
/// contam o aceite.
InviteTicketAccepted inviteTicketAccepted(
  FriendlyMatch match,
  String uid,
  DateTime now,
) {
  final slots = match.isOneOnOne
      ? const InviteTicketSlots(faces: [])
      : InviteTicketSlots.afterAccept(match, uid, now);
  final missing = inviteMissingSlots(match.missingCount - 1);
  if (missing == null) {
    return InviteTicketAccepted(
      statusLabel: 'Confirmado',
      title: 'Deu match!',
      body: 'Jogo confirmado',
      landsIn: InviteHubGroup.games,
      slotFaces: slots.faces,
      slotsHeadline: slots.headline,
      slotsDetail: slots.detail,
    );
  }
  return InviteTicketAccepted(
    statusLabel: 'Presença confirmada',
    title: 'Presença confirmada!',
    body: '$missing para fechar o jogo.',
    landsIn: InviteHubGroup.sent,
    slotFaces: slots.faces,
    slotsHeadline: slots.headline,
    slotsDetail: slots.detail,
  );
}

/// Primeiro horário alternativo que ainda não passou, para o convidado de um
/// 1:1. Com contraproposta em curso não há o que sugerir: é uma rodada só.
InviteTicketAlternative? inviteTicketAlternative(
  FriendlyMatch match,
  String uid,
  DateTime now,
) {
  if (!match.isOneOnOne || match.isCountered || match.isOrganizer(uid)) {
    return null;
  }
  final next =
      match.alternativeTimes.where((time) => time.isAfter(now)).firstOrNull;
  if (next == null) return null;
  final time = inviteTicketTime(next);
  return InviteTicketAlternative(
    time: next.toLocal(),
    title: 'Também pode ${inviteTicketShortDay(next, now)} $time',
    subtitle: 'Horário que ${inviteFirstName(match.organizerName)} ofereceu',
    buttonLabel: 'Sugerir $time',
  );
}
