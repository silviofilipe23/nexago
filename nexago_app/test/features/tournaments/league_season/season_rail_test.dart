import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/features/tournaments/domain/league_season/league_season_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_rail.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_rail_disc.dart';

import 'season_stage_fixtures.dart';

void main() {
  setUpAll(loadSeasonFonts);

  Widget rail(
    List<LeagueSeasonMark> marks, {
    int current = 0,
    ValueChanged<int>? onSelect,
  }) => Align(
    alignment: Alignment.topCenter,
    child: SeasonRail(
      marks: marks,
      currentIndex: current,
      onSelect: onSelect ?? (_) {},
    ),
  );

  final longSeason = [
    for (var i = 1; i <= 12; i++)
      markOf(
        LeagueSeasonMarkKind.upcoming,
        'E$i',
        label: 'E$i',
        semanticLabel: 'Etapa $i, em breve',
      ),
  ];

  BoxDecoration discOf(WidgetTester tester, int index) {
    final container = tester.widget<AnimatedContainer>(
      find.descendant(
        of: find.byType(SeasonRailDisc).at(index),
        matching: find.byType(AnimatedContainer),
      ),
    );
    return container.decoration! as BoxDecoration;
  }

  testWidgets('desenha rótulo, ícone e mês de cada ponto', (tester) async {
    await pumpSeason(tester, rail(viewerMarks, current: 5));

    expect(find.text('5º'), findsOneWidget);
    expect(find.text('E6'), findsOneWidget);
    expect(find.byIcon(Icons.remove_rounded), findsOneWidget);
    expect(find.byIcon(Icons.emoji_events_outlined), findsOneWidget);
    for (final mark in viewerMarks) {
      expect(find.text(mark.caption), findsOneWidget);
    }
  });

  testWidgets('quem visita vê um visto nas encerradas', (tester) async {
    await pumpSeason(tester, rail(visitorMarks, current: 5));

    expect(find.byIcon(Icons.check_rounded), findsNWidgets(5));
  });

  testWidgets('só o ponto atual fica aceso e selecionado', (tester) async {
    await pumpSeason(tester, rail(viewerMarks, current: 2));

    final lit = discOf(tester, 2).color;
    expect(discOf(tester, 0).color, isNot(lit));
    expect(
      tester.getSemantics(find.bySemanticsLabel('Etapa de out')),
      isSemantics(isButton: true, isSelected: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Etapa de ago')),
      isSemantics(isButton: true, isSelected: false),
    );
  });

  testWidgets('anel verde na aberta e vermelho na que está em quadra', (
    tester,
  ) async {
    await pumpSeason(
      tester,
      rail([
        markOf(LeagueSeasonMarkKind.done, 'nov'),
        markOf(LeagueSeasonMarkKind.live, 'dez', label: 'E2'),
        markOf(LeagueSeasonMarkKind.open, 'jan', label: 'E3'),
      ]),
    );

    expect((discOf(tester, 1).border! as Border).top.color, AppColors.live);
    expect((discOf(tester, 2).border! as Border).top.color, AppColors.win);
  });

  testWidgets('o anel ao vivo pulsa, e para com menos movimento', (
    tester,
  ) async {
    final live = [
      markOf(LeagueSeasonMarkKind.done, 'nov'),
      markOf(LeagueSeasonMarkKind.live, 'dez', label: 'E2'),
    ];
    await pumpSeason(tester, rail(live), disableAnimations: false);
    expect(tester.hasRunningAnimations, isTrue);

    await pumpSeason(tester, rail(live));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('tocar devolve o índice, com alvo de 44', (tester) async {
    final selected = <int>[];
    await pumpSeason(
      tester,
      rail(viewerMarks, onSelect: selected.add),
      size: const Size(360, 640),
    );

    expectTapTargets(tester, [for (final m in viewerMarks) m.semanticLabel]);
    await tester.tap(find.bySemanticsLabel('Etapa de out'));
    await tester.tap(find.bySemanticsLabel('Etapa de mar'));
    expect(selected, [2, 6]);
  });

  testWidgets('temporada longa rola e mantém o ponto atual à vista', (
    tester,
  ) async {
    await pumpSeason(tester, rail(longSeason, current: 11));
    await tester.pump();
    Rect rectOf(int n) =>
        tester.getRect(find.bySemanticsLabel('Etapa $n, em breve'));
    expect(rectOf(12).right, lessThanOrEqualTo(390));

    await pumpSeason(tester, rail(longSeason, current: 0));
    await tester.pump();
    expect(rectOf(1).left, greaterThanOrEqualTo(0));
  });

  for (final brightness in Brightness.values) {
    testWidgets('letra grande em tela estreita, ${brightness.name}', (
      tester,
    ) async {
      await pumpSeason(
        tester,
        rail(viewerMarks, current: 5),
        size: const Size(360, 640),
        textScale: 1.3,
        brightness: brightness,
      );

      expect(tester.takeException(), isNull);
    });
  }
}
