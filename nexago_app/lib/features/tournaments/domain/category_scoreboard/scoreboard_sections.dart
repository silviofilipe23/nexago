/// Os grupos da lista: em quadra, a seguir, encerrados, a definir e
/// cancelados, separados por dia.
library;

import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_filters.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_game.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_lineup.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_rows.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_words.dart';

const _noDay = 'none';

/// Jogos do mesmo estado e do mesmo dia; [moment] é nulo sem data.
typedef _DayGames = ({
  String? dayKey,
  DateTime? moment,
  List<ScoreboardGame> games,
});

class ScoreboardSectionsBuilder {
  const ScoreboardSectionsBuilder({
    required this.lineup,
    required this.filter,
    required this.todayKey,
    required this.followedMatchIds,
  });

  final ScoreboardLineup lineup;
  final ScoreboardFilter filter;
  final String todayKey;
  final Set<String> followedMatchIds;

  List<ScoreboardSection> build() {
    final done = _byDay(
      _inState(ScoreboardMatchState.done)..sort(_mostRecentFirst),
    );
    final hasManyDoneDays =
        {
          for (final game in lineup.games)
            if (game.isDone) game.dayKey,
        }.length >
        1;
    return [
      // Com "Tudo", o que está em quadra já é o palco.
      if (!filter.isAll)
        ..._flat(
          'live',
          'Em quadra agora',
          _inState(ScoreboardMatchState.live),
        ),
      for (final day in _byDay(_inState(ScoreboardMatchState.scheduled)))
        _toPlay('scheduled', 'A seguir', _scheduledSubtitle(day), day),
      for (final day in done)
        _section(
          id: _idOf('done', day),
          title: hasManyDoneDays ? _doneTitle(day) : 'Encerrados',
          subtitle: hasManyDoneDays ? _dateOf(day) : 'mais recente primeiro',
          games: day.games,
        ),
      for (final day in _byDay(_inState(ScoreboardMatchState.pending)))
        _toPlay('pending', 'A definir', _longDayOf(day), day),
      ..._flat('canceled', 'Cancelados', [
        for (final game in lineup.canceled)
          if (filter.accepts(game)) game,
      ]),
    ];
  }

  /// Sempre uma lista nova, em ordem de jogo e sem o do bloco laranja.
  List<ScoreboardGame> _inState(ScoreboardMatchState state) => [
    for (final game in lineup.games)
      if (game.state == state &&
          game != lineup.myNextInSheet &&
          filter.accepts(game))
        game,
  ];

  List<ScoreboardSection> _flat(
    String id,
    String title,
    List<ScoreboardGame> games,
  ) => [
    if (games.isNotEmpty)
      _section(id: id, title: title, subtitle: '', games: games),
  ];

  /// "A seguir" e "A definir": o número conta também o jogo que está no bloco
  /// laranja, porque é do mesmo grupo e do mesmo dia.
  ScoreboardSection _toPlay(
    String state,
    String title,
    String subtitle,
    _DayGames day,
  ) {
    final mine = lineup.myNextInSheet;
    final countsMine =
        mine != null &&
        mine.state == day.games.first.state &&
        mine.dayKey == day.dayKey &&
        filter.accepts(mine);
    return _section(
      id: _idOf(state, day),
      title: title,
      subtitle: subtitle,
      games: day.games,
      extraCount: countsMine ? 1 : 0,
    );
  }

  ScoreboardSection _section({
    required String id,
    required String title,
    required String subtitle,
    required List<ScoreboardGame> games,
    int extraCount = 0,
  }) => ScoreboardSection(
    id: id,
    title: title,
    subtitle: subtitle,
    count: games.length + extraCount,
    rows: [
      for (final game in games)
        buildScoreboardRow(
          game,
          todayKey: todayKey,
          followedMatchIds: followedMatchIds,
        ),
    ],
  );

  String _scheduledSubtitle(_DayGames day) {
    if (day.moment == null) return 'sem horário definido';
    return day.dayKey == todayKey
        ? 'horário previsto'
        : 'horário previsto, ${_longDayOf(day)}';
  }

  String _doneTitle(_DayGames day) {
    final moment = day.moment;
    if (moment == null) return 'Encerrados';
    return day.dayKey == todayKey
        ? 'Encerrados hoje'
        : 'Encerrados ${scoreboardOnDay(moment)}';
  }
}

String _idOf(String state, _DayGames day) => '$state:${day.dayKey ?? _noDay}';

String _longDayOf(_DayGames day) => switch (day.moment) {
  final moment? => scoreboardLongDay(moment),
  null => '',
};

String _dateOf(_DayGames day) => switch (day.moment) {
  final moment? => scoreboardDate(moment),
  null => 'sem data',
};

/// Separa por dia na ordem em que os dias aparecem; sem data vai por último.
List<_DayGames> _byDay(List<ScoreboardGame> games) {
  final byDay = <String?, List<ScoreboardGame>>{};
  for (final game in games) {
    byDay.putIfAbsent(game.dayKey, () => []).add(game);
  }
  final days = [
    for (final MapEntry(:key, :value) in byDay.entries)
      (dayKey: key, moment: value.first.moment, games: value),
  ];
  return [
    ...days.where((d) => d.dayKey != null),
    ...days.where((d) => d.dayKey == null),
  ];
}

/// Pela hora em que acabou, não pela prevista: jogo atrasado é recente.
int _mostRecentFirst(ScoreboardGame a, ScoreboardGame b) {
  final aTime = a.moment;
  final bTime = b.moment;
  if (aTime != null && bTime != null) {
    final byTime = bTime.compareTo(aTime);
    if (byTime != 0) return byTime;
  } else if (aTime != null || bTime != null) {
    return aTime == null ? 1 : -1;
  }
  return b.match.matchNumber.compareTo(a.match.matchNumber);
}
