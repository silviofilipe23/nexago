import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/athlete/domain/athlete_home_followed_match_line.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_card_row.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_set.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_match_status.dart';

TournamentMatch _match({
  String status = TournamentMatchStatus.scheduled,
  String? court,
  DateTime? scheduleTime,
  List<TournamentMatchSet> sets = const [],
  int? currentSetIndex,
}) {
  return TournamentMatch(
    id: 'm1',
    tournamentId: 't1',
    categoryId: 'c1',
    round: 1,
    matchType: 'knockout',
    poolId: '',
    teamAId: 'a',
    teamBId: 'b',
    status: status,
    resultA: '',
    resultB: '',
    isGroupMatch: false,
    matchNumber: 1,
    courtName: court,
    scheduleTime: scheduleTime,
    sets: sets,
    currentSetIndex: currentSetIndex,
  );
}

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  final now = DateTime.utc(2026, 12, 18, 15);

  test('ao vivo: "AO VIVO", quadra e o set em andamento', () {
    final match = _match(
      status: TournamentMatchStatus.inProgress,
      court: '1',
      sets: const [
        TournamentMatchSet(a: 21, b: 15),
        TournamentMatchSet(a: 18, b: 15),
      ],
      currentSetIndex: 1,
    );

    expect(
      followedMatchStatusLine(match, TournamentMatchRowState.live, now: now),
      'AO VIVO · Quadra 1 · 2º set',
    );
  });

  test('ao vivo sem quadra nem placar: só "AO VIVO"', () {
    final match = _match(status: TournamentMatchStatus.inProgress);

    expect(
      followedMatchStatusLine(match, TournamentMatchRowState.live, now: now),
      'AO VIVO',
    );
  });

  test('agendada para hoje: "Hoje HH:mm · Quadra"', () {
    final match = _match(court: 'Quadra 3', scheduleTime: now);

    final line = followedMatchStatusLine(
      match,
      TournamentMatchRowState.scheduled,
      now: now,
    );

    expect(line, matches(RegExp(r'^Hoje \d{2}:\d{2} · Quadra 3$')));
  });

  test('agendada para outro dia leva a data, sem "Hoje"', () {
    final match = _match(
      court: '2',
      scheduleTime: now.add(const Duration(days: 3)),
    );

    final line = followedMatchStatusLine(
      match,
      TournamentMatchRowState.scheduled,
      now: now,
    );

    expect(line, matches(RegExp(r'^\d{2}/\d{2} · \d{2}:\d{2} · Quadra 2$')));
  });

  test('sem horário: "Horário a definir"', () {
    final match = _match(court: '4');

    expect(
      followedMatchStatusLine(match, TournamentMatchRowState.tbd, now: now),
      'Horário a definir · Quadra 4',
    );
  });
}
