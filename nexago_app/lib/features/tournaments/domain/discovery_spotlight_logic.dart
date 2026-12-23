/// Regra da tela "Torneios e ligas" (Palco): do dado cru ao que ela pinta.
library;

import '../../../core/sports/sport_catalog.dart';
import 'discovery_spotlight_format.dart';
import 'discovery_spotlight_league.dart';
import 'discovery_spotlight_models.dart';
import 'discovery_spotlight_tournament.dart';
import 'tournament_discovery_helpers.dart';
import 'tournament_discovery_hub_logic.dart';
import 'tournament_discovery_models.dart';
import 'tournament_listing_status.dart';

export 'discovery_spotlight_format.dart' show tournamentSpotlightCapacity;
export 'discovery_spotlight_options.dart';
export 'discovery_spotlight_tournament.dart' show spotlightRowWithLiveCounts;

class DiscoverySpotlightInput {
  const DiscoverySpotlightInput({
    required this.tournaments,
    required this.leagues,
    required this.allLeagues,
    required this.registrations,
    required this.segment,
    required this.filters,
    required this.now,
    this.tournamentQuery = '',
    this.leagueQuery = '',
    this.allTournaments,
  });

  /// Pool de torneios: todos, ou o resultado da busca por palavra-chave.
  final List<DiscoveryTournament> tournaments;

  /// Pool de ligas: todas, ou o resultado da busca por palavra-chave.
  final List<DiscoveryLeague> leagues;

  /// Todas as ligas, para saber qual torneio é etapa de liga.
  final List<DiscoveryLeague> allLeagues;
  final List<MyTournamentRegistration> registrations;
  final DiscoveryListSegment segment;
  final DiscoveryFilters filters;
  final DateTime now;

  /// Busca local; vazia quando o pool já veio filtrado do servidor.
  final String tournamentQuery;
  final String leagueQuery;

  /// Conjunto completo, para a régua das ligas e o resumo quando
  /// [tournaments] é só o resultado da busca. Nulo = usa [tournaments].
  final List<DiscoveryTournament>? allTournaments;
}

DiscoverySpotlight buildDiscoverySpotlight(DiscoverySpotlightInput input) {
  final context = _SpotlightContext(input);
  final selection = _select(input);
  return DiscoverySpotlight(
    deck: _buildDeck(selection, context),
    sections: _buildSections(selection, context),
    summaryLabel: _summaryLabel(input, context),
  );
}

/// Índices do input, montados uma vez por construção.
class _SpotlightContext {
  _SpotlightContext(DiscoverySpotlightInput input)
      : now = input.now,
        allLeagues = input.allLeagues,
        tournamentsById = {
          for (final t in input.allTournaments ?? const <DiscoveryTournament>[])
            t.id: t,
          for (final t in input.tournaments) t.id: t,
        },
        _registrations = _groupByTournament(input.registrations);

  final DateTime now;
  final List<DiscoveryLeague> allLeagues;
  final Map<String, DiscoveryTournament> tournamentsById;
  final Map<String, List<MyTournamentRegistration>> _registrations;

  List<MyTournamentRegistration> registrationsOf(String tournamentId) =>
      _registrations[tournamentId] ?? const [];

  bool _isActive(MyTournamentRegistration r) {
    final tournament = tournamentsById[r.tournamentId];
    return tournament != null && !isSpotlightPast(tournament, now);
  }

  /// Inscrições em etapas da liga, as de etapa por jogar primeiro.
  ({List<MyTournamentRegistration> all, bool hasActive}) leagueRegistrations(
    DiscoveryLeague league,
  ) {
    final all = [
      for (final stage in sortedLeagueStages(league))
        for (final id in stage.tournamentIds) ...registrationsOf(id),
    ];
    final active = all.where(_isActive).toList();
    return (
      all: [...active, ...all.where((r) => !_isActive(r))],
      hasActive: active.isNotEmpty,
    );
  }
}

Map<String, List<MyTournamentRegistration>> _groupByTournament(
  List<MyTournamentRegistration> registrations,
) {
  final grouped = <String, List<MyTournamentRegistration>>{};
  for (final registration in registrations) {
    final id = registration.tournamentId.trim();
    if (id.isEmpty) continue;
    grouped.putIfAbsent(id, () => []).add(registration);
  }
  return grouped;
}

// ── Funil ───────────────────────────────────────────────────────────────────

/// O recorte da tela. [filtered] inclui as etapas que ficaram dentro da liga.
typedef _Selection = ({
  DiscoveryListSegment segment,
  List<DiscoveryTournament> filtered,
  List<DiscoveryTournament> tournaments,
  List<DiscoveryLeague> leagues,
});

