import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_ball.dart';

void main() {
  test('cada esporte leva a sua bola', () {
    expect(DuelBallKind.of('beachVolleyball'), DuelBallKind.volleyball);
    expect(DuelBallKind.of('indoorVolleyball'), DuelBallKind.volleyball);
    expect(DuelBallKind.of('beachTennis'), DuelBallKind.tennis);
    expect(DuelBallKind.of('tennis'), DuelBallKind.tennis);
    expect(DuelBallKind.of('padel'), DuelBallKind.tennis);
    expect(DuelBallKind.of('footvolley'), DuelBallKind.football);
  });

  test('esporte desconhecido leva a bola neutra, nunca a de vôlei', () {
    expect(DuelBallKind.of('beachHandball'), DuelBallKind.neutral);
  });

  test('torneio antigo sem esporte é vôlei de praia', () {
    expect(DuelBallKind.of(''), DuelBallKind.volleyball);
  });
}
