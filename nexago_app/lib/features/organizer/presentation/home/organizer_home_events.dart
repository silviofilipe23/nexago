import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:nexago_app/core/search/search_keywords.dart';
import 'package:nexago_app/features/organizer/domain/tournament_create/tournament_create_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_listing_status.dart';

/// Filtro da tela "Seus eventos" (Tudo · Ligas · Torneios).
enum OrganizerEventFilter { all, leagues, tournaments }

/// Evento ainda em rascunho no Firestore (torneio ou liga).
bool isOrganizerEventDraft(Map<String, dynamic> event) =>
    !isLadderLeagueEvent(event) && isFirestoreDraftData(event);

/// Liga em escada: espelho do ranking, escrito só pelo servidor. No app ela
/// abre a página do ranking; editar e publicar etapa é pelo painel web.
bool isLadderLeagueEvent(Map<String, dynamic> event) =>
    event['format'] == 'ladder';

/// Status de listagem normalizado do evento; sem nenhum, é rascunho.
String organizerEventListingStatus(Map<String, dynamic> event) {
  for (final field in ['listingStatus', 'status']) {
    final raw = (event[field] as String?)?.trim();
    if (raw != null && raw.isNotEmpty) return normalizeListingStatusRaw(raw);
  }
  return 'draft';
}

/// Eventos com inscrições encerradas (o mesmo "Encerrada" do selo do card).
int countClosedOrganizerEvents(List<Map<String, dynamic>> events) =>
    events.where((e) => organizerEventListingStatus(e) == 'closed').length;

/// O evento casa com a busca pelo nome ou pelo local, sem acento nem caixa.
/// Busca vazia casa com tudo.
bool organizerEventMatchesQuery(Map<String, dynamic> event, String query) {
  final needle = normalizeSearchTerm(query);
  if (needle.isEmpty) return true;
  final haystack = [
    event['name'],
    event['locationName'],
    event['location'],
    event['city'],
  ].whereType<String>().map(normalizeSearchTerm);
  return haystack.any((text) => text.contains(needle));
}

/// Aplica o filtro e a busca. Torneio de etapa de liga (`leagueId`) sai de
/// "Torneios": ele aparece dentro da liga.
List<Map<String, dynamic>> filterOrganizerEvents(
  List<Map<String, dynamic>> events,
  OrganizerEventFilter filter, {
  String query = '',
}) {
  bool matchesFilter(Map<String, dynamic> e) => switch (filter) {
        OrganizerEventFilter.all => true,
        OrganizerEventFilter.leagues => e['_kind'] == 'league',
        OrganizerEventFilter.tournaments =>
          e['_kind'] == 'tournament' && (e['leagueId'] as String?) == null,
      };
  return events
      .where((e) => matchesFilter(e) && organizerEventMatchesQuery(e, query))
      .toList(growable: false);
}

DateTime? organizerEventDate(dynamic value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  return null;
}

/// Inscrições abertas e evento nos próximos 14 dias (ou acontecendo).
bool organizerEventIsSoon(
  Map<String, dynamic> event, {
  required DateTime now,
}) {
  final start = organizerEventDate(event['startAt']);
  if (start == null) return false;
  final end = organizerEventDate(event['endAt']) ?? start;
  return !end.isBefore(now) && start.difference(now).inDays <= 14;
}