_Selection _select(DiscoverySpotlightInput input) {
  final segment = input.segment;
  final filtered = _filterTournaments(input);
  return (
    segment: segment,
    filtered: filtered,
    tournaments: switch (segment) {
      DiscoveryListSegment.all => standaloneTournaments(
          leagues: input.allLeagues,
          filteredTournaments: filtered,
        ),
      DiscoveryListSegment.tournaments => filtered,
      DiscoveryListSegment.leagues => const [],
    },
    leagues: segment == DiscoveryListSegment.tournaments
        ? const []
        : _filterLeagues(input, filtered),
  );
}

List<DiscoveryTournament> _filterTournaments(DiscoverySpotlightInput input) {
  final filters = input.filters;
  final filtered = filterDiscoveryTournaments(
    tournaments: input.tournaments,
    category: filters.category,
    openOnly: filters.openOnly,
    format: filters.format,
    dateFrom: filters.dateFrom,
    priceMax: filters.priceMax,
    sports: filters.sports,
  );
  final query = input.tournamentQuery;
  final byText = filterTournamentsByQuery(filtered, query).toSet();
  return sortDiscoveryTournamentsByDateProximity([
    for (final t in filtered)
      if (byText.contains(t) || _matchesSport(t.sport, query)) t,
  ], now: input.now);
}

List<DiscoveryLeague> _filterLeagues(
  DiscoverySpotlightInput input,
  List<DiscoveryTournament> filteredTournaments,
) {
  final filters = input.filters;
  final visible = visibleLeaguesForTournaments(
    leagues: input.leagues,
    filteredTournaments: filteredTournaments,
    ladderFilter: LadderLeagueFilter(
      category: filters.category,
      openOnly: filters.openOnly,
      dateFrom: filters.dateFrom,
      sports: filters.sports,
    ),
  );
  final query = input.leagueQuery;
  final byText = filterLeaguesByQuery(visible, query).toSet();
  return sortDiscoveryLeaguesByDateProximity(
    [
      for (final l in visible)
        if (byText.contains(l) || _matchesSport(l.sport, query)) l,
    ],
    filteredTournaments,
    now: input.now,
  );
}

/// A busca sugere esportes, então digitar "Beach tennis" tem de achar o
/// esporte, não só quem tem isso no nome.
bool _matchesSport(String sport, String query) {
  final key = SportCatalog.normalizeKey(query);
  if (key.isEmpty) return false;
  return SportCatalog.normalizeKey(SportCatalog.labelOf(sport)).contains(key);
}

// ── Baralho ─────────────────────────────────────────────────────────────────

/// Ordem dos grupos do baralho (`index` = prioridade).
enum _DeckGroup { mine, live, featured, upcoming, past }

typedef _DeckEntry = ({_DeckGroup group, DateTime? date, SpotlightItem item});

List<SpotlightItem> _buildDeck(_Selection selection, _SpotlightContext c) {
  final entries = [
    for (final t in selection.tournaments) _tournamentEntry(t, c),
    for (final l in selection.leagues) _leagueEntry(l, c),
  ];
  // `List.sort` não é estável: o índice desempata.
  final indexed = entries.indexed.toList()
    ..sort((a, b) {
      final byRule = _compareEntries(a.$2, b.$2);
      return byRule != 0 ? byRule : a.$1.compareTo(b.$1);
    });
  final seen = <String>{};
  return [
    for (final (_, entry) in indexed)
      if (seen.add(entry.item.id)) entry.item,
  ];
}

int _compareEntries(_DeckEntry a, _DeckEntry b) {
  final byGroup = a.group.index.compareTo(b.group.index);
  if (byGroup != 0) return byGroup;
  final (aDate, bDate) = (a.date, b.date);
  if (aDate == null || bDate == null) {
    if (aDate == bDate) return 0;
    return aDate == null ? 1 : -1;
  }
  // O que já passou vai do mais recente para o mais antigo.
  return a.group == _DeckGroup.past
      ? bDate.compareTo(aDate)
      : aDate.compareTo(bDate);
}

_DeckGroup _deckGroup({
  required bool isPast,
  required bool isMine,
  required bool isLive,
  bool isFeatured = false,
}) {
  if (isPast) return _DeckGroup.past;
  if (isMine) return _DeckGroup.mine;
  if (isLive) return _DeckGroup.live;
  return isFeatured ? _DeckGroup.featured : _DeckGroup.upcoming;
}

