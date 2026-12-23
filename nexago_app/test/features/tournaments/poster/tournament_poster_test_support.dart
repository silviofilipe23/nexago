import 'package:flutter/painting.dart' show Color;
import 'package:nexago_app/core/time/nexago_event_timezone.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_live_score.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_set.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';

/// 23/12/2026, 10h: 24 dias antes do torneio de [posterTournament].
final posterNow = DateTime(2026, 12, 23, 10);

/// Instante na parede de São Paulo, independente do fuso da máquina.
DateTime eventAt(int hour, [int minute = 0, int day = 16]) =>
    nexagoEventDateTime(
      year: 2027,
      month: 1,
      day: day,
      hour: hour,
      minute: minute,
    );

/// 16/01/2027, 15:10 em São Paulo, como o relógio do aparelho entrega.
final posterGameDay = eventAt(15, 10).toLocal();

TournamentCategoryOffer posterOffer({
  String id = 'fem',
  String name = 'Feminino Iniciante',
  double fee = 120,
  int max = 16,
  int left = 4,
  String gender = 'female',
  String level = '',
  String minLevel = '',
  String ageMode = '',
  int? ageMax,
  String format = 'Pool Play + SE',
  int? teamSize,
  bool closed = false,
  bool completed = false,
  bool waitlist = true,
  bool published = false,
  bool? genderFree,
  DateTime? startsAt,
  int overall = 0,
  int extra = 0,
  List<TournamentCategoryPrize> prizes = const [],
}) => TournamentCategoryOffer(
  id: id,
  name: name,
  entryFee: fee,
  maxTeams: max,
  spotsTotal: max,
  spotsLeft: left,
  genderType: gender,
  level: level,
  minLevel: minLevel,
  ageRestrictionMode: ageMode,
  ageMaxYears: ageMax,
  bracketFormat: format,
  teamSize: teamSize,
  registrationClosed: closed,
  isCompleted: completed,
  waitlistEnabled: waitlist,
  bracketPublished: published,
  genderFree: genderFree ?? false,
  startsAt: startsAt,
  overallQualifiers: overall,
  extraQualifiers: extra,
  prizes: prizes,
);

TournamentCategoryPrize posterPrize(String position, double value) =>
    TournamentCategoryPrize(position: position, value: value);

TournamentDetail posterTournament({
  List<TournamentCategoryOffer>? offers,
  TournamentListingStatus status = TournamentListingStatus.open,
  String? raw = 'open',
  DateTime? start,
  DateTime? end,
  bool singleDay = false,
  DateTime? opensAt,
  DateTime? closesAt,
  int liveMatches = 0,
  int spotsTotal = 0,
  int spotsLeft = 0,
  double price = 120,
  TournamentFormat format = TournamentFormat.dupla,
  String sport = 'beachVolleyball',
  String location = 'Arena Areia Viva',
  String city = 'Goiânia',
  String? address,
  String? leagueId,
  int? stageOrder,
  String? stageName,
  String? regulations,
  List<TournamentPrize> prizes = const [],
}) => TournamentDetail(
  id: 't1',
  name: 'Open de Verão',
  location: location,
  city: city,
  dateLabel: '',
  startDate: start ?? DateTime(2027, 1, 16),
  endDate: singleDay ? null : end ?? DateTime(2027, 1, 17, 23, 59),
  categories: const [],
  format: format,
  priceLabel: '',
  priceValue: price,
  spotsLeft: spotsLeft,
  spotsTotal: spotsTotal,
  status: status,
  featured: false,
  enrolledCount: 0,
  liveMatchesNow: liveMatches,
  categoryOffers: offers ?? [posterOffer()],
  listingStatusRaw: raw,
  registrationOpensAt: opensAt,
  registrationClosesAt: closesAt,
  sport: sport,
  locationAddress: address,
  leagueId: leagueId,
  leagueStageOrder: stageOrder,
  leagueStageName: stageName,
  regulationsText: regulations,
  tournamentPrizes: prizes,
);

AthleteProfile posterProfile({
  String id = 'u-me',
  String gender = 'Feminino',
  String level = 'intermediario_1',
  String? birthDate,
}) => AthleteProfile(
  id: id,
  name: 'Marina Alves',
  sport: 'Vôlei de praia',
  level: level,
  city: 'Goiânia',
  gender: gender,
  birthDate: birthDate,
);

/// Elenco de cada equipe usada nas partidas de teste.
const _rosters = <String, List<(String, String)>>{
  'me': [('u-me', 'Marina Alves'), ('u-bia', 'Bia Rocha')],
  'cd': [('u-c', 'Carol Nunes'), ('u-d', 'Dani Farias')],
  'rj': [('u-r', 'Rafa Lima'), ('u-j', 'Ju Paes')],
  'tn': [('u-t', 'Tati Melo'), ('u-n', 'Nina Costa')],
};

TournamentMatchCardTeamViewModel _side(String teamId) {
  final roster = _rosters[teamId];
  if (roster == null) {
    return TournamentMatchCardTeamViewModel(
      displayName: teamId.isEmpty ? 'Equipe B' : teamId,
      players: const [],
    );
  }
  return TournamentMatchCardTeamViewModel(
    displayName: roster.map((p) => p.$2).join(' / '),
    players: [
      for (final (_, name) in roster)
        TournamentMatchCardPlayerViewModel(
          initials: name.split(' ').map((w) => w[0]).join(),
          avatarColor: const Color(0xFF000000),
          name: name,
        ),
    ],
    rosterNames: [for (final p in roster) p.$2],
    rosterUids: [for (final p in roster) p.$1],
  );
}

TournamentMatchCardViewModel posterCard(
  String id, {
  String a = 'me',
  String b = 'cd',
  String category = 'fem',
  String status = TournamentMatchStatus.scheduled,
  DateTime? at,
  DateTime? endedAt,
  String? court,
  String pool = 'B',
  String type = 'Group',
  int round = 1,
  int number = 1,
  int bestOf = 1,
  String? winner,
  String queue = '',
  List<TournamentMatchSet> sets = const [],
  MatchLiveScore? live,
}) => TournamentMatchCardViewModel(
  match: TournamentMatch(
    id: id,
    tournamentId: 't1',
    categoryId: category,
    round: round,
    matchType: type,
    poolId: pool,
    teamAId: a,
    teamBId: b,
    status: status,
    resultA: '',
    resultB: '',
    isGroupMatch: pool.isNotEmpty,
    matchNumber: number,
    scheduleTime: at,
    matchEndedAt: endedAt,
    courtName: court,
    winnerId: winner,
    queueStatus: queue,
    bestOf: bestOf,
    sets: sets,
    liveScore: live,
  ),
  teamA: _side(a),
  teamB: _side(b),
);
