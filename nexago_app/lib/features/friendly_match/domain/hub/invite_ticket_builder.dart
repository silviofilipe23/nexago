import '../friendly_match_logic.dart';
import '../friendly_match_models.dart';
import 'invite_ticket_actions.dart';
import 'invite_ticket_labels.dart';
import 'invite_ticket_people.dart';
import 'invite_ticket_proposal.dart';
import 'invite_ticket_status.dart';
import 'invite_ticket_view.dart';

/// Monta o bilhete de [match] do ponto de vista de [uid], no instante [now],
/// para o grupo [group] do hub.
///
/// [submittedReviewees] são as avaliações enviadas nesta sessão (o app não lê
/// as notas privadas), como em `nextActionFor`.
InviteTicketView buildInviteTicket({
  required FriendlyMatch match,
  required String uid,
  required DateTime now,
  required InviteHubGroup group,
  Set<String> submittedReviewees = const {},
}) {
  final next = nextActionFor(
    uid,
    match,
    now,
    submittedReviewees: submittedReviewees,
  );
  final canRespond = next == FriendlyMatchNextAction.respond;
  final proposal = InviteTicketProposal.of(match);
  final status =
      InviteTicketStatus.of(match: match, uid: uid, now: now, action: next);
  final people =
      InviteTicketPeople.of(match: match, uid: uid, now: now, action: next);
  final subtitle = friendlyMatchProfileSubtitle(match);

  return InviteTicketView(
    matchId: match.id,
    group: group,
    statusLabel: status.label,
    statusIcon: status.icon,
    tone: status.tone,
    urgency: status.urgency,
    sideNote: status.sideNote,
    dayLabel: inviteTicketDay(proposal.time, now),
    timeLabel: inviteTicketTime(proposal.time),
    dateLabel: inviteTicketDate(proposal.time),
    weekdayShort: inviteTicketWeekday(proposal.time),
    dayNumber: inviteTicketDayNumber(proposal.time),
    monthShort: inviteTicketMonth(proposal.time),
    placeLabel: proposal.location.displayLabel,
    placeUndefined: proposal.isPlaceUndefined,
    faces: people.faces,
    title: people.title,
    rankHolderUid: people.rankHolderUid,
    subtitle: subtitle,
    compatibility: people.isSinglePerson ? match.scoreFor(uid) : null,
    message: group == InviteHubGroup.received ? proposal.quotedMessage : null,
    slotFaces: people.slotFaces,
    slotsHeadline: people.slotsHeadline,
    slotsDetail: people.slotsDetail,
    noteStrong: people.note.strong,
    noteRest: people.note.rest,
    alternative: canRespond ? inviteTicketAlternative(match, uid, now) : null,
    canRespond: canRespond,
    accepted: canRespond ? inviteTicketAccepted(match, uid, now) : null,
    action: inviteTicketAction(
      match: match,
      uid: uid,
      now: now,
      action: next,
      submittedReviewees: submittedReviewees,
    ),
    semanticLabel: '${_opening(group)}${people.title}. $subtitle, '
        '${inviteTicketDate(proposal.time)} às '
        '${inviteTicketTime(proposal.time)}, '
        '${proposal.location.displayLabel}. ${status.label}',
  );
}

String _opening(InviteHubGroup group) => switch (group) {
      InviteHubGroup.received || InviteHubGroup.sent => 'Abrir convite, ',
      InviteHubGroup.games || InviteHubGroup.history => 'Abrir jogo com ',
    };
