/// Quantas parceiras a tela mostra em "Jogou com você".
const int kRecentPartnersShown = 6;

/// De quem [uid] já dividiu inscrição, da mais recente para a mais antiga e sem
/// repetir.
///
/// Cada item de [inscriptions] é o dado cru de uma inscrição. Lista de espera
/// não conta: ali ninguém jogou.
List<String> recentPartnerUids(
  List<RecentInscription> inscriptions, {
  required String uid,
  required int max,
}) {
  final byDate = [...inscriptions.where((item) => !item.isWaitlisted)]
    ..sort((a, b) => b.millis.compareTo(a.millis));
  final partners = <String>{
    for (final item in byDate)
      for (final other in item.participantUids)
        if (other.trim().isNotEmpty && other != uid) other,
  };
  return partners.take(max).toList();
}

/// O que interessa de uma inscrição para saber com quem se jogou.
class RecentInscription {
  const RecentInscription({
    required this.participantUids,
    this.createdAt,
    this.isWaitlisted = false,
  });

  final List<String> participantUids;
  final DateTime? createdAt;
  final bool isWaitlisted;

  /// Sem data (documento antigo) vai para o fim.
  int get millis => createdAt?.millisecondsSinceEpoch ?? 0;
}
