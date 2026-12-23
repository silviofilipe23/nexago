import 'package:nexago_app/features/organizer/domain/tournament_reviews/organizer_tournament_review_models.dart';
import 'package:nexago_app/features/organizer_public_profile/domain/organizer_public_profile_models.dart';
import 'package:nexago_app/features/prize_draw/domain/prize_draw.dart';
import 'package:nexago_app/features/tournament_voting/domain/tournament_voting.dart';
import 'package:nexago_app/features/tournaments/data/tournament_inscriptions_repository.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_enrolled_athletes_logic.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_live_stream.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_view_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_live_score.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_review_models.dart';

import 'tournament_detail_page_support.dart';
import 'tournament_poster_test_support.dart';

// Um torneio em cada momento, com todos os módulos ligados.

final afterEvent = DateTime(2027, 1, 20, 10);

const paidFem = {
  'fem': UserCategoryRegistration(registrationId: 'r9', isPaid: true),
};
const unpaidFem = {
  'fem': UserCategoryRegistration(registrationId: 'r9', isPaid: false),
};

const publicOrganizer = OrganizerPublicProfile(
  uid: pageManagerId,
  name: 'Areia Viva Eventos',
  isOrganizer: true,
);

const organizerScore = OrganizerReputation(
  reviewsCount: 86,
  tournamentsRated: 5,
  average: 4.7,
);

const publicScore = TournamentReviewSummary(
  tournamentId: 't1',
  tournamentName: 'Open de Verão',
  isOpen: false,
  eligibleCount: 40,
  count: 23,
  average: 4.6,
  aspects: {
    TournamentReviewAspect.organization: TournamentReviewAspectStat(
      count: 23,
      average: 4.6,
    ),
  },
);

TournamentReviewInvite reviewInvite(
  TournamentReviewInviteStatus status, {
  DateTime? closesAt,
}) => TournamentReviewInvite(
  tournamentId: 't1',
  tournamentName: 'Open de Verão',
  closesAt: closesAt ?? DateTime(2027, 1, 24, 12),
  status: status,
);

List<TournamentCategoryOffer> scenarioOffers({
  bool completed = false,
  bool published = false,
}) => [
  posterOffer(
    completed: completed,
    published: published,
    prizes: [posterPrize('1', 900), posterPrize('2', 450)],
  ),
  posterOffer(
    id: 'mix',
    name: 'Misto Livre',
    gender: 'mixed',
    fee: 140,
    completed: completed,
    published: published,
    prizes: [posterPrize('1', 600)],
  ),
];

TournamentDetail scenarioTournament({
  TournamentListingStatus status = TournamentListingStatus.open,
  String raw = 'open',
  bool completed = false,
  bool published = false,
  bool enrolledTeamsVisible = true,
  String? managerId = pageManagerId,
  DateTime? opensAt,
  String sport = 'beachVolleyball',
  TournamentLiveStream? liveStream,
}) => pageTournament(
  posterTournament(
    status: status,
    raw: raw,
    offers: scenarioOffers(completed: completed, published: published),
    opensAt: opensAt,
    sport: sport,
    regulations: 'Cada dupla joga ao menos dois jogos.',
  ),
  enrolledTeamsVisible: enrolledTeamsVisible,
  managerId: managerId,
  liveStream: liveStream,
);

/// Meu jogo às 15h40 e outro ao vivo na quadra ao lado.
List<TournamentMatchCardViewModel> gameDayCards() => [
  posterCard('m1', at: eventAt(15, 40), court: 'Quadra 2'),
  posterCard(
    'm2',
    a: 'rj',
    b: 'tn',
    at: eventAt(14, 50),
    court: 'Quadra 1',
    status: TournamentMatchStatus.inProgress,
    live: const MatchLiveScore(
      setsA: 0,
      setsB: 0,
      currentGamesA: 11,
      currentGamesB: 9,
    ),
  ),
];

/// Final decidida: ouro `me`, prata `cd`.
List<TournamentMatchCardViewModel> finalCards() => [
  posterCard(
    'f1',
    type: 'Final',
    pool: '',
    status: TournamentMatchStatus.completed,
    winner: 'me',
    at: eventAt(18, 0, 17),
  ),
];

