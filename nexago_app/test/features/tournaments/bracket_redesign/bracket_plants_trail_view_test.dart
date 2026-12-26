import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_bracket_trail.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/bracket_trail/bracket_trail_view.dart';

import 'bracket_plant_simulation.dart';
import 'bracket_redesign_fixtures.dart';

/// "Minha trilha" sobre plantas reais de dupla eliminação: o que o atleta lê
/// em cada momento da campanha, sem sigla de chave.
void main() {
  setUpAll(loadBracketRedesignFonts);

  final acronym = find.textContaining(RegExp(r'\b[WL]B\d'), findRichText: true);

  Future<void> open(
    WidgetTester tester,
    PlantSimulation sim, {
    int seed = 1,
    Size size = bracketFrameSize,
    double textScale = 1,
  }) async {
    final team = {plantTeamId(seed)};
    final trail = buildBracketTrail(
      categoryMatches: sim.matches,
      athleteTeamIds: team,
    )!;
    await pumpBracketFrame(
      tester,
      Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: SingleChildScrollView(
            child: BracketTrailView(
              trail: trail,
              cardsById: sim.cardsById,
              athleteTeamIds: team,
              onOpenMatch: (_) {},
              onOpenFullBracket: ({focusMatchId}) {},
              now: () => sim.now,
            ),
          ),
        ),
      ),
      size: size,
    );
    // O ponto "ao vivo" pulsa para sempre: `pumpAndSettle` não terminaria.
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('invicto: a rede da repescagem aparece como "se perder"', (
    tester,
  ) async {
    await open(tester, simulatePlant(16, playedThrough: 12));

    expect(find.text('#13 · PRINCIPAL R2'), findsOneWidget);
    expect(find.text('Principal R1'), findsOneWidget);
    expect(find.text('Principal R2'), findsOneWidget);
    expect(find.text('Repescagem R2'), findsOneWidget);
    expect(find.textContaining('Se perder', findRichText: true), findsOneWidget);
    expect(find.text('Semifinal'), findsOneWidget);
    expect(find.text('Final'), findsOneWidget);
    expect(acronym, findsNothing);
    await saveBracketSnapshot(tester, 'de_trail_invicto');
  });

  testWidgets('na repescagem: o caminho inteiro por ela até a final', (
    tester,
  ) async {
    await open(tester, simulatePlant(16, playedThrough: 8, upsets: {1}));

    expect(find.text('#11 · REPESCAGEM R1'), findsOneWidget);
    for (final round in [1, 2, 3, 4]) {
      expect(find.text('Repescagem R$round'), findsOneWidget);
    }
    // Na repescagem não há segunda chance: nenhum ramo "se perder".
    expect(find.textContaining('Se perder', findRichText: true), findsNothing);
    expect(acronym, findsNothing);
    await saveBracketSnapshot(tester, 'de_trail_repescagem');
  });

  testWidgets('semifinal: perder leva ao 3º lugar, vencer leva à Final', (
    tester,
  ) async {
    await open(tester, simulatePlant(16, playedThrough: 26));

    expect(find.text('#27 · SEMIFINAL'), findsOneWidget);
    expect(find.text('3º lugar'), findsOneWidget);
    expect(find.textContaining('Se perder', findRichText: true), findsOneWidget);
    expect(acronym, findsNothing);
    await saveBracketSnapshot(tester, 'de_trail_semifinal');
  });

  testWidgets('eliminado na repescagem: diz onde parou, sem sigla', (
    tester,
  ) async {
    // Perdeu a estreia (#1) e depois a #11, na repescagem.
    await open(tester, simulatePlant(16, playedThrough: 12, upsets: {1, 11}));

    expect(find.text('Parou em'), findsOneWidget);
    expect(find.text('Repescagem R1'), findsWidgets);
    expect(acronym, findsNothing);
    await saveBracketSnapshot(tester, 'de_trail_eliminado');
  });

  testWidgets('tela estreita com texto ampliado: nada estoura', (tester) async {
    await open(
      tester,
      simulatePlant(25, playedThrough: 9, live: {10}),
      seed: 3,
      size: const Size(320, 568),
      textScale: 1.3,
    );
    expect(acronym, findsNothing);
    await saveBracketSnapshot(tester, 'de_trail_pequena');

    await open(
      tester,
      simulatePlant(16, playedThrough: 8, upsets: {1}),
      size: const Size(320, 568),
      textScale: 1.3,
    );
    await saveBracketSnapshot(tester, 'de_trail_pequena_repescagem');
  });
}
