import 'package:nexago_app/features/tournaments/domain/league_ranking_logic.dart';
import 'package:nexago_app/features/tournaments/domain/league_ranking_models.dart';
import 'package:nexago_app/features/tournaments/domain/league_season/league_season_input.dart';
import 'package:nexago_app/features/tournaments/domain/league_season/league_season_view.dart';
import 'package:nexago_app/features/tournaments/domain/league_season/league_season_view_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';

/// 23/12/2026: 24 dias antes da Etapa 6.
final seasonNow = DateTime(2026, 12, 23, 10);

const biaTeamId = 'fi-09';
const marinaTeamId = 'fi-01';
const fiCategoryId = 'fi';

/// O "pts" vem preso ao número.
String pts(String number) => '$number\u00A0pts';

/// Dupla e colocação por etapa (0 = sem resultado), do exemplo do protótipo.
const _fiCampaigns = <(String, String, List<int>)>[
  ('Marina Prado', 'Jú Sampaio', [1, 2, 1, 3, 1]),
  ('Carol Dias', 'Rafa Lemos', [2, 1, 3, 1, 2]),
  ('Thaís Moura', 'Gabi Nunes', [3, 3, 2, 2, 4]),
  ('Lívia Castro', 'Duda Reis', [4, 5, 4, 5, 3]),
  ('Paula Viana', 'Isa Torres', [5, 4, 5, 4, 5]),
  ('Nina Araújo', 'Bel Franco', [5, 5, 5, 0, 5]),
  ('Cris Lopes', 'Mel Barros', [9, 5, 5, 5, 9]),
  ('Aline Souza', 'Teca Ramos', [5, 9, 9, 9, 5]),
  ('Bia Rezende', 'Lara Couto', [9, 0, 5, 9, 9]),
  ('Vivi Mendes', 'Sol Pires', [9, 9, 9, 9, 17]),
  ('Tati Rocha', 'Lu Farias', [17, 9, 17, 9, 9]),
  ('Rê Campos', 'Mari Leal', [0, 17, 9, 17, 9]),
  ('Débora Luz', 'Kika Alves', [17, 17, 0, 0, 17]),
  ('Fê Guedes', 'Jana Melo', [0, 0, 17, 17, 0]),
];

const _pointsByPlace = {1: 500, 2: 400, 3: 320, 4: 260, 5: 200, 9: 120, 17: 60};
const _bucketByPlace = {5: 'quarters', 9: 'r16', 17: 'r32'};

/// Como o servidor grava: colocação exata só de 1 a 4, fase nas demais.
LeagueStageResult stageResult(int stage, int place, {int? points}) =>
    LeagueStageResult(
      tournamentId: 't$stage',
      place: place <= 4 ? place : 0,
      points: points ?? _pointsByPlace[place]!,
      stageOrder: stage,
      placementBucket: _bucketByPlace[place],
    );

LeagueTeamRankingEntry teamEntry(
  String teamId,
  List<LeagueStageResult> results, {
  String categoryId = fiCategoryId,
  LeaguePointsCountingMode mode = LeaguePointsCountingMode.best4Of6,
  int? total,
}) => LeagueTeamRankingEntry(
  id: 'l_${categoryId}_$teamId',
  leagueId: 'l',
  categoryId: categoryId,
  teamId: teamId,
  stageResults: results,
  effectivePoints: total ?? effectivePointsForMode(results, mode),
  rawPoints: results.fold(0, (sum, r) => sum + r.points),
  countingMode: mode,
);

LeagueAthleteRankingEntry athleteEntry(
  String athleteId,
  List<LeagueStageResult> results, {
  String categoryId = fiCategoryId,
}) => LeagueAthleteRankingEntry(
  id: 'l_${categoryId}_$athleteId',
  leagueId: 'l',
  categoryId: categoryId,
  athleteId: athleteId,
  stageResults: results,
  effectivePoints: effectivePointsForMode(
    results,
    LeaguePointsCountingMode.best4Of6,
  ),
  rawPoints: results.fold(0, (sum, r) => sum + r.points),
  countingMode: LeaguePointsCountingMode.best4Of6,
);

String _teamId(int index) => 'fi-${'${index + 1}'.padLeft(2, '0')}';

List<LeagueStageResult> _resultsOf(List<int> places) => [
  for (final (i, place) in places.indexed)
    if (place > 0) stageResult(i + 1, place),
];

