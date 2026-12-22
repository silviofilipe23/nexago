import 'dart:math' as math;

import 'ladder.dart';
import 'ladder_calendar.dart';

/// Liga em escada: cada rodada do ranking é uma etapa da liga.
enum LadderStageState { done, current, upcoming }

class LadderStage {
  const LadderStage({
    required this.round,
    required this.window,
    required this.state,
  });

  final int round;
  final LadderRoundWindow window;
  final LadderStageState state;
}

/// Mesma conta do espelho do servidor (`ladder-league.ts`): sem fim definido,
/// mostra a rodada atual e a próxima; encerrada, só as que aconteceram.
List<LadderStage> ladderStages(Ladder ladder) {
  final over = ladder.status == LadderStatus.closed ||
      ladder.status == LadderStatus.cancelled;
  final total = over
      ? ladder.currentRound
      : math.max(
          ladder.finalRound ?? ladder.currentRound + 1,
          ladder.currentRound,
        );
  final stages = <LadderStage>[];
  for (var round = 1; round <= total; round++) {
    final window = ladderStageWindow(
      ladder.firstRoundStartsOn,
      ladder.roundDurationDays,
      round,
    );
    if (window == null) return const [];
    final past = round < ladder.currentRound ||
        (round == ladder.currentRound && !ladder.isRunning);
    stages.add(LadderStage(
      round: round,
      window: window,
      state: past
          ? LadderStageState.done
          : round == ladder.currentRound
              ? LadderStageState.current
              : LadderStageState.upcoming,
    ));
  }
  return List.unmodifiable(stages);
}

String ladderStageStateLabel(LadderStageState state) => switch (state) {
      LadderStageState.done => 'Concluída',
      LadderStageState.current => 'Em andamento',
      LadderStageState.upcoming => 'Programada',
    };
