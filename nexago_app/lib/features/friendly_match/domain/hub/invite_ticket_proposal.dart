import '../friendly_match_models.dart';

/// O que vale agora: a contraproposta, quando existe, senão o convite.
class InviteTicketProposal {
  const InviteTicketProposal({
    required this.time,
    required this.location,
    this.message,
  });

  factory InviteTicketProposal.of(FriendlyMatch match) {
    final counter = match.counterProposal;
    if (counter == null) {
      return InviteTicketProposal(
        time: match.scheduledAt,
        location: match.location,
        message: match.message,
      );
    }
    // Contraproposta sem recado fica sem recado: o do convite é da outra
    // pessoa e sairia na boca errada.
    return InviteTicketProposal(
      time: counter.scheduledAt,
      location: counter.location ?? match.location,
      message: counter.message,
    );
  }

  final DateTime time;
  final FriendlyMatchLocation location;
  final String? message;

  /// O recado entre aspas curvas; nulo quando está em branco.
  String? get quotedMessage {
    final text = message?.trim() ?? '';
    return text.isEmpty ? null : '“$text”';
  }

  /// O rótulo é o de um local sem nada preenchido ("Local a combinar").
  bool get isPlaceUndefined =>
      location.displayLabel == const FriendlyMatchLocation().displayLabel;
}