_DeckEntry _tournamentEntry(DiscoveryTournament t, _SpotlightContext c) {
  final registrations = c.registrationsOf(t.id);
  return (
    group: _deckGroup(
      isPast: isSpotlightPast(t, c.now),
      isMine: registrations.isNotEmpty,
      isLive: isSpotlightLive(t),
      isFeatured: t.featured,
    ),
    date: t.startDate,
    item: buildTournamentSpotlightItem(
      t,
      registrations: registrations,
      now: c.now,
    ),
  );
}

_DeckEntry _leagueEntry(DiscoveryLeague league, _SpotlightContext c) {
  final progress = resolveLeagueSpotlightProgress(league, c.tournamentsById);
  final registrations = c.leagueRegistrations(league);
  return (
    group: _deckGroup(
      isPast: progress.isFinished,
      isMine: registrations.hasActive,
      isLive: progress.isLive,
    ),
    date: leagueSpotlightDate(league, progress, c.tournamentsById),
    item: buildLeagueSpotlightItem(
      league,
      progress: progress,
      registrations: registrations.all,
      now: c.now,
    ),
  );
}

// ── Lista ───────────────────────────────────────────────────────────────────

SpotlightListSections _buildSections(
  _Selection selection,
  _SpotlightContext c,
) {
  final mine = _mineTournaments(selection, c);
  final mineIds = {for (final t in mine) t.id};
  final rest = [
    for (final t in selection.tournaments)
      if (!mineIds.contains(t.id)) t,
  ];
  List<SpotlightRow> rows(bool Function(DiscoveryTournament t) test) => [
        for (final t in rest)
          if (test(t))
            buildTournamentSpotlightRow(
              t,
              now: c.now,
              registration: c.registrationsOf(t.id).firstOrNull,
            ),
      ];
  return SpotlightListSections(
    mine: [
      for (final t in mine)
        for (final r in c.registrationsOf(t.id)) _myCard(r, t, c),
    ],
    live: rows(isSpotlightLive),
    leagues: [for (final l in selection.leagues) _leagueRow(l, c)],
    upcoming: rows(
      (t) => !isSpotlightLive(t) && !isTournamentTerminal(t.status),
    ),
    completed: rows((t) => isTournamentTerminal(t.status)),
  );
}

/// Torneios não terminais com inscrição, limitados ao que o baralho mostra:
/// soltos ou dentro de uma liga visível.
List<DiscoveryTournament> _mineTournaments(
  _Selection selection,
  _SpotlightContext c,
) {
  final shownIds = {
    for (final t in selection.tournaments) t.id,
    ...collectLeagueTournamentIds(selection.leagues),
  };
  return [
    for (final t in selection.filtered)
      if (shownIds.contains(t.id) &&
          !isTournamentTerminal(t.status) &&
          c.registrationsOf(t.id).isNotEmpty)
        t,
  ];
}

SpotlightMyCard _myCard(
  MyTournamentRegistration registration,
  DiscoveryTournament t,
  _SpotlightContext c,
) {
  final context = resolveLeagueContext(c.allLeagues, t.id);
  if (context == null) return buildSpotlightMyCard(registration, t, now: c.now);
  final stages = sortedLeagueStages(context.league);
  final number = stages.indexWhere((s) => s.id == context.stage.id) + 1;
  return buildSpotlightMyCard(
    registration,
    t,
    now: c.now,
    league: context.league,
    stageLabel: stageOrdinalLabel(number),
  );
}

SpotlightRow _leagueRow(DiscoveryLeague league, _SpotlightContext c) =>
    buildLeagueSpotlightRow(
      league,
      progress: resolveLeagueSpotlightProgress(league, c.tournamentsById),
      registrations: c.leagueRegistrations(league).all,
      now: c.now,
    );

// ── Resumo ──────────────────────────────────────────────────────────────────

/// Sobre o conjunto completo, não sobre o recorte nem o pool da busca.
String _summaryLabel(DiscoverySpotlightInput input, _SpotlightContext c) {
  final active = [
    for (final t in input.allTournaments ?? input.tournaments)
      if (!isTournamentTerminal(t.status)) t,
  ];
  final enrolled = active.fold(
    0,
    (sum, t) => sum + c.registrationsOf(t.id).length,
  );
  final matches = active.fold(0, (sum, t) => sum + t.liveMatchesNow);
  final open = active.where((t) => canRegisterOnSpotlight(t, c.now)).length;
  return joinSpotlightParts([
    if (enrolled > 0) enrolled == 1 ? '1 inscrição' : '$enrolled inscrições',
    if (matches > 0) liveMatchesLabel(matches),
    if (open > 0) open == 1 ? '1 aberto' : '$open abertos',
  ]);
}
