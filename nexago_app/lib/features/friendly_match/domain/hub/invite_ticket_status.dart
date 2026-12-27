import '../friendly_match_logic.dart';
import '../friendly_match_models.dart';
import 'invite_ticket_labels.dart';
import 'invite_ticket_names.dart';
import 'invite_ticket_slots.dart';
import 'invite_ticket_view.dart';

/// Prazo de resposta que já conta como urgente.
const _urgentWindow = Duration(hours: 6);

/// Antecedência a partir da qual o jogo confirmado mostra quanto falta.
const _countdownWindow = Duration(hours: 24);

const _counterNote = 'contraproposta';

/// A linha de estado do canhoto.
class InviteTicketStatus {
  const InviteTicketStatus({
    required this.label,
    required this.icon,
    required this.tone,
    this.urgency,
    this.sideNote,
  });

  factory InviteTicketStatus.of({
    required FriendlyMatch match,
    required String uid,
    required DateTime now,
    required FriendlyMatchNextAction action,
  }) {
    return switch (action) {
      FriendlyMatchNextAction.respond => _respond(match, uid, now),
      FriendlyMatchNextAction.waitingResponse => _waiting(match, uid, now),
      FriendlyMatchNextAction.fillOpenSlot => _openSlot(match, now),
      FriendlyMatchNextAction.expired => const InviteTicketStatus(
          label: 'Convite expirado',
          icon: InviteTicketStatusIcon.clock,
          tone: InviteTicketTone.muted,
        ),
      FriendlyMatchNextAction.waitingCheckInWindow => InviteTicketStatus(
          label: 'Confirmado',
          icon: InviteTicketStatusIcon.checkCircle,
          tone: InviteTicketTone.confirmed,
          sideNote: _countdown(match, now),
        ),
      FriendlyMatchNextAction.checkInAvailable => InviteTicketStatus(
          label: 'Check-in aberto',
          icon: InviteTicketStatusIcon.checkIn,
          tone: InviteTicketTone.confirmed,
          sideNote: _countdown(match, now),
        ),
      FriendlyMatchNextAction.checkInWaitingOther => InviteTicketStatus(
          label: 'Check-in feito',
          icon: InviteTicketStatusIcon.checkCircle,
          tone: InviteTicketTone.confirmed,
          sideNote: _countdown(match, now),
        ),
      FriendlyMatchNextAction.review => const InviteTicketStatus(
          label: 'Aguardando avaliação',
          icon: InviteTicketStatusIcon.star,
          tone: InviteTicketTone.review,
        ),
      FriendlyMatchNextAction.reviewWaitingOther => const InviteTicketStatus(
          label: 'Avaliação enviada',
          icon: InviteTicketStatusIcon.checkCircle,
          tone: InviteTicketTone.neutral,
        ),
      FriendlyMatchNextAction.finished => _finished(match.status),
    };
  }

  final String label;
  final InviteTicketStatusIcon icon;
  final InviteTicketTone tone;
  final String? urgency;
  final String? sideNote;
}

InviteTicketStatus _respond(FriendlyMatch match, String uid, DateTime now) {
  final sideNote = match.isCountered ? _counterNote : null;
  final deadline = match.respondingSlotFor(uid)?.expiresAt;
  // Prazo que acabou de vencer não vira "restam 0 min" nem "Responda até" um
  // horário que já passou.
  if (deadline == null || !deadline.isAfter(now)) {
    return InviteTicketStatus(
      label: 'Aguardando sua resposta',
      icon: InviteTicketStatusIcon.clock,
      tone: InviteTicketTone.neutral,
      sideNote: sideNote,
    );
  }
  final left = deadline.difference(now);
  final isUrgent = left <= _urgentWindow;
  return InviteTicketStatus(
    label: 'Responda até ${inviteTicketDeadline(deadline, now)}',
    icon: InviteTicketStatusIcon.clock,
    tone: isUrgent ? InviteTicketTone.urgent : InviteTicketTone.neutral,
    urgency: isUrgent ? inviteTicketTimeLeft(left) : null,
    sideNote: isUrgent ? null : sideNote,
  );
}

InviteTicketStatus _waiting(FriendlyMatch match, String uid, DateTime now) {
  return InviteTicketStatus(
    label: _waitingLabel(match, uid, now),
    icon: InviteTicketStatusIcon.hourglass,
    tone: InviteTicketTone.waiting,
    sideNote: match.isCountered ? _counterNote : _groupCount(match),
  );
}

String _waitingLabel(FriendlyMatch match, String uid, DateTime now) {
  final pending = [
    for (final slot in match.slots)
      if (slot.uid != uid && slot.status.isPending && !slot.isOpenAt(now))
        slot.name,
  ];
  if (pending.isNotEmpty) return 'Aguardando ${invitePeople(pending)}';
  // Ninguém a responder: ou o organizador avalia a contraproposta, ou ele
  // precisa repor uma vaga.
  if (!match.isOrganizer(uid)) {
    return 'Aguardando ${inviteFirstName(match.organizerName)}';
  }
  return match.status.label;
}

InviteTicketStatus _openSlot(FriendlyMatch match, DateTime now) {
  final open = match.openSlotsAt(now);
  return InviteTicketStatus(
    label: switch (open) {
      [final only] => '${inviteFirstName(only.name)} '
          '${only.status == FriendlySlotStatus.declined ? 'recusou' : 'não respondeu'}',
      _ => '${open.length} vagas abertas',
    },
    icon: InviteTicketStatusIcon.declined,
    tone: InviteTicketTone.declined,
    sideNote: _groupCount(match),
  );
}

String? _groupCount(FriendlyMatch match) => match.isOneOnOne
    ? null
    : inviteConfirmedCount(match.acceptedCount, match.slotsTotal);

/// "em 1h20", só no último dia e antes da hora do jogo.
String? _countdown(FriendlyMatch match, DateTime now) {
  final left = match.scheduledAt.difference(now);
  if (left <= Duration.zero || left >= _countdownWindow) return null;
  return 'em ${inviteTicketDuration(left)}';
}

InviteTicketStatus _finished(FriendlyMatchStatus status) {
  final (icon, tone) = switch (status) {
    FriendlyMatchStatus.reviewed => (
        InviteTicketStatusIcon.checkCircle,
        InviteTicketTone.confirmed,
      ),
    FriendlyMatchStatus.cancelled => (
        InviteTicketStatusIcon.declined,
        InviteTicketTone.declined,
      ),
    FriendlyMatchStatus.noShow || FriendlyMatchStatus.unfilled => (
        InviteTicketStatusIcon.clock,
        InviteTicketTone.muted,
      ),
    _ => (InviteTicketStatusIcon.clock, InviteTicketTone.neutral),
  };
  return InviteTicketStatus(label: status.label, icon: icon, tone: tone);
}
