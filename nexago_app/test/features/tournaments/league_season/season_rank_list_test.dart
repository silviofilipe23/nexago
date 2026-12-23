import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/core/theme/app_theme_colors.dart';
import 'package:nexago_app/features/tournaments/domain/league_season/league_season_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_rank_bars.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_rank_list.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_rank_pinned_sliver.dart';

import 'season_rank_fixtures.dart';

const _listHeight = 500.0;
const _you = 'Bia Rezende (você)';

void main() {
  setUpAll(loadSeasonRankFonts);

  late ScrollController scroll;
  late List<String> profiles;
  late List<int> stages;

  setUp(() {
    scroll = ScrollController();
    profiles = [];
    stages = [];
  });
  tearDown(() => scroll.dispose());

  Future<void> pumpList(
    WidgetTester tester,
    LeagueSeasonBoard board, {
    double height = _listHeight,
    bool disableAnimations = false,
  }) {
    String? open;
    return pumpSeason(
      tester,
      Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          height: height,
          child: StatefulBuilder(
            builder: (_, setState) => SeasonRankList(
              board: board,
              controller: scroll,
              openRowId: open,
              onToggleRow: (row) =>
                  setState(() => open = open == row.id ? null : row.id),
              onOpenProfile: (row) => profiles.add(row.id),
              onOpenStage: stages.add,
            ),
          ),
        ),
      ),
      disableAnimations: disableAnimations,
    );
  }

  double bottomOf(WidgetTester tester, String text) =>
      tester.getBottomLeft(find.text(text)).dy;

  testWidgets('a marca de corte fica entre a 8ª e a 9ª', (tester) async {
    await pumpList(tester, femTeamsBoard(hasViewer: false));
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.pumpAndSettle();
    final cut = tester.getCenter(find.text('Até aqui, Grande Final')).dy;
    expect(tester.getCenter(find.text('Teca Ramos')).dy, lessThan(cut));
    expect(tester.getCenter(find.text('Bia Rezende')).dy, greaterThan(cut));
  });

  testWidgets('fora do corte a colocação apaga, menos a de quem olha', (
    tester,
  ) async {
    await pumpList(tester, femTeamsBoard(), height: 844);
    final colors = AppThemeColors(AppTheme.dark.colorScheme);
    Color? rank(String label) =>
        tester.widget<Text>(find.text(label)).style?.color;
    expect(rank('8º'), colors.onSurface);
    expect(rank('9º'), colors.onSurface);
    expect(rank('10º'), colors.onSurfaceMuted);
  });

  testWidgets('a linha de quem olha prende embaixo, solta e prende no topo', (
    tester,
  ) async {
    await pumpList(tester, femTeamsBoard());
    expect(find.text(_you).hitTestable(), findsOneWidget);
    expect(bottomOf(tester, 'Lara Couto'), closeTo(_listHeight - 10, 1));

    // Solta: anda junto com a lista.
    scroll.jumpTo(150);
    await tester.pump();
    final loose = bottomOf(tester, 'Lara Couto');
    expect(loose, lessThan(_listHeight - 10));
    scroll.jumpTo(180);
    await tester.pump();
    expect(bottomOf(tester, 'Lara Couto'), closeTo(loose - 30, 0.1));
  });

  testWidgets('presa ao topo quando já passou', (tester) async {
    await pumpList(tester, femAthletesBoard());
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(find.text(_you).hitTestable(), findsOneWidget);
    expect(tester.getTopLeft(find.text(_you)).dy, closeTo(10, 1));
  });

  testWidgets('presa, ainda recebe o toque e abre inteira na tela', (
    tester,
  ) async {
    await pumpList(tester, femAthletesBoard());
    await tester.tap(find.text(_you));
    await tester.pumpAndSettle();
    expect(find.text('Perfil de Bia').hitTestable(), findsOneWidget);
    expect(bottomOf(tester, 'Perfil de Bia'), lessThan(_listHeight));
    expect(tester.getTopLeft(find.text(_you)).dy, greaterThan(0));
  });

  testWidgets('presa, também rola a lista', (tester) async {
    await pumpList(tester, femTeamsBoard());
    await tester.drag(find.text(_you), const Offset(0, -100));
    await tester.pumpAndSettle();
    expect(scroll.offset, greaterThan(0));
  });

  testWidgets('abrir mostra campanha, resumo e perfil; tocar fecha', (
    tester,
  ) async {
    await pumpList(tester, femTeamsBoard());
    await tester.tap(find.text('Marina Prado'));
    await tester.pumpAndSettle();

    expect(
      find.text('Fez 2.220 pts. Descartou 320 da Etapa 4.'),
      findsOneWidget,
    );
    expect(
      tester.widget<Text>(find.text('320')).style?.decoration,
      TextDecoration.lineThrough,
    );
    expect(
      tester.widget<Text>(find.text('400')).style?.decoration,
      isNot(TextDecoration.lineThrough),
    );
    await tester.tap(find.text('aberta'));
    await tester.tap(find.text('Perfil da dupla'));
    expect(stages, [5]);
    expect(profiles, ['fi-1']);

    await tester.tap(find.text('Marina Prado'));
    await tester.pumpAndSettle();
    expect(find.text('Perfil da dupla'), findsNothing);
  });

  testWidgets('a linha aberta sobe acima da linha presa', (tester) async {
    await pumpList(tester, femTeamsBoard());
    await tester.tap(find.text('Nina Araújo'));
    await tester.pumpAndSettle();
    expect(find.text('Perfil da dupla').hitTestable(), findsOneWidget);
    expect(
      bottomOf(tester, 'Perfil da dupla'),
      lessThan(tester.getTopLeft(find.text(_you)).dy),
    );
  });

  testWidgets('sem espaço para as duas, a linha presa cede à aberta', (
    tester,
  ) async {
    await pumpList(
      tester,
      femTeamsBoard(),
      height: 260,
      disableAnimations: true,
    );
    await tester.tap(find.text('Carol Dias'));
    await tester.pumpAndSettle();
    expect(find.text('Perfil da dupla').hitTestable(), findsOneWidget);
    expect(find.text('Carol Dias').hitTestable(), findsOneWidget);
    expect(find.text(_you).hitTestable(), findsNothing);

    await tester.tap(find.text('Carol Dias'));
    await tester.pumpAndSettle();
    expect(find.text(_you).hitTestable(), findsOneWidget);
  });

  testWidgets('nome longo quebra em vez de cortar', (tester) async {
    const long = 'Maria Carolina Albuquerque de Vasconcelos Montenegro';
    final base = femTeamsBoard().rows.first;
    await pumpList(
      tester,
      LeagueSeasonBoard(
        rows: [
          LeagueSeasonRow(
            id: 'x',
            rankLabel: '1º',
            nameLines: const [long, 'Lu'],
            pointsLabel: '1.900',
            bars: base.bars,
            campaign: base.campaign,
            summary: '',
            profileKind: LeagueSeasonProfileKind.team,
            profileLabel: 'Perfil da dupla',
            semanticLabel: long,
          ),
        ],
      ),
    );
    expect(tester.getSize(find.text(long)).height, greaterThan(18));
    expect(tester.takeException(), isNull);
  });

  testWidgets('temporada de 14 etapas cabe na linha e na campanha', (
    tester,
  ) async {
    final base = femTeamsBoard().rows.first;
    await pumpList(
      tester,
      LeagueSeasonBoard(
        rows: [
          LeagueSeasonRow(
            id: 'x',
            rankLabel: '1º',
            nameLines: const ['Marina Prado', 'Jú Sampaio'],
            pointsLabel: '1.900',
            bars: List.filled(14, base.bars.first),
            campaign: List.filled(14, base.campaign.first),
            summary: '',
            profileKind: LeagueSeasonProfileKind.team,
            profileLabel: 'Perfil da dupla',
            semanticLabel: 'Marina',
          ),
        ],
      ),
    );
    expect(tester.getSize(find.byType(SeasonRankBars)).width, lessThan(80));
    await tester.tap(find.text('Marina Prado'));
    await tester.pumpAndSettle();
    expect(find.text('ago'), findsNWidgets(14));
    expect(tester.takeException(), isNull);
  });

  testWidgets('barras: cheia, vazada e traço', (tester) async {
    await pumpList(tester, femTeamsBoard());
    final bars = find.byType(SeasonRankBar);
    // Marina: 500, 400, 500, 320 descartada, 500, por jogar.
    expect(tester.getSize(bars.at(0)).height, 28);
    expect(tester.getSize(bars.at(3)).height, closeTo(17.9, 0.1));
    expect(tester.getSize(bars.at(5)).height, 3);
    BoxDecoration decoration(int index) =>
        tester
                .widget<Container>(
                  find.descendant(
                    of: bars.at(index),
                    matching: find.byType(Container),
                  ),
                )
                .decoration!
            as BoxDecoration;
    expect(decoration(0).color, isNotNull);
    expect(decoration(3).color, isNull);
    expect(decoration(3).border, isNotNull);
  });

  testWidgets('lista vazia mostra a mensagem', (tester) async {
    await pumpList(tester, const LeagueSeasonBoard(emptyMessage: emptyMessage));
    expect(find.text(emptyMessage), findsOneWidget);
    expect(find.byType(SeasonRankScrollView), findsNothing);
  });

  testWidgets('a linha diz ao leitor de tela se está aberta', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpList(tester, femTeamsBoard());
    final row = find.bySemanticsLabel(
      '1º, Marina Prado e Jú Sampaio, 1.900 pts',
    );
    expect(
      tester.getSemantics(row),
      isSemantics(
        isButton: true,
        hasExpandedState: true,
        isExpanded: false,
        hasTapAction: true,
      ),
    );
    expect(tester.getSize(row).height, greaterThanOrEqualTo(44));
    semantics.dispose();
  });
}
