import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/league_season/league_season_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_rank_header.dart';

import 'season_rank_fixtures.dart';

void main() {
  setUpAll(loadSeasonRankFonts);

  late List<String> picked;
  late List<bool> modes;
  setUp(() {
    picked = [];
    modes = [];
  });

  Future<void> pumpHeader(
    WidgetTester tester, {
    List<LeagueSeasonCategory>? categories,
    String? selectedId = 'fi',
    VoidCallback? onOpenRules,
  }) {
    final list = categories ?? allCategories;
    var selected = selectedId;
    var athletes = false;
    return pumpSeason(
      tester,
      StatefulBuilder(
        builder: (_, setState) => Column(
          children: [
            SeasonRankHeader(
              categories: list,
              selected: list.where((c) => c.id == selected).firstOrNull,
              showsAthletes: athletes,
              onCollapse: () {},
              onOpenRules: onOpenRules ?? () {},
              onSelectCategory: (id) => setState(() {
                picked.add(id);
                selected = id;
              }),
              onSelectMode: (value) => setState(() {
                modes.add(value);
                athletes = value;
              }),
            ),
          ],
        ),
      ),
    );
  }

  testWidgets('título, nota e a categoria de quem olha com o ícone', (
    tester,
  ) async {
    var rules = 0;
    await pumpHeader(tester, onOpenRules: () => rules++);
    expect(find.text('Ranking'), findsOneWidget);
    expect(
      find.text('Após 5 de 6 etapas.\nBarra vazada: descartada.'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.person_outline_rounded), findsOneWidget);
    await tester.tap(find.text('Como pontua'));
    expect(rules, 1);
  });

  testWidgets('a categoria marcada vai para o centro', (tester) async {
    await pumpHeader(tester);
    await tester.tap(find.text('Masculino Open'));
    await tester.pumpAndSettle();
    expect(picked, ['mo']);
    expect(tester.getCenter(find.text('Masculino Open')).dx, closeTo(195, 1));
  });

  testWidgets('abre já com a marcada à vista', (tester) async {
    await pumpHeader(tester, selectedId: 'fo');
    expect(tester.getCenter(find.text('Feminino Open')).dx, closeTo(195, 60));
  });

  testWidgets('liga que não descarta resultado não fala em barra vazada', (
    tester,
  ) async {
    await pumpHeader(
      tester,
      categories: const [
        LeagueSeasonCategory(
          id: 'fi',
          name: 'Quarteto',
          progressNote: 'Após 2 de 3 etapas.',
          teams: LeagueSeasonBoard(),
          athletes: LeagueSeasonBoard(),
        ),
      ],
    );
    expect(find.text('Após 2 de 3 etapas.'), findsOneWidget);
    expect(find.textContaining('Barra vazada'), findsNothing);
  });

  testWidgets('o seletor usa o rótulo da categoria', (tester) async {
    await pumpHeader(
      tester,
      categories: const [
        LeagueSeasonCategory(
          id: 'fi',
          name: 'Quarteto',
          progressNote: '',
          barsNote: 'Barra vazada: descartada.',
          teamsLabel: 'Equipes',
          teams: LeagueSeasonBoard(),
          athletes: LeagueSeasonBoard(),
        ),
      ],
    );
    expect(find.text('Barra vazada: descartada.'), findsOneWidget);
    await tester.tap(find.text('Atletas'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Equipes'));
    expect(modes, [true, false]);
  });

  testWidgets('seleção chega ao leitor de tela', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpHeader(tester);
    for (final (label, selected) in [
      ('Feminino Intermediário, sua categoria', true),
      ('Masculino Open', false),
      ('Ver por duplas', true),
      ('Ver por atletas', false),
    ]) {
      expect(
        tester.getSemantics(find.bySemanticsLabel(label)),
        isSemantics(isButton: true, isSelected: selected),
        reason: label,
      );
    }
    semantics.dispose();
  });

  testWidgets('sem categoria, só o título', (tester) async {
    await pumpHeader(tester, categories: const [], selectedId: null);
    expect(find.text('Ranking'), findsOneWidget);
    expect(find.text('Atletas'), findsNothing);
    expect(find.textContaining('Barra vazada'), findsNothing);
  });
}
