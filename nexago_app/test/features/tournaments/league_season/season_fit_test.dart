import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/league_season/league_season_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_button.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_final_page.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_page_frame.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_stage_extras.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_stage_finished_page.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_stage_offer.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_stage_open_page.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_stage_planned_page.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_stage_podium.dart';

import 'league_detail_page_support.dart' show prepareLeagueTests;
import 'league_season_logic_fixtures.dart';
import 'season_fit_support.dart';

const _missed = 1;
const _played = 2;
const _open = 5;
const _final = 6;

/// A 6ª etapa ainda sem torneio (a 7ª planejada é a Grande Final).
LeagueSeasonView _plannedView() => seasonView(
  league: leagueOf(
    stages: [for (var n = 1; n <= 5; n++) stageOf(n)],
    planned: 7,
  ),
);

void main() {
  setUpAll(prepareLeagueTests);

  /// [target] dentro da página atual, sem as vizinhas.
  Finder inPage(Type page, Finder target) =>
      find.descendant(of: find.byType(page).hitTestable(), matching: target);

  Rect rectOf(WidgetTester tester, Type page, Type part) =>
      tester.getRect(inPage(page, find.byType(part)).first);

  /// Onde o conteúdo visível acaba: a seta, quando há, ou o botão.
  double visibleEnd(WidgetTester tester, Type page) {
    final cue = inPage(page, find.byType(SeasonScrollCue));
    if (cue.evaluate().isNotEmpty) return tester.getRect(cue).top;
    return rectOf(tester, page, SeasonButton).top;
  }

  for (final brightness in Brightness.values) {
    group(brightness.name, () {
      for (final (name, device) in [('390', phone390), ('393', phone393)]) {
        testWidgets('aberta em $name: a frase inteira cabe sem rolar', (
          tester,
        ) async {
          await pumpSeasonScreen(
            tester,
            view: seasonView(),
            device: device,
            index: _open,
            brightness: brightness,
          );

          const page = SeasonStageOpenPage;
          expect(inPage(page, find.byType(SeasonScrollCue)), findsNothing);
          final note = rectOf(tester, page, SeasonStandingNote);
          final button = rectOf(tester, page, SeasonButton);
          expect(button.top - note.bottom, greaterThanOrEqualTo(12));
        });

        for (final (who, view, index) in [
          ('quem jogou', seasonView, _played),
          ('quem não pontuou', seasonView, _missed),
          ('visitante', visitorView, _played),
        ]) {
          testWidgets('encerrada em $name, $who: o pódio inteiro cabe', (
            tester,
          ) async {
            await pumpSeasonScreen(
              tester,
              view: view(),
              device: device,
              index: index,
              brightness: brightness,
            );

            const page = SeasonStageFinishedPage;
            expect(inPage(page, find.byType(SeasonScrollCue)), findsNothing);
            final podium = rectOf(tester, page, SeasonStagePodium);
            final button = rectOf(tester, page, SeasonButton);
            expect(button.top - podium.bottom, greaterThanOrEqualTo(12));
          });
        }
      }

      testWidgets('prevista e final em 390: nada fica para a rolagem', (
        tester,
      ) async {
        for (final (view, index, page) in [
          (_plannedView(), _open, SeasonStagePlannedPage),
          (seasonView(), _final, SeasonFinalPage),
        ]) {
          await pumpSeasonScreen(
            tester,
            view: view,
            device: phone390,
            index: index,
            brightness: brightness,
          );
          expect(find.byType(page).hitTestable(), findsOneWidget);
          expect(inPage(page, find.byType(SeasonScrollCue)), findsNothing);
        }
      });

      for (final (name, device) in [('375', phone375), ('360', phone360)]) {
        testWidgets('aberta em $name: preço e vagas à vista, e a seta avisa '
            'do resto', (tester) async {
          await pumpSeasonScreen(
            tester,
            view: seasonView(),
            device: device,
            index: _open,
            brightness: brightness,
          );

          const page = SeasonStageOpenPage;
          expect(inPage(page, find.byType(SeasonScrollCue)), findsOneWidget);
          final offer = rectOf(tester, page, SeasonStageOffer);
          final end = visibleEnd(tester, page);
          expect(offer.bottom, lessThanOrEqualTo(end));
          // O corte cai entre duas linhas da frase.
          final text = tester.renderObject<RenderParagraph>(
            inPage(
              page,
              find.textContaining('Um melhor aqui', findRichText: true),
            ),
          );
          final shown = end - text.localToGlobal(Offset.zero).dy;
          const line = 20 * 0.9;
          if (shown > 0) {
            final part = shown % line;
            expect(part < 0.5 || line - part < 0.5, isTrue, reason: '$shown');
          }

          await tester.drag(
            inPage(page, find.byType(SingleChildScrollView)),
            const Offset(0, -400),
          );
          await tester.pumpAndSettle();
          expect(inPage(page, find.byType(SeasonScrollCue)), findsNothing);
          expect(
            rectOf(tester, page, SeasonStandingNote).bottom,
            lessThan(rectOf(tester, page, SeasonButton).top),
          );
        });

        testWidgets('encerrada em $name: resultado e torneio à vista', (
          tester,
        ) async {
          await pumpSeasonScreen(
            tester,
            view: seasonView(),
            device: device,
            index: _played,
            brightness: brightness,
          );

          const page = SeasonStageFinishedPage;
          final end = visibleEnd(tester, page);
          for (final text in ['Conta para o ranking', 'Open Pé na Areia']) {
            final rect = tester.getRect(inPage(page, find.text(text)));
            expect(rect.bottom, lessThan(end), reason: text);
          }
        });
      }
    });
  }

  for (final (name, device) in [('430', phone430), ('tablet', tablet)]) {
    testWidgets('aberta em $name: sem buraco entre a frase e o botão', (
      tester,
    ) async {
      await pumpSeasonScreen(
        tester,
        view: seasonView(),
        device: device,
        index: _open,
      );

      const page = SeasonStageOpenPage;
      final card = tester.getRect(find.byType(page).hitTestable());
      final note = rectOf(tester, page, SeasonStandingNote);
      final button = rectOf(tester, page, SeasonButton);
      expect(button.top - note.bottom, inInclusiveRange(12, card.height / 5));
    });
  }

  for (final index in [_missed, _played, _open, _final]) {
    testWidgets('letra do sistema 1.3 em 390, página $index: não estoura', (
      tester,
    ) async {
      await pumpSeasonScreen(
        tester,
        view: seasonView(),
        device: phone390,
        index: index,
        systemScale: 1.3,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