/// Final do Misto já jogada, com o resto do evento ainda no ar.
TournamentMatchCardViewModel decidedMixFinal() => posterCard(
  'fm',
  a: 'cd',
  b: 'tn',
  category: 'mix',
  type: 'Final',
  pool: '',
  status: TournamentMatchStatus.completed,
  winner: 'tn',
  at: eventAt(13),
);

const liveStreamOn = TournamentLiveStream(videoId: 'abcdefghijk');

const closedDraw = PrizeDraw(
  tournamentId: 't1',
  status: PrizeDrawStatus.closed,
  prizes: [
    Prize(
      id: 'p1',
      name: 'Bola',
      quantity: 1,
      eligibility: PrizeEligibility.all,
      published: true,
    ),
  ],
);

VotingConfig get votingOn => const VotingConfig(enabled: true);

Map<String, VotingStandings> get votingOpen => const {
  'fem': VotingStandings(
    tournamentId: 't1',
    categoryId: 'fem',
    phase: VotingPhase.open,
    candidateCount: 4,
  ),
};

PageData upcomingPage({
  Map<String, UserCategoryRegistration> registrations = const {},
  TournamentDetail? tournament,
  bool signedIn = true,
  Stream<List<TournamentEnrolledTeam>> Function()? teamsStream,
}) => PageData(
  teamsStream: teamsStream,
  tournament: tournament ?? scenarioTournament(),
  profile: signedIn ? posterProfile() : null,
  signedIn: signedIn,
  registrations: registrations,
  organizerProfile: publicOrganizer,
  reputation: organizerScore,
);

PageData gameDayPage({
  TournamentLiveStream? liveStream,
  Map<String, UserCategoryRegistration> registrations = paidFem,
  List<TournamentMatchCardViewModel> extraCards = const [],
}) => PageData(
  tournament: scenarioTournament(published: true, liveStream: liveStream),
  now: posterGameDay,
  profile: posterProfile(),
  registrations: registrations,
  teamIds: const {'fem': 'me'},
  cards: [...gameDayCards(), ...extraCards],
  organizerProfile: publicOrganizer,
  votingConfig: votingOn,
  votingStandings: votingOpen,
);

/// Evento rolando para quem não joga.
PageData runningPage({
  bool signedIn = true,
  List<TournamentMatchCardViewModel> extraCards = const [],
}) => PageData(
  tournament: scenarioTournament(published: true),
  now: posterGameDay,
  signedIn: signedIn,
  profile: signedIn ? posterProfile(id: 'u-x') : null,
  cards: [gameDayCards().last, ...extraCards],
  organizerProfile: publicOrganizer,
  votingConfig: votingOn,
  votingStandings: votingOpen,
);

PageData finishedPage({
  TournamentReviewInvite? invite,
  TournamentReviewSummary? summary = publicScore,
  MyTournamentReview? myReview,
  TournamentListingStatus status = TournamentListingStatus.completed,
  bool enrolledTeamsVisible = true,
  TournamentLiveStream? liveStream,
  PrizeDraw? prizeDraw,
}) => PageData(
  prizeDraw: prizeDraw,
  tournament: scenarioTournament(
    status: status,
    raw: status.name,
    completed: true,
    published: true,
    enrolledTeamsVisible: enrolledTeamsVisible,
    liveStream: liveStream,
  ),
  now: afterEvent,
  profile: posterProfile(),
  registrations: paidFem,
  teamIds: const {'fem': 'me'},
  cards: finalCards(),
  organizerProfile: publicOrganizer,
  reputation: organizerScore,
  summary: summary,
  invite: invite,
  myReview: myReview,
);

PageData cancelledPage({
  Map<String, UserCategoryRegistration> registrations = const {},
}) => PageData(
  tournament: scenarioTournament(
    status: TournamentListingStatus.ended,
    raw: 'cancelled',
  ),
  profile: posterProfile(),
  registrations: registrations,
  organizerProfile: publicOrganizer,
);