List<LeagueTeamRankingEntry> fiEntries({
  LeaguePointsCountingMode mode = LeaguePointsCountingMode.best4Of6,
}) => [
  for (final (i, (_, _, places)) in _fiCampaigns.indexed)
    teamEntry(_teamId(i), _resultsOf(places), mode: mode),
];

List<LeagueAthleteRankingEntry> fiAthleteEntries() => [
  for (final (i, (_, _, places)) in _fiCampaigns.indexed) ...[
    athleteEntry('${_teamId(i)}-a', _resultsOf(places)),
    athleteEntry('${_teamId(i)}-b', _resultsOf(places)),
  ],
];

final fiTeamNames = <String, String>{
  for (final (i, (a, b, _)) in _fiCampaigns.indexed) _teamId(i): '$a / $b',
};

final fiAthleteNames = <String, String>{
  for (final (i, (a, b, _)) in _fiCampaigns.indexed) ...{
    '${_teamId(i)}-a': a,
    '${_teamId(i)}-b': b,
  },
};

TournamentCategoryOffer offerOf(String id, {int? teamSize}) =>
    TournamentCategoryOffer(
      id: id,
      name: id,
      entryFee: 180,
      maxTeams: 12,
      teamSize: teamSize,
    );

final _allOffers = [offerOf('mo'), offerOf(fiCategoryId), offerOf('mx')];

DiscoveryTournament tournamentOf(
  String id, {
  String name = 'Torneio',
  String location = 'Arena Areia Viva',
  String city = 'Goiânia',
  DateTime? start,
  DateTime? end,
  TournamentListingStatus status = TournamentListingStatus.completed,
  int enrolled = 0,
  int live = 0,
  DateTime? opensAt,
  List<TournamentCategoryOffer>? offers,
}) {
  final startDate = start ?? DateTime(2026, 8, 15);
  return DiscoveryTournament(
    id: id,
    name: name,
    location: location,
    city: city,
    dateLabel: '',
    startDate: startDate,
    endDate: end ?? startDate.add(const Duration(days: 1)),
    categories: const [],
    format: TournamentFormat.dupla,
    priceLabel: '',
    priceValue: 160,
    spotsLeft: 10,
    spotsTotal: 48,
    status: status,
    featured: false,
    enrolledCount: enrolled,
    liveMatchesNow: live,
    registrationOpensAt: opensAt,
    sport: 'beachVolleyball',
    categoryOffers: offers ?? _allOffers,
  );
}

DiscoveryTournament finalStageTournament({
  TournamentListingStatus status = TournamentListingStatus.open,
  int live = 0,
  DateTime? opensAt,
}) => tournamentOf(
  't6',
  name: 'Open de Verão Areia Viva',
  start: DateTime(2027, 1, 16),
  status: status,
  live: live,
  opensAt: opensAt,
  enrolled: 38,
);

Map<String, DiscoveryTournament> seasonTournaments({
  DiscoveryTournament? stage6,
}) => {
  for (final tournament in [
    tournamentOf(
      't1',
      name: 'Abertura Areia Viva',
      start: DateTime(2026, 8, 15),
      enrolled: 52,
    ),
    tournamentOf(
      't2',
      name: 'Copa Cerrado Beach',
      location: 'Arena Cerrado Beach',
      city: 'Anápolis',
      start: DateTime(2026, 9, 12),
      enrolled: 46,
    ),
    tournamentOf(
      't3',
      name: 'Open Pé na Areia',
      location: 'Arena Pé na Areia',
      city: 'Aparecida de Goiânia',
      start: DateTime(2026, 10, 10),
      enrolled: 50,
    ),
    tournamentOf(
      't4',
      name: 'Festival Beira Lago',
      location: 'Arena Beira Lago',
      city: 'Caldas Novas',
      start: DateTime(2026, 11, 7),
      enrolled: 44,
    ),
    tournamentOf(
      't5',
      name: 'Desafio de Dezembro',
      start: DateTime(2026, 12, 5),
      enrolled: 54,
    ),
    stage6 ?? finalStageTournament(),
  ])
    tournament.id: tournament,
};

