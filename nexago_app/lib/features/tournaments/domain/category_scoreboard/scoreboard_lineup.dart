/// Quem está no palco e qual é o próximo jogo do atleta.
library;

import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/scoreboard_game.dart';

/// Categoria lançada inteira no mesmo horário não vira uma página por jogo.
const _maxUpcomingPages = 6;

class ScoreboardLineup {
  const ScoreboardLineup._({
    required this.games,
    required this.canceled,
    required this.live,
    required this.onStage,
    required this.myNext,
    required this.pinned,
  });

  /// [all] em ordem de jogo e nunca vazia.
  factory ScoreboardLineup.of(List<ScoreboardGame> all, {String? pinnedId}) {
    final games = [
      for (final game in all)
        if (game.state != ScoreboardMatchState.canceled) game,
    ];
    final canceled = [
      for (final game in all)
        if (game.state == ScoreboardMatchState.canceled) game,
    ];
    final live = games.where((g) => g.isLive).toList();
    final myNext = games.where((g) => g.isMine && g.isToPlay).firstOrNull;
    // Categoria inteira cancelada: o palco nunca fica vazio.
    final onStage = live.isNotEmpty
        ? live
        : _nextUp(games.isEmpty ? canceled : games, myNext);
    return ScoreboardLineup._(
      games: games,
      canceled: canceled,
      live: live,
      onStage: onStage,
      myNext: myNext,
      pinned: all
          .where((g) => g.id == pinnedId && !onStage.contains(g))
          .firstOrNull,
    );
  }

  /// Todas menos as canceladas, em ordem de jogo.
  final List<ScoreboardGame> games;
  final List<ScoreboardGame> canceled;
  final List<ScoreboardGame> live;

  /// O "agora": os jogos ao vivo ou, sem nenhum, o próximo a entrar.
  final List<ScoreboardGame> onStage;

  /// O próximo jogo do atleta, esteja ou não no palco.
  final ScoreboardGame? myNext;

  /// Posto no palco pela lista.
  final ScoreboardGame? pinned;

  List<ScoreboardGame> get pages => [...onStage, ?pinned];

  /// O próximo jogo do atleta quando ele não é o "agora". A partida fixada
  /// não conta: pôr o próprio jogo no palco não pode mexer na folha que a
  /// pessoa está segurando.
  ScoreboardGame? get myNextInSheet => onStage.contains(myNext) ? null : myNext;

  /// Os outros jogos que o atleta ainda tem hoje, quando o próximo é o palco.
  List<ScoreboardGame> myOthersToday(String todayKey) {
    if (myNext == null || myNextInSheet != null) return const [];
    return [
      for (final game in games)
        if (game.isMine &&
            game.isToPlay &&
            game != myNext &&
            game.dayKey == todayKey)
          game,
    ];
  }
}

/// Sem nada ao vivo: os chamados para a quadra ou, sem nenhum, o próximo do
/// atleta (senão o primeiro por horário) com os do mesmo horário.
List<ScoreboardGame> _nextUp(
  List<ScoreboardGame> games,
  ScoreboardGame? myNext,
) {
  final called = games
      .where((g) => g.isScheduled && g.match.isOnCourt)
      .toList();
  if (called.isNotEmpty) return called;

  final first =
      myNext ??
      games.where((g) => g.isScheduled).firstOrNull ??
      games.where((g) => g.isToPlay).firstOrNull ??
      games.last;
  final time = first.match.scheduleTime;
  // Sem horário não há "mesmo horário": senão a categoria inteira por agendar
  // viraria página do palco.
  if (!first.isToPlay || time == null) return [first];
  final together = games.where(
    (g) =>
        g != first &&
        g.isScheduled &&
        (g.match.scheduleTime?.isAtSameMomentAs(time) ?? false),
  );
  return [first, ...together.take(_maxUpcomingPages - 1)];
}
