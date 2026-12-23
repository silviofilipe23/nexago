import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_final_page.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_page_frame.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_pager.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_rail.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_rail_disc.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_stage_finished_page.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_stage_open_page.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_stage_planned_page.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_top_bar.dart';

import 'season_stage_fixtures.dart';

void main() {
  setUpAll(loadSeasonFonts);

  final pages = [finishedPage(), openPage(), plannedPage, finalPage()];

  Future<(SeasonTaps, List<int>)> pumpPager(
    WidgetTester tester, {
    int initialPage = 0,
    bool disableAnimations = true,
  }) async {
    final taps = SeasonTaps();
    final changes = <int>[];
    await pumpSeason(
      tester,
      pagerOf(
        pages,
        controller: seasonController(initialPage: initialPage),
        taps: taps,
        onPageChanged: changes.add,
      ),
      disableAnimations: disableAnimations,
    );
    return (taps, changes);
  }

  double opacityOf(WidgetTester tester, Type page) => tester
      .widget<Opacity>(
        find.ancestor(of: find.byType(page), matching: find.byType(Opacity)),
      )
      .opacity;

  testWidgets('cada tipo de página tem o seu desenho', (tester) async {
    const types = [
      SeasonStageFinishedPage,
      SeasonStageOpenPage,
      SeasonStagePlannedPage,
      SeasonFinalPage,
    ];
    for (final (index, type) in types.indexed) {
      await tester.pumpWidget(const SizedBox());
      await pumpPager(tester, initialPage: index);
      expect(find.byType(type), findsOneWidget);
      expect(opacityOf(tester, type), 1);
    }
  });

  testWidgets('cartão de 342 no aparelho de 390, acima da faixa', (
    tester,
  ) async {
    await pumpPager(tester, initialPage: 1);

    final card = tester.getRect(
      find.descendant(
        of: find.byType(SeasonStageOpenPage),
        matching: find.byType(SeasonPageFrame),
      ),
    );
    expect(card.width, closeTo(342, 0.01));
    expect(card.left, closeTo(24, 0.01));
    expect(card.bottom, lessThanOrEqualTo(844 - 96));
    expect(opacityOf(tester, SeasonStageFinishedPage), 0.5);
  });

  test('num tablet o cartão para de crescer', () {
    expect(SeasonPager.viewportFractionFor(390), closeTo(350 / 390, 1e-9));
    expect(SeasonPager.viewportFractionFor(1024), closeTo(488 / 1024, 1e-9));
  });

  testWidgets('deslizar troca de página e avisa', (tester) async {
    final (_, changes) = await pumpPager(tester);

    await tester.fling(find.byType(PageView), const Offset(-240, 0), 1200);
    await tester.pumpAndSettle();

    expect(changes, [1]);
    expect(opacityOf(tester, SeasonStageOpenPage), 1);
  });

  for (final reduceMotion in [true, false]) {
    testWidgets('tocar na vizinha vai até ela sem acionar nada dentro '
        '(menos movimento: $reduceMotion)', (tester) async {
      final (taps, changes) = await pumpPager(
        tester,
        disableAnimations: reduceMotion,
      );

      // A borda da próxima página, na altura da capa.
      await tester.tapAt(const Offset(384, 120));
      await tester.pumpAndSettle();

      expect(changes, [1]);
      expect(taps.log, isEmpty);
    });
  }

  for (final size in const [Size(1024, 1366), Size(744, 1133)]) {
    for (final (name, marks) in [
      ('7 pontos', viewerMarks),
      ('12 pontos', [...viewerMarks, ...viewerMarks.take(5)]),
    ]) {
      testWidgets('tablet ${size.width.toInt()}, $name: tudo no centro', (
        tester,
      ) async {
        await pumpSeason(
          tester,
          Column(
            children: [
              SeasonTopBar(
                title: 'Circuito Areia Viva',
                subtitle: 'Temporada 2026/27 · Goiânia, GO',
                onBack: () {},
                onRules: () {},
                onShare: () {},
              ),
              SeasonRail(marks: marks, currentIndex: 1, onSelect: (_) {}),
              Expanded(
                child: pagerOf(
                  pages,
                  controller: seasonController(
                    initialPage: 1,
                    width: size.width,
                  ),
                  taps: SeasonTaps(),
                ),
              ),
            ],
          ),
          size: size,
        );

        expect(tester.takeException(), isNull);
        final discs = find.byType(SeasonRailDisc);
        final left = tester.getRect(discs.first).left;
        final right = tester.getRect(discs.last).right;
        expect(left, greaterThan(0));
        expect(left, closeTo(size.width - right, 0.5));
        final card = tester.getRect(
          find.descendant(
            of: find.byType(SeasonStageOpenPage),
            matching: find.byType(SeasonPageFrame),
          ),
        );
        expect(card.width, closeTo(480, 0.01));
        // Em tela alta o cartão não estica: fica no tamanho do aparelho.
        expect(card.height, lessThanOrEqualTo(700));
        expect(card.center.dx, closeTo(size.width / 2, 0.01));
      });
    }
  }

  testWidgets('a vizinha fica fora do leitor de tela', (tester) async {
    await pumpPager(tester);

    expect(find.bySemanticsLabel('Ver pódio'), findsOneWidget);
    expect(find.bySemanticsLabel('Inscrever-se na Etapa 6'), findsNothing);
  });
}