DiscoveryLeagueStage stageOf(
  int order, {
  String? name,
  List<String>? tournamentIds,
  LeagueStageState? state,
  DateTime? startAt,
  DateTime? endAt,
  String? dateLabel,
}) => DiscoveryLeagueStage(
  id: 'etapa-$order',
  name: name ?? 'Etapa $order',
  order: order,
  tournamentIds: tournamentIds ?? ['t$order'],
  state: state,
  startAt: startAt,
  endAt: endAt,
  dateLabel: dateLabel,
);

/// A Grande Final como o organizador grava: mais um item de `stages[]`.
DiscoveryLeagueStage grandFinalStage({
  int order = 7,
  List<String> tournamentIds = const [],
  DateTime? startAt,
}) => DiscoveryLeagueStage(
  id: 'grand-final',
  name: 'Grande Final',
  order: order,
  tournamentIds: tournamentIds,
  startAt: startAt,
  isGrandFinal: true,
);

const seasonCategories = [
  DiscoveryLeagueCategory(id: 'mo', name: 'Masculino Open', genderType: 'male'),
  DiscoveryLeagueCategory(
    id: fiCategoryId,
    name: 'Feminino Intermediário',
    genderType: 'female',
  ),
  DiscoveryLeagueCategory(id: 'mx', name: 'Misto', genderType: 'mixed'),
];

DiscoveryLeague leagueOf({
  List<DiscoveryLeagueStage>? stages,
  List<DiscoveryLeagueCategory> categories = seasonCategories,
  LeaguePointsCountingMode mode = LeaguePointsCountingMode.best4Of6,
  int? planned = 6,
  bool grandFinal = true,
  int spots = 8,
  String? seasonLabel = 'Temporada 2026/27',
  DateTime? seasonStart,
  bool hasSeasonEnd = true,
  String? city = 'Goiânia',
  String? state = 'GO',
  String? description = 'Circuito de vôlei de praia em duplas.',
  String? listingStatus = 'open',
}) => DiscoveryLeague(
  id: 'l',
  name: 'Circuito Areia Viva',
  stages: stages ?? [for (var n = 1; n <= 6; n++) stageOf(n)],
  seasonLabel: seasonLabel,
  city: city,
  state: state,
  organizationName: 'Areia Viva Eventos',
  managerId: 'org-1',
  description: description,
  sport: 'beachVolleyball',
  listingStatus: listingStatus,
  seasonStartAt: seasonStart,
  seasonEndAt: hasSeasonEnd ? DateTime(2027, 3, 20) : null,
  categories: categories,
  countingStagesMode: mode,
  plannedStagesCount: planned,
  grandFinalEnabled: grandFinal,
  grandFinalSpots: spots,
);

/// A tela de quem olha: por padrão a Bia; `viewerTeamIds: {}` = visitante.
LeagueSeasonView seasonView({
  DiscoveryLeague? league,
  Map<String, DiscoveryTournament>? tournaments,
  List<LeagueTeamRankingEntry>? teams,
  List<LeagueAthleteRankingEntry>? athletes,
  Map<String, String>? teamNames,
  Map<String, String>? athleteNames,
  Set<String> viewerTeamIds = const {biaTeamId},
  String viewerUid = 'fi-09-a',
  String? viewerGender = 'Feminino',
  DateTime? now,
}) => buildLeagueSeasonView(
  LeagueSeasonInput(
    league: league ?? leagueOf(),
    tournamentsById: tournaments ?? seasonTournaments(),
    teamEntries: teams ?? fiEntries(),
    athleteEntries: athletes ?? fiAthleteEntries(),
    teamNames: teamNames ?? fiTeamNames,
    athleteNames: athleteNames ?? fiAthleteNames,
    viewerTeamIds: viewerTeamIds,
    viewerUid: viewerUid,
    viewerGender: viewerGender,
    now: now ?? seasonNow,
  ),
);

/// O Enzo: nunca jogou a liga.
LeagueSeasonView visitorView({
  DiscoveryLeague? league,
  Map<String, DiscoveryTournament>? tournaments,
  List<LeagueTeamRankingEntry>? teams,
  String? gender = 'Feminino',
}) => seasonView(
  league: league,
  tournaments: tournaments,
  teams: teams,
  viewerTeamIds: const {},
  viewerUid: 'enzo',
  viewerGender: gender,
);

Map<String, DiscoveryTournament> endedTournaments() => seasonTournaments(
  stage6: finalStageTournament(status: TournamentListingStatus.completed),
);
