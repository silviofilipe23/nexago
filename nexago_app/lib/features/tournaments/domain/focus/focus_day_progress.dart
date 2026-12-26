import '../tournament_detail_tabs_logic.dart';
import '../tournament_match.dart';
import '../tournament_match_sequence_logic.dart';
import '../tournament_match_status.dart';
import '../tournament_matches_logic.dart';
import 'focus_now_state.dart';
import 'focus_views_logic.dart';

/// O que um segmento da barra do dia conta. `played` é a partida encerrada sem
/// vencedor para o atleta (a rodada KOTC, que tem tabela e não dois lados).
enum FocusDaySegmentKind { win, loss, played, live, next, upcoming }

/// Um segmento da barra de progresso do cabeçalho: uma partida do atleta.
class FocusDaySegment {
  const FocusDaySegment(this.kind, {this.fraction});

  final FocusDaySegmentKind kind;

  /// Só no [FocusDaySegmentKind.next]: quanto do intervalo desde o jogo
  /// anterior já passou ([focusCountdownProgress]). `null` no primeiro jogo do
  /// dia, que não tem intervalo a medir.
  final double? fraction;
}

/// A barra segmentada do dia e o "3 de 4" ao lado dela.
class FocusDayProgress {
  const FocusDayProgress({required this.segments, required this.position});

  static const empty = FocusDayProgress(segments: [], position: 0);

  final List<FocusDaySegment> segments;

  /// Posição (a partir de 1) da partida atual; com o dia encerrado, o total.
  final int position;

  int get total => segments.length;
}

/// As partidas do atleta no dia, na ordem da mesa: os duelos e a rodada King of
/// the Court, que não tem lado A/B e por isso fica fora de
/// [myTournamentDayTimeline].
List<TournamentMatch> focusDayMatchesOf(
  List<TournamentMatch> matches,
  Set<String> myTeamIds,
  DateTime now, {
  bool tournamentRunningToday = false,
}) => [
  for (final m in matches)
    if (matchInvolvesAnyTeam(m, myTeamIds) &&
        matchBelongsToDay(
          m,
          now,
          tournamentRunningToday: tournamentRunningToday,
        ))
      m,
]..sort(compareMatchSequence);

/// Monta a barra a partir das partidas do DIA ([focusDayMatchesOf]).
///
/// As encerradas vêm primeiro mesmo quando a mesa inverteu a ordem: a barra
/// precisa encher da esquerda para a direita, e o "N de M" conta jogos jogados,
/// não a posição no horário. Canceladas não contam: ninguém as joga.
FocusDayProgress focusDayProgressOf(
  List<TournamentMatch> dayMatches,
  Set<String> myTeamIds,
  DateTime now,
) {
  final matches = [
    for (final m in dayMatches)
      if (!TournamentMatchStatus.isCanceled(m.status)) m,
  ];
  if (matches.isEmpty) return FocusDayProgress.empty;

  final done = [
    for (final m in matches)
      if (TournamentMatchStatus.isCompleted(m.status)) m,
  ];
  final current = pickAthleteFocusNextMatch(matches, myTeamIds);
  final segments = <FocusDaySegment>[
    for (final m in done) FocusDaySegment(_outcomeKindOf(m, myTeamIds)),
  ];

  if (current != null) {
    final onCourt =
        current.queueStatus == kQueueStatusOnCourt ||
        TournamentMatchStatus.isInProgress(current.status);
    segments.add(
      onCourt
          ? const FocusDaySegment(FocusDaySegmentKind.live)
          : FocusDaySegment(
              FocusDaySegmentKind.next,
              fraction: focusCountdownProgress(
                previousEndedAt: _lastEndOf(done),
                scheduleTime: current.scheduleTime,
                now: now,
              ),
            ),
    );
  }
  while (segments.length < matches.length) {
    segments.add(const FocusDaySegment(FocusDaySegmentKind.upcoming));
  }

  return FocusDayProgress(
    segments: segments,
    position: current == null ? done.length : done.length + 1,
  );
}

FocusDaySegmentKind _outcomeKindOf(TournamentMatch m, Set<String> myTeamIds) {
  if ((m.winnerId?.trim() ?? '').isEmpty) return FocusDaySegmentKind.played;
  return matchWonByAnyTeam(m, myTeamIds)
      ? FocusDaySegmentKind.win
      : FocusDaySegmentKind.loss;
}

DateTime? _lastEndOf(List<TournamentMatch> done) {
  DateTime? last;
  for (final m in done) {
    final ended = m.matchEndedAt;
    if (ended != null && (last == null || ended.isAfter(last))) last = ended;
  }
  return last;
}
