import '../../../core/sports/sport_catalog.dart';
import '../../tournaments/domain/tournament_discovery_helpers.dart';
import '../../tournaments/domain/tournament_discovery_models.dart';
import '../../tournaments/domain/tournament_listing_status.dart';

/// Abaixo disso (e acima de zero), as vagas viram "Últimas N".
const int kAthleteHomeLastSpotsThreshold = 2;

/// Selo de vagas do card: "6 vagas" (folgado) ou "Últimas 2" (apertado).
class AthleteHomeSpotsBadge {
  const AthleteHomeSpotsBadge({required this.label, required this.scarce});

  final String label;

  /// `true` = poucas vagas (amarelo); `false` = folgado (verde).
  final bool scarce;
}

sealed class AthleteHomeCompetitionItem {
  const AthleteHomeCompetitionItem();

  DateTime get sortDate;
  String get title;
  String get subtitle;
  String? get imageUrl;

  /// Esporte que escolhe a capa padrão quando `imageUrl` falta. Vazio = sem
  /// arte, cai no gradiente do tile.
  String get coverSport;

  /// Menor inscrição ("R\$ 120"); `null` = sem linha de preço.
  String? get priceLabel => null;

  /// Por quem se paga: "/dupla" ou "/atleta".
  String get priceUnit => '';

  /// Selo de vagas; `null` = sem selo.
  AthleteHomeSpotsBadge? get spotsBadge => null;
}

/// Selo das vagas que sobram: some sem contagem, lotado ou encerrado.
AthleteHomeSpotsBadge? athleteHomeSpotsBadge({
  required int spotsLeft,
  required int spotsTotal,
  required bool terminal,
}) {
  if (terminal || spotsTotal <= 0 || spotsLeft <= 0) return null;
  if (spotsLeft <= kAthleteHomeLastSpotsThreshold) {
    return AthleteHomeSpotsBadge(label: 'Últimas $spotsLeft', scarce: true);
  }
  return AthleteHomeSpotsBadge(label: '$spotsLeft vagas', scarce: false);
}

final class AthleteHomeTournamentItem extends AthleteHomeCompetitionItem {
  const AthleteHomeTournamentItem(this.tournament);

  final DiscoveryTournament tournament;

  @override
  DateTime get sortDate => tournament.startDate;

  @override
  String get title => tournament.name;

  /// "Goiânia · Vôlei de praia": a cidade e o esporte, o que houver.
  @override
  String get subtitle => [
        tournament.city.trim(),
        SportCatalog.labelOf(tournament.sport) ?? '',
      ].where((part) => part.isNotEmpty).join(' · ');

  @override
  String? get imageUrl {
    final url = tournament.imageUrl?.trim();
    return url != null && url.isNotEmpty ? url : null;
  }

  @override
  String get coverSport => tournament.sport;

  bool get _terminal => isTournamentTerminal(tournament.status);

  @override
  String? get priceLabel {
    if (_terminal || tournament.priceValue <= 0) return null;
    final label = tournament.priceLabel.trim();
    return label.isEmpty ? null : label;
  }

  @override
  String get priceUnit =>
      tournament.format == TournamentFormat.individual ? '/atleta' : '/dupla';

  @override
  AthleteHomeSpotsBadge? get spotsBadge => athleteHomeSpotsBadge(
        spotsLeft: tournament.spotsLeft,
        spotsTotal: tournament.spotsTotal,
        terminal: _terminal,
      );
}

final class AthleteHomeLeagueItem extends AthleteHomeCompetitionItem {
  const AthleteHomeLeagueItem({
    required this.league,
    required this.sortDate,
  });

  final DiscoveryLeague league;
  @override
  final DateTime sortDate;

  @override
  String get title => league.name;

  @override
  String get subtitle {
    final kind = league.isLadder ? 'Liga em escada' : 'Liga';
    final city = league.city?.trim();
    if (city != null && city.isNotEmpty) return '$kind · $city';
    final season = league.seasonLabel?.trim();
    if (season != null && season.isNotEmpty) return '$kind · $season';
    return league.isLadder ? kind : 'Liga · Circuito';
  }

  @override
  String? get imageUrl {
    final url = league.coverUrl?.trim();
    return url != null && url.isNotEmpty ? url : null;
  }

  @override
  String get coverSport => league.sport;
}

DateTime _dayStart(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

int compareAthleteHomeCompetitionItems(
  AthleteHomeCompetitionItem a,
  AthleteHomeCompetitionItem b, {
  DateTime? now,
}) {
  final clock = now ?? DateTime.now();
  final today = _dayStart(clock);
  final aStart = a.sortDate;
  final bStart = b.sortDate;
  final aPast = aStart.isBefore(today);
  final bPast = bStart.isBefore(today);

  if (!aPast && bPast) return -1;
  if (aPast && !bPast) return 1;
  if (!aPast && !bPast) {
    final cmp = aStart.compareTo(bStart);
    if (cmp != 0) return cmp;
    return a.title.toLowerCase().compareTo(b.title.toLowerCase());
  }

  final cmp = bStart.compareTo(aStart);
  if (cmp != 0) return cmp;
  return a.title.toLowerCase().compareTo(b.title.toLowerCase());
}

DateTime? _leagueSortDate(
  DiscoveryLeague league,
  Map<String, DiscoveryTournament> tournamentsById,
) {
  return discoveryLeagueNearestStartDate(league, tournamentsById) ??
      league.seasonStartAt;
}

/// Até [limit] competições (torneios + ligas) ordenadas pela data mais próxima.
List<AthleteHomeCompetitionItem> pickAthleteHomeCompetitionsPreview({
  required List<DiscoveryTournament> tournaments,
  required List<DiscoveryLeague> leagues,
  int limit = 5,
  DateTime? now,
}) {
  if (limit <= 0) return const [];

  final tournamentsById = {for (final t in tournaments) t.id: t};
  final items = <AthleteHomeCompetitionItem>[
    for (final tournament in tournaments) AthleteHomeTournamentItem(tournament),
    for (final league in leagues)
      if (_leagueSortDate(league, tournamentsById) case final date?)
        AthleteHomeLeagueItem(league: league, sortDate: date),
  ];

  items.sort(
    (a, b) => compareAthleteHomeCompetitionItems(a, b, now: now),
  );

  return items.take(limit).toList();
}
