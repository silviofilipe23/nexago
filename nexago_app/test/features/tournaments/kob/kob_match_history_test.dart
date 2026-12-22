import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/core/profiles/app_user_profile.dart';
import 'package:nexago_app/core/profiles/users_repository.dart';
import 'package:nexago_app/features/athlete/data/match_history/firestore_athlete_match_history_data_source.dart';
import 'package:nexago_app/features/athlete/domain/athlete_profile_stats_logic.dart';
import 'package:nexago_app/features/athlete/domain/gamification_models.dart';
import 'package:nexago_app/features/athlete/domain/match_history/athlete_match_history_models.dart';
import 'package:nexago_app/features/athlete/domain/match_history/athlete_tournament_detail_mapper.dart';
import 'package:nexago_app/features/athlete/domain/match_history/athlete_tournament_detail_models.dart';
import 'package:nexago_app/features/tournaments/data/tournament_match_enrichment_service.dart';
import 'package:nexago_app/features/tournaments/data/tournament_matches_repository.dart';
import 'package:nexago_app/features/tournaments/data/tournament_teams_repository.dart';
import 'package:nexago_app/features/tournaments/data/tournaments_repository.dart';
import 'package:nexago_app/features/tournaments/domain/focus/campaign_share_data.dart';
import 'package:nexago_app/features/tournaments/domain/kob/kob_athlete_history.dart';
import 'package:nexago_app/features/tournaments/domain/kob/kob_category.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_detail_model.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_set.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_team.dart';

import 'kob_fixtures.dart';

const _names = {
  'eu': 'Eva Melo',
  'ana': 'Ana Lima',
  'bia': 'Bia Reis',
  'carla': 'Carla Sá',
};

/// A equipe solo de cada atleta tem o id dele; "duo" é a dupla fixa de `eu`.
final _teams = {
  for (final id in _names.keys)
    id: TournamentTeam(id: id, player1Id: id, player2Id: id),
  'duo': const TournamentTeam(id: 'duo', player1Id: 'eu', player2Id: 'ana'),
  'rival':
      const TournamentTeam(id: 'rival', player1Id: 'bia', player2Id: 'carla'),
};

class _Teams extends Fake implements TournamentTeamsRepository {
  @override
  Future<List<TournamentTeam>> teamsForAthlete(String uid) async => [
        for (final team in _teams.values)
          if (team.containsPlayer(uid)) team
      ];

  @override
  Future<Map<String, TournamentTeam>> getTeamsByIds(Set<String> ids) async => {
        for (final id in ids)
          if (_teams[id] case final team?) id: team
      };
}

class _Matches extends Fake implements TournamentMatchesRepository {
  _Matches(this.matches);

  final List<TournamentMatch> matches;

  @override
  Future<List<TournamentMatch>> getByAthleteTeams(
    Iterable<TournamentTeam> teams,
  ) async =>
      [
        for (final match in matches)
          if (teams.any((team) => match.sideOfTeam(team.id) != null)) match,
      ];
}

class _Users extends Fake implements UsersRepository {
  @override
  Future<Map<String, AppUserProfile>> getUsersByIds(
    Iterable<String> uids,
  ) async =>
      {
        for (final id in uids)
          id: AppUserProfile(uid: id, fullName: _names[id]),
      };
}

class _Tournaments extends Fake implements TournamentsRepository {
  _Tournaments(this.details);

  final Map<String, TournamentDetail> details;

  @override
  Future<Map<String, TournamentDetail>> getTournamentDetails(
    Set<String> ids,
  ) async =>
      details;
}

TournamentDetail _tournament({KobCategoryState? kob}) => TournamentDetail(
      id: 't1',
      name: 'Copa',
      location: 'Arena',
      city: 'Goiânia',
      dateLabel: 'DEZ 2026',
      startDate: DateTime(2026, 12, 1),
      endDate: null,
      categories: const [TournamentGenderCat.f],
      format: TournamentFormat.individual,
      priceLabel: '',
      priceValue: 0,
      spotsLeft: 0,
      spotsTotal: 8,
      status: TournamentListingStatus.completed,
      featured: false,
      enrolledCount: 8,
      liveMatchesNow: 0,
      categoryOffers: [
        TournamentCategoryOffer(
          id: kobCategoryId,
          name: 'Feminino Open',
          entryFee: 0,
          genderType: 'Feminino',
          bracketFormat: 'king_of_beach',
          kob: kob ?? const KobCategoryState(config: KobConfig()),
        ),
      ],
    );

final _at = DateTime.utc(2026, 12, 5, 15);

final _won = kobMatch(
  id: 'k1',
  stage: 2,
  groupId: '2',
  sideA: ['bia', 'carla'],
  sideB: ['ana', 'eu'],
  winner: 'B',
  score: (12, 21),
  scheduleTime: _at,
);

TournamentMatch _final({required bool iAmFinalist, String winner = 'A'}) =>
    kobMatch(
      id: 'kf',
      isFinal: true,
      sideA: ['eu', 'ana'],
      sideB: ['bia', 'carla'],
      finalistA: iAmFinalist ? 'eu' : 'ana',
      finalistB: 'bia',
      winner: winner,
      score: winner == 'A' ? (21, 18) : (18, 21),
      scheduleTime: _at.add(const Duration(hours: 1)),
    );

