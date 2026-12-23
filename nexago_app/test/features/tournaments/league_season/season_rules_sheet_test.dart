import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/league_season/league_season_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_rules_diagrams.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_rules_sheet.dart';

import 'season_rank_fixtures.dart';

LeagueSeasonRules _finalOf(int spots) => LeagueSeasonRules(
  title: 'Todas as etapas contam',
  body: 'Cada etapa dá pontos.',
  finalTitle: 'As $spots primeiras vão à Grande Final',
  finalSpots: spots,
);

void main() {
  setUpAll(loadSeasonRankFonts);

  Future<void> openRules(
    WidgetTester tester,
    LeagueSeasonRules rules, {
    ValueChanged<String>? onOpenOrganizer,
    Size size = const Size(390, 844),
    double textScale = 1,
    Brightness brightness = Brightness.dark,
  }) async {
    // Uma folha já aberta no mesmo teste não pode cobrir a nova.
    await tester.pumpWidget(const SizedBox.shrink());
    await pumpSeason(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showSeasonRulesSheet(
            context,
            rules: rules,
            onOpenOrganizer: onOpenOrganizer,
          ),
          child: const Text('abrir'),
        ),
      ),
      size: size,
      textScale: textScale,
      brightness: brightness,
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
  }

  testWidgets('regra, exemplo, vagas, regulamento e organizador', (
    tester,
  ) async {
    final opened = <String>[];
    await openRules(tester, viewerRules, onOpenOrganizer: opened.add);

    expect(find.text('Como pontua'), findsOneWidget);
    expect(find.text('Valem os 4 melhores de 6'), findsOneWidget);
    expect(find.byType(SeasonRulesBar), findsNWidgets(6));
    expect(
      tester.widget<Text>(find.text('320')).style?.decoration,
      TextDecoration.lineThrough,
    );
    expect(find.text(viewerRules.exampleSum ?? ''), findsOneWidget);
    for (var place = 1; place <= 9; place++) {
      expect(find.text('$placeº'), findsOneWidget);
    }
    // Um parágrafo por bloco, selecionáveis.
    expect(find.textContaining('A dupla pontua junta'), findsOneWidget);
    expect(find.byType(SelectionArea), findsOneWidget);

    await tester.ensureVisible(find.text('Areia Viva Eventos'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Areia Viva Eventos'));
    expect(opened, ['org-1']);
  });

  testWidgets('sem Grande Final, sem exemplo e sem regulamento', (
    tester,
  ) async {
    await openRules(
      tester,
      const LeagueSeasonRules(
        title: 'Todas as etapas contam',
        body: 'Cada etapa dá pontos.',
      ),
    );
    expect(find.byType(SeasonRulesSpots), findsNothing);
    expect(find.byType(SeasonRulesBars), findsNothing);
    expect(
      find.text('O organizador ainda não publicou o regulamento completo.'),
      findsOneWidget,
    );
    expect(find.textContaining('Organiza'), findsNothing);
  });

  testWidgets('organizador sem id ou sem destino não é tocável', (
    tester,
  ) async {
    await openRules(tester, viewerRules);
    expect(find.text('Areia Viva Eventos'), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);

    await openRules(
      tester,
      const LeagueSeasonRules(
        title: 't',
        body: 'b',
        organizerName: 'Areia Viva Eventos',
      ),
      onOpenOrganizer: (_) {},
    );
    expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);
  });

  testWidgets('até 12 vagas em caixas; mais que isso, barra contínua', (
    tester,
  ) async {
    await openRules(tester, _finalOf(12));
    expect(find.text('7º'), findsOneWidget);
    expect(find.text('13º'), findsOneWidget);

    await openRules(tester, _finalOf(32));
    expect(find.text('1º'), findsOneWidget);
    expect(find.text('7º'), findsNothing);
    expect(find.text('32º'), findsOneWidget);
    expect(find.text('33º'), findsOneWidget);
  });

  for (final brightness in Brightness.values) {
    testWidgets('360×640 com letra 1.3 sem estouro (${brightness.name})', (
      tester,
    ) async {
      await openRules(
        tester,
        viewerRules,
        onOpenOrganizer: (_) {},
        size: const Size(360, 640),
        textScale: 1.3,
        brightness: brightness,
      );
      await tester.ensureVisible(find.text('Areia Viva Eventos'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('as vagas têm um rótulo só e o organizador tem alvo de 44', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await openRules(tester, viewerRules, onOpenOrganizer: (_) {});
    expect(find.semantics.byLabel('8º'), findsNothing);
    final organizer = find.bySemanticsLabel(
      'Areia Viva Eventos. Organiza a liga · Goiânia, GO',
    );
    expect(tester.getSize(organizer).height, greaterThanOrEqualTo(44));
    semantics.dispose();
  });
}
