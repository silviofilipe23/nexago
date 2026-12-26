import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/time/nexago_event_timezone.dart';
import 'package:nexago_app/features/athlete/domain/match_history/athlete_match_history_models.dart';
import 'package:nexago_app/features/athlete/domain/match_history/public_profile_match_score.dart';
import 'package:nexago_app/features/athlete/domain/public_profile_game_summary.dart';

AthleteMatchHistoryItem _match(
  String id,
  String competition, {
  int year = 2026,
  bool won = true,
}) =>
    AthleteMatchHistoryItem(
      id: id,
      playedAt: nexagoEventDateTime(year: year, month: 6, day: 10, hour: 12),
      result: won ? AthleteMatchResult.win : AthleteMatchResult.loss,
      opponentLabel: 'Rival',
      competitionLabel: competition,
      scoreDisplay: '',
    );

void main() {
  setUpAll(initializeNexagoEventTimezone);

  group('placar em colunas', () {
    test('vários sets: conta os sets de cada lado', () {
      final score = PublicProfileMatchScore.tryParse('21-18, 17-21, 15-12')!;
      expect(score.sets, [
        (mine: 21, theirs: 18),
        (mine: 17, theirs: 21),
        (mine: 15, theirs: 12),
      ]);
      expect((score.mine, score.theirs), (2, 1));
    });

    test('set único: os pontos são o placar, sem colunas', () {
      final score = PublicProfileMatchScore.tryParse('6–3')!;
      expect(score.sets, isEmpty);
      expect((score.mine, score.theirs), (6, 3));
    });

    test('texto que não é placar fica de fora', () {
      for (final text in ['', '—', 'W.O.', '21-18, W.O.']) {
        expect(PublicProfileMatchScore.tryParse(text), isNull, reason: text);
      }
    });
  });

  test('junta só as partidas vizinhas da mesma competição', () {
    final groups = groupMatchesByCompetition([
      _match('1', 'Open'),
      _match('2', ' Open '),
      _match('3', 'Copa'),
      _match('4', 'Open'),
    ]);
    expect(
      [for (final g in groups) (g.title, g.matches.map((m) => m.id).join())],
      [('Open', '12'), ('Copa', '3'), ('Open', '4')],
    );
    expect(groupMatchesByCompetition(const []), isEmpty);
  });

  test('a temporada conta só os jogos do ano', () {
    final history = AthleteMatchHistoryBundle(
      matches: [
        _match('1', 'Open'),
        _match('2', 'Open', won: false),
        _match('3', 'Open', year: 2025),
      ],
      tournaments: const [],
      seasonSummary: const AthleteSeasonSummary(
        year: 2026,
        winRatePercent: 0,
        wins: 0,
        losses: 0,
      ),
    );
    final season = summarizePublicProfileSeason(history, 2026);
    expect((season.matches, season.wins, season.winRatePercent), (2, 1, 50));
    expect(summarizePublicProfileSeason(history, 2024).winRatePercent, isNull);
    expect(summarizePublicProfileSeason(null, 2026).winRatePercent, isNull);
  });
}
