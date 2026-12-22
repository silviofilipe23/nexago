import 'tournament_voting.dart';

/// Regras puras do card da votação na página do torneio (A1).

/// Fases em que dá para votar.
bool isVotingPhase(VotingPhase phase) =>
    phase == VotingPhase.open || phase == VotingPhase.finalStretch;

/// Categorias do card, na ordem do torneio ([order]); cancelada não entra.
/// Categoria fora de [order] vai para o fim, pelo id.
List<VotingStandings> votingCardCategories({
  required Map<String, VotingStandings> byCategory,
  required List<String> order,
}) {
  int position(String id) {
    final i = order.indexOf(id);
    return i == -1 ? order.length : i;
  }

  final entries =
      byCategory.values.where((s) => s.phase != VotingPhase.cancelled).toList()
        ..sort((a, b) {
          final byPosition =
              position(a.categoryId).compareTo(position(b.categoryId));
          return byPosition != 0
              ? byPosition
              : a.categoryId.compareTo(b.categoryId);
        });
  return List.unmodifiable(entries);
}

/// O card só aparece se alguma categoria já saiu da espera (aberta, reta
/// final, encerrada ou com resultado). Só espera/cancelada = página igual.
bool votingCardVisible(List<VotingStandings> categories) =>
    categories.any((s) => s.phase != VotingPhase.waiting);

bool viewerIsCandidate(VotingStandings standings, String viewerUid) =>
    viewerUid.isNotEmpty && standings.candidates.any((c) => c.uid == viewerUid);

/// Categoria em destaque: a do próprio atleta, se estiver em votação; senão
/// a primeira em votação na ordem do torneio. `null` = nenhuma em votação.
VotingStandings? featuredVotingCategory({
  required List<VotingStandings> categories,
  required String viewerUid,
}) {
  final voting = categories.where((s) => isVotingPhase(s.phase));
  return voting.where((s) => viewerIsCandidate(s, viewerUid)).firstOrNull ??
      voting.firstOrNull;
}

/// Voto que já conta: não pendente de celular e em quem ainda é candidato.
bool hasCountedBallot(VotingStandings standings, VotingBallot? ballot) =>
    ballot != null &&
    !ballot.pendingPhone &&
    standings.candidates.any((c) => c.uid == ballot.candidateUid);

/// "Ana", "Ana e Bia", "Ana, Bia e Cris"; vazio sem vencedor.
String votingWinnerNames(List<VotingLeader> winners) =>
    votingJoinNames(winners.map((w) => w.name).toList());

/// "Ana", "Ana e Bia", "Ana, Bia e Cris"; vazio sem nomes.
String votingJoinNames(List<String> names) {
  if (names.length <= 1) return names.firstOrNull ?? '';
  return '${names.sublist(0, names.length - 1).join(', ')} e ${names.last}';
}

/// "Melhor jogadora · R$ 200,00 + Medalha" (sem prêmio, só o nome do prêmio).
String votingPrizeSubtitle(VotingStandings standings) =>
    standings.prizeText.isEmpty
        ? standings.awardLabel
        : '${standings.awardLabel} · ${standings.prizeText}';