final _fixedDuo = TournamentMatch(
  id: 'fixo',
  tournamentId: 't2',
  categoryId: 'cat-dupla',
  round: 1,
  matchType: 'Final',
  poolId: '',
  teamAId: 'duo',
  teamBId: 'rival',
  status: TournamentMatchStatus.completed,
  resultA: '',
  resultB: '',
  isGroupMatch: false,
  matchNumber: 1,
  winnerId: 'rival',
  sets: const [TournamentMatchSet(a: 10, b: 21)],
  scheduleTime: _at.subtract(const Duration(days: 30)),
);

Future<AthleteMatchHistoryBundle> _historyOf(
  List<TournamentMatch> matches, {
  KobCategoryState? kob,
}) {
  final teams = _Teams();
  return FirestoreAthleteMatchHistoryDataSource(
    teamsRepository: teams,
    matchesRepository: _Matches(matches),
    tournamentsRepository: _Tournaments({'t1': _tournament(kob: kob)}),
    enrichmentService: TournamentMatchEnrichmentService(
      teamsRepository: teams,
      usersRepository: _Users(),
    ),
  ).fetchHistory('eu');
}

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  group('histórico com os dois formatos', () {
    test('a linha do rodízio diz contra quem, com quem e em que fase',
        () async {
      final bundle = await _historyOf([_won, _fixedDuo]);
      final item = bundle.matches.firstWhere((m) => m.id == 'k1');

      expect(item.isWin, isTrue);
      expect(item.opponentLabel, 'Bia Reis / Carla Sá');
      expect(item.lineupLine, 'com Ana Lima · Segunda fase');
      expect(item.scoreDisplay, '21-12');
    });

    test('a linha da dupla fixa continua como era', () async {
      final bundle = await _historyOf([_won, _fixedDuo]);
      final item = bundle.matches.firstWhere((m) => m.id == 'fixo');

      expect(item.isWin, isFalse);
      expect(item.opponentLabel, 'Bia Reis / Carla Sá');
      expect(item.lineupLine, isNull);
      final tournament = bundle.tournaments.firstWhere((t) => t.id == 't2');
      expect(tournament.placement, 0);
    });

    test('os jogos contam nos números do perfil', () async {
      final bundle = await _historyOf([_won, _fixedDuo]);
      final stats = buildAthleteProfileStats(
        gamification: GamificationSummary.initial(),
        matches: bundle.matches,
      );

      expect((stats.games, stats.wins), (2, 1));
      expect(bundle.seasonSummary.losses, 1);
    });
  });

  group('título', () {
    test('a finalista que vence leva o ouro', () async {
      final bundle = await _historyOf([_won, _final(iAmFinalist: true)]);

      expect(bundle.tournaments.single.medal, TournamentPlacement.gold);
    });

    test('a finalista que perde fica com a prata', () async {
      final bundle = await _historyOf([_final(iAmFinalist: true, winner: 'B')]);

      expect(bundle.tournaments.single.medal, TournamentPlacement.silver);
    });

    test('a parceira escolhida vence o jogo, mas não leva o título', () async {
      final bundle = await _historyOf([_won, _final(iAmFinalist: false)]);

      expect(bundle.matches.where((m) => m.isWin), hasLength(2));
      expect(bundle.tournaments.single.medal, TournamentPlacement.other);
      expect(
        campaignPlacementOf(
          [_final(iAmFinalist: false)],
          kobCategoryId,
          {'eu'},
        ),
        CampaignPlacement.none,
      );
    });

    test('quem ficou em 3º e jogou a final como parceira segue em 3º',
        () async {
      final bundle = await _historyOf(
        [_won, _final(iAmFinalist: false)],
        kob: const KobCategoryState(
          config: KobConfig(),
          finalSnapshot: KobFinalSnapshot(
            finalists: ['ana', 'bia'],
            partners: ['eu', 'carla'],
            third: 'eu',
          ),
        ),
      );

      expect(bundle.tournaments.single.medal, TournamentPlacement.bronze);
    });
  });

  group('campanha no torneio', () {
    AthleteTournamentDetail detailOf(AthleteTournamentHistoryItem summary) =>
        buildAthleteTournamentDetail(
          tournamentId: 't1',
          summary: summary,
          tournamentDoc: _tournament(),
          tournamentMatches: [_won, _final(iAmFinalist: true)],
          athleteTeamIds: {'eu', 'duo'},
          opponentNames: const {},
          kobNames: const {
            'k1': KobMatchNames(opponents: 'Bia / Carla', partner: 'Ana'),
          },
        );

    test('fala de rainha, sem XP e sem "sua dupla"', () async {
      final bundle = await _historyOf([_won, _final(iAmFinalist: true)]);
      final detail = detailOf(bundle.tournaments.single);

      expect(detail.championBadgeLabel, 'RAINHA DA PRAIA • 1º LUGAR');
      expect(detail.xpEarned, isNull);
      expect(detail.formatInfo?.name, 'Rainha da Praia');
      expect(detail.campaignTag, 'INVICTA');
      expect(detail.matches.first.opponentLabel, 'vs Bia / Carla');
      expect(detail.matches.first.partnerLabel, 'com Ana');
      expect(detail.matches.first.isWin, isTrue);
      expect(detail.matches.first.scoreDisplay, '21-12');
      expect(detail.matches.last.isFinal, isTrue);
    });
  });
}
