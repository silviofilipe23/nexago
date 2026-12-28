import 'invite_ticket_view.dart';

/// Faixas da fila, da mais urgente à menos: a ordem dos valores é a da fila.
enum _PendingBand { urgentReply, checkIn, reply, fillSlot, review }

/// Fila do "N esperam você": os bilhetes com ação de quem olha
/// ([InviteTicketView.isPending]), do mais urgente ao menos.
///
/// [received], [sent] e [games] são os bilhetes de cada grupo, na ordem em
/// que aparecem na tela.
List<InviteHubPendingItem> inviteHubPendingQueue({
  required List<InviteTicketView> received,
  required List<InviteTicketView> sent,
  required List<InviteTicketView> games,
}) {
  final tickets = [...received, ...sent, ...games];
  // Uma passada por faixa mantém a ordem de chegada dentro dela (o `sort` do
  // Dart não garante estabilidade).
  return [
    for (final band in _PendingBand.values)
      for (final ticket in tickets)
        if (_bandOf(ticket) == band)
          InviteHubPendingItem(matchId: ticket.matchId, group: ticket.group),
  ];
}

_PendingBand? _bandOf(InviteTicketView ticket) {
  if (ticket.canRespond) {
    return ticket.urgency == null
        ? _PendingBand.reply
        : _PendingBand.urgentReply;
  }
  return switch (ticket.action?.kind) {
    InviteTicketActionKind.checkIn => _PendingBand.checkIn,
    InviteTicketActionKind.fillSlot => _PendingBand.fillSlot,
    InviteTicketActionKind.review => _PendingBand.review,
    null => null,
  };
}
