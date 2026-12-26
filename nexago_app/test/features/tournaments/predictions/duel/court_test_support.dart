import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/predictions/duel/prediction_duel_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/predictions_duel/duel_court.dart';

import '../ranking/ranking_test_support.dart';

/// Apoio dos testes da quadra do Duelo: jogos montados à mão (nomes fictícios)
/// e a quadra num espaço de tamanho conhecido.

const Size kCourtPhone = Size(390, 452);

PredictionDuelTeam courtTeam(
  List<String> names, {
  String? teamName,
  String points = '',
  String sets = '',
  String? photoUrl,
}) {
  final name = teamName ?? names.join(' e ');
  return PredictionDuelTeam(
    teamId: name,
    name: name,
    athletes: names.isEmpty
        ? [PredictionDuelAthlete(label: '', initials: name[0])]
        : [
            for (final athlete in names)
              PredictionDuelAthlete(
                label: athlete,
                initials: athlete[0],
                photoUrl: photoUrl,
              ),
          ],
    points: points,
    setsLabel: sets,
    semanticLabel: 'Palpitar em $name',
  );
}

PredictionDuelGame courtGame({
  String matchId = 'm1',
  PredictionDuelTeam? a,
  PredictionDuelTeam? b,
  PredictionDuelSide? pick,
  bool isLive = false,
  bool isFinal = false,
}) {
  final sideA = a ?? courtTeam(['Lu', 'Pri']);
  final sideB = b ?? courtTeam(['Nina', 'Carol']);
  return PredictionDuelGame(
    matchId: matchId,
    phaseLabel: 'Semifinal, Feminino Iniciante',
    whereLabel: 'Quadra 2, previsto 15:40',
    sideA: sideA,
    sideB: sideB,
    pick: pick,
    isLive: isLive,
    isFinal: isFinal,
    points: isFinal ? 4 : 1,
    semanticLabel: 'Semifinal, ${sideA.name} contra ${sideB.name}',
  );
}

PredictionDuelGame liveCourtGame({
  PredictionDuelSide? pick,
  List<String> a = const ['Hugo', 'Alê'],
  List<String> b = const ['Maximiliano', 'Wellington'],
  bool isFinal = false,
}) => courtGame(
  a: courtTeam(a, points: '14', sets: '1 set'),
  b: courtTeam(b, points: '11', sets: '0 sets'),
  pick: pick,
  isLive: true,
  isFinal: isFinal,
);

/// Uma quadra que guarda o palpite, como a tela de verdade.
class CourtHarness extends StatefulWidget {
  const CourtHarness({
    super.key,
    required this.game,
    this.sport = 'beachVolleyball',
    this.showHint = false,
    this.onPick,
  });

  final PredictionDuelGame game;
  final String sport;
  final bool showHint;
  final ValueChanged<PredictionDuelSide>? onPick;

  @override
  State<CourtHarness> createState() => _CourtHarnessState();
}

class _CourtHarnessState extends State<CourtHarness> {
  late PredictionDuelSide? _pick = widget.game.pick;

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    return DuelCourt(
      sport: widget.sport,
      showHint: widget.showHint,
      game: courtGame(
        matchId: game.matchId,
        a: game.sideA,
        b: game.sideB,
        pick: _pick,
        isLive: game.isLive,
        isFinal: game.isFinal,
      ),
      onPick: (side) {
        widget.onPick?.call(side);
        setState(() => _pick = side);
      },
    );
  }
}

/// Monta [court] no alto da tela, com [size].
Future<void> pumpCourt(
  WidgetTester tester,
  Widget court, {
  Size size = kCourtPhone,
  double textScale = 1,
  bool disableAnimations = false,
}) => pumpRanking(
  tester,
  Align(
    alignment: Alignment.topCenter,
    child: SizedBox.fromSize(size: size, child: court),
  ),
  size: Size(size.width, 844),
  textScale: textScale,
  disableAnimations: disableAnimations,
);
