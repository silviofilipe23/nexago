import '../../../../core/search/search_keywords.dart';
import '../../../arenas/domain/arena_club_session.dart';
import '../../../arenas/domain/arena_list_item.dart';
import '../../../tournaments/domain/tournament_discovery_models.dart';

/// Os jeitos de jogar que a aba Jogar oferece.
enum JogarDestination {
  courts,
  clubinho,
  boraJogar,
  tournaments,
  classes,
  peladas,
  waitlist,
  schedulePlans,
  favoriteArenas,
}

/// Onde cada jeito de jogar entra no hub: dois cards com foto em destaque,
/// dois cards compactos lado a lado e a lista "Mais jeitos de jogar". As
/// arenas favoritas têm faixa própria no fim, fora das três listas.
class JogarHubLayout {
  const JogarHubLayout({
    required this.featured,
    required this.compact,
    required this.more,
  });

  /// Sempre Reservar quadra e Torneios e ligas, nessa ordem.
  final List<JogarDestination> featured;

  /// Sempre dois: a linha é 2 colunas.
  final List<JogarDestination> compact;
  final List<JogarDestination> more;
}

const _featured = [JogarDestination.courts, JogarDestination.tournaments];

const _moreAfterClasses = [
  JogarDestination.peladas,
  JogarDestination.waitlist,
  JogarDestination.schedulePlans,
];

/// Monta o hub. Com o Bora Jogar desligado (`appConfig/friendlyMatch`), Aulas
/// e treinos sobe para a linha compacta e a lista perde a linha dela: a linha
/// nunca fica com buraco.
JogarHubLayout buildJogarHubLayout({required bool friendlyMatchEnabled}) {
  if (friendlyMatchEnabled) {
    return const JogarHubLayout(
      featured: _featured,
      compact: [JogarDestination.clubinho, JogarDestination.boraJogar],
      more: [JogarDestination.classes, ..._moreAfterClasses],
    );
  }
  return const JogarHubLayout(
    featured: _featured,
    compact: [JogarDestination.clubinho, JogarDestination.classes],
    more: _moreAfterClasses,
  );
}

/// Selo do Bora Jogar: o que espera ação do atleta (responder convite,
/// check-in, avaliar). Nada pendente, sem selo.
String? boraJogarBadgeLabel(int pendingCount) {
  if (pendingCount <= 0) return null;
  if (pendingCount == 1) return '1 pendente';
  return '$pendingCount pendentes';
}

/// Arenas parceiras na cidade do atleta. Cidade vazia não conta nada: o card
/// fica sem selo em vez de mostrar o total do país como se fosse perto.
int countArenasInCity(Iterable<ArenaListItem> arenas, String city) {
  final target = normalizeSearchTerm(city);
  if (target.isEmpty) return 0;
  return arenas
      .where((a) => normalizeSearchTerm(a.city ?? '') == target)
      .length;
}

String? courtsBadgeLabel(int arenasInCity) {
  if (arenasInCity <= 0) return null;
  if (arenasInCity == 1) return '1 arena';
  return '$arenasInCity arenas';
}

/// Torneios com inscrição aberta (inclusive quase lotados) que ainda não
/// começaram — mesmo critério do compartilhamento do Squad.
int countOpenTournaments(
  Iterable<DiscoveryTournament> tournaments, {
  required DateTime now,
}) {
  final today = DateTime(now.year, now.month, now.day);
  return tournaments
      .where((t) =>
          (t.status == TournamentListingStatus.open ||
              t.status == TournamentListingStatus.almostFull) &&
          !t.startDate.isBefore(today))
      .length;
}

String? tournamentsBadgeLabel(int openCount) {
  if (openCount <= 0) return null;
  if (openCount == 1) return '1 inscrição aberta';
  return '$openCount inscrições abertas';
}

/// Clubinhos abertos com vaga (a lista já vem só com os futuros agendados).
int countClubSessionsWithSpots(Iterable<ArenaClubSession> sessions) =>
    sessions.where((s) => !s.isFull).length;

String? clubinhoBadgeLabel(int withSpots) {
  if (withSpots <= 0) return null;
  if (withSpots == 1) return '1 aberto';
  return '$withSpots abertos';
}
