import 'package:nexago_app/core/profiles/app_user_profile.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/ranking/prediction_ranking_board.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/tournament_prediction_entry.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';

/// Dados de origem de exemplo (nomes fictícios) para os testes de domínio do
/// ranking dos palpites.

const String kViewer = 'bia';

/// Partida [id]; os lados são "[id]-A" e "[id]-B" e [winner] é 'A' ou 'B'.
TournamentMatchCardViewModel matchCard(
  String id, {
  String status = TournamentMatchStatus.scheduled,
  String? winner,
  String type = 'group',
  String pool = 'B',
  int round = 1,
  int number = 1,
  bool withTeams = true,
}) {
  final teamA = withTeams ? '$id-A' : '';
  final teamB = withTeams ? '$id-B' : '';
  TournamentMatchCardTeamViewModel side(String name) =>
      TournamentMatchCardTeamViewModel(displayName: name, players: const []);
  return TournamentMatchCardViewModel(
    match: TournamentMatch(
      id: id,
      tournamentId: 't1',
      categoryId: 'masc',
      round: round,
      matchType: type,
      poolId: pool,
      teamAId: teamA,
      teamBId: teamB,
      status: status,
      resultA: '',
      resultB: '',
      isGroupMatch: type == 'group',
      matchNumber: number,
      winnerId: winner == null ? null : '$id-$winner',
    ),
    teamA: side('Dupla A de $id'),
    teamB: side('Dupla B de $id'),
  );
}

TournamentMatchCardViewModel decided(String id, [String winner = 'A']) =>
    matchCard(id, status: TournamentMatchStatus.completed, winner: winner);

TournamentMatchCardViewModel live(String id) =>
    matchCard(id, status: TournamentMatchStatus.inProgress);

TournamentMatchCardViewModel canceled(String id) =>
    matchCard(id, status: TournamentMatchStatus.canceled);

TournamentMatchCardViewModel open(String id) => matchCard(id);

/// Palpites no formato {'m1': 'A'}: vira o id da equipe daquele lado.
Map<String, String> picksOf(Map<String, String> sides) => {
  for (final MapEntry(:key, :value) in sides.entries) key: '$key-$value',
};

/// [count] palpites em partidas que não estão na lista.
Map<String, String> fillerPicks(int count) => {
  for (var i = 0; i < count; i++) 'x$i': 'x$i-A',
};

TournamentPredictionEntry entryOf(
  String userId, {
  int score = 0,
  int? previousRank,
  Map<String, String> picks = const {},
}) => TournamentPredictionEntry(
  userId: userId,
  score: score,
  previousRank: previousRank,
  picks: picks,
);

AppUserProfile profileOf(
  String uid,
  String name, {
  String? nickname,
  String? email,
  String? city,
  String? level,
  Map<String, String> levels = const {},
  bool private = false,
}) => AppUserProfile(
  uid: uid,
  fullName: name,
  nickname: nickname,
  email: email,
  city: city,
  level: level,
  levelsBySportFirestore: levels,
  isProfilePrivate: private,
);

final Map<String, AppUserProfile> sampleProfiles = {
  for (final (uid, name) in const [
    ('rafa', 'Rafa Lima'),
    ('malu', 'Malu Castro'),
    ('gui', 'Guilherme Albuquerque Neto'),
    ('theo', 'Théo Barros'),
    (kViewer, 'Bia Monteiro'),
    ('caio', 'Caio Antunes'),
  ])
    uid: profileOf(uid, name, city: 'Goiânia - GO', level: 'Intermediário 1'),
};

TournamentDetail sampleTournament() => TournamentDetail(
  id: 't1',
  name: 'Copa Areia Dourada',
  location: 'Arena Dourada',
  city: 'Goiânia',
  dateLabel: '',
  startDate: DateTime(2027),
  endDate: null,
  categories: const [],
  format: TournamentFormat.dupla,
  priceLabel: '',
  priceValue: 0,
  spotsLeft: 0,
  spotsTotal: 0,
  status: TournamentListingStatus.open,
  featured: false,
  enrolledCount: 0,
  liveMatchesNow: 0,
  sport: 'beachVolleyball',
  categoryOffers: const [
    TournamentCategoryOffer(
      id: 'masc',
      name: 'Masculino Intermediário',
      entryFee: 0,
    ),
  ],
);

PredictionRankingBoard boardOf(
  List<TournamentPredictionEntry> entries, {
  List<TournamentMatchCardViewModel>? cards = const [],
  Map<String, AppUserProfile>? profiles,
  TournamentDetail? tournament,
  String? viewerId = kViewer,
  TournamentPredictionEntry? viewerEntry,
}) => buildPredictionRankingBoard(
  entries: entries,
  cards: cards,
  profiles: profiles ?? sampleProfiles,
  tournament: tournament ?? sampleTournament(),
  viewerId: viewerId,
  viewerEntry: viewerEntry,
);
