import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/sports/scoring_profile.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/duel/prediction_duel_clock.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/duel/prediction_duel_score.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/duel/prediction_duel_view.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_live_score.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_set.dart';

import 'duel_domain_fixtures.dart';

const _games = SetsGamesProfile(
  bestOf: 3,
  gamesPerSet: 6,
  winByGames: 2,
  tiebreakAtGames: 6,
  tiebreakTo: 7,
  noAd: true,
  decidingSet: DecidingSet.superTiebreak,
  superTiebreakTo: 10,
);

TournamentMatch _live({
  List<TournamentMatchSet> sets = const [],
  MatchLiveScore? liveScore,
  int bestOf = 3,
  ScoringProfile? profile,
  ({int a, int b}) currentGame = (a: 0, b: 0),
}) => TournamentMatch(
  id: 'm',
  tournamentId: 't1',
  categoryId: 'c',
  round: 1,
  matchType: 'group',
  poolId: '',
  teamAId: 'a',
  teamBId: 'b',
  status: kDuelLive,
  resultA: '',
  resultB: '',
  isGroupMatch: true,
  matchNumber: 1,
  sets: sets,
  liveScore: liveScore,
  bestOf: bestOf,
  scoringProfile: profile,
  currentGame: currentGame,
);

void main() {
  test('placar agregado: os sets vêm dele', () {
    final score = duelScoreOf(
      _live(
        liveScore: const MatchLiveScore(
          setsA: 0,
          setsB: 1,
          currentGamesA: 9,
          currentGamesB: 4,
        ),
      ),
    );

    expect(score.sets, (a: 0, b: 1));
    expect(score.points, (a: 9, b: 4));
    expect(score.setNumber, 2);
    expect(score.leadOf(PredictionDuelSide.a), PredictionDuelLead.behind);
    expect(score.leadOf(PredictionDuelSide.b), PredictionDuelLead.ahead);
  });

  test('começou sem ponto: 0 a 0 no 1º set', () {
    final score = duelScoreOf(_live());

    expect((score.points, score.setNumber), ((a: 0, b: 0), 1));
    expect(score.leadOf(PredictionDuelSide.a), PredictionDuelLead.level);
  });

  test('entre sets, o próximo ainda está 0 a 0', () {
    final score = duelScoreOf(
      _live(sets: const [TournamentMatchSet(a: 21, b: 10)]),
    );

    expect((score.sets, score.points), ((a: 1, b: 0), (a: 0, b: 0)));
    expect(score.setNumber, 2);
  });

  test('decidido mas não encerrado: fica o último set jogado', () {
    final score = duelScoreOf(
      _live(bestOf: 1, sets: const [TournamentMatchSet(a: 21, b: 10)]),
    );

    expect((score.points, score.setNumber), ((a: 21, b: 10), 1));
  });

  group('esporte de games', () {
    test('mostra os games do set, e 5 a 3 não é set vencido', () {
      final score = duelScoreOf(
        _live(
          profile: _games,
          currentGame: (a: 3, b: 0),
          sets: const [
            TournamentMatchSet(a: 6, b: 2),
            TournamentMatchSet(a: 3, b: 5),
          ],
        ),
      );

      expect((score.sets, score.points), ((a: 1, b: 0), (a: 3, b: 5)));
      expect(score.setNumber, 2);
    });

    test('no super tie-break, os pontos são os do game', () {
      final score = duelScoreOf(
        _live(
          profile: _games,
          currentGame: (a: 8, b: 6),
          sets: const [
            TournamentMatchSet(a: 6, b: 2),
            TournamentMatchSet(a: 3, b: 6),
            TournamentMatchSet(a: 0, b: 0),
          ],
        ),
      );

      expect((score.sets, score.points), ((a: 1, b: 1), (a: 8, b: 6)));
      expect(score.leadOf(PredictionDuelSide.a), PredictionDuelLead.ahead);
    });
  });

  test('o horário sai no fuso do evento, em qualquer aparelho', () {
    // 18:40 em UTC é 15:40 em São Paulo.
    final instant = DateTime.utc(2027, 3, 13, 18, 40);
    final match = duelCard('m', time: '15:40').match;

    expect(match.scheduleTime, instant);
    expect(PredictionDuelClock.minuteOf(match), DateTime(2027, 3, 13, 15, 40));
    expect(const PredictionDuelClock(showsDay: false).labelOf(match), '15:40');
  });
}
