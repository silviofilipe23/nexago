import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/league_season/league_season_providers.dart';
import 'package:nexago_app/features/tournaments/domain/league_season/league_season_view.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_pager.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_rank_sheet.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_rules_sheet.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/league_season/season_top_bar.dart';

import 'league_detail_page_support.dart';
import 'league_season_logic_fixtures.dart';
import 'season_stage_fixtures.dart' show viewerOffer;

const _stage3 = 2;
const _stage6 = 5;
const _finalIndex = 6;

final _view = seasonView();

/// Todas as etapas com torneio por jogar: cada página tem uma oferta.
LeagueSeasonView _allOpenView() => seasonView(
  tournaments: {
    for (var n = 1; n <= 6; n++)
      't$n': tournamentOf(
        't$n',
        name: 'Aberto $n',
        start: DateTime(2027, n, 16),
        status: TournamentListingStatus.open,
      ),
  },
  teams: const [],
  athletes: const [],
);

void main() {
  setUpAll(prepareLeagueTests);

  bool isRankingOpen(WidgetTester tester) => tester
      .widget<SeasonRankSheet>(find.byType(SeasonRankSheet))
      .controller
      .isExpanded;

  void expectPage(WidgetTester tester, int index, String text) {
    expect(railIndex(tester), index);
    expect(find.text(text).hitTestable(), findsOneWidget);
  }

  group('páginas', () {
    testWidgets('abre na etapa que a visão manda', (tester) async {
      await pumpBody(tester, view: _view);
      expect(_view.initialPageIndex, _stage6);
      expectPage(tester, _stage6, 'Open de Verão Areia Viva');
    });

    testWidgets('com a temporada encerrada, abre na Grande Final', (
      tester,
    ) async {
      await pumpBody(tester, view: seasonView(tournaments: endedTournaments()));
      expectPage(tester, _finalIndex, 'Grande Final');
    });

    for (final reduceMotion in [false, true]) {
      testWidgets('o ponto do trilho leva à página '
          '(menos movimento: $reduceMotion)', (tester) async {
        await pumpBody(tester, view: _view, reduceMotion: reduceMotion);
        await tapOn(tester, railStop(_view, _stage3));
        expectPage(tester, _stage3, 'Open Pé na Areia');
        await tapOn(tester, railStop(_view, _finalIndex));
        expectPage(tester, _finalIndex, 'Grande Final');
      });
    }

    testWidgets('deslizar o carrossel atualiza o trilho', (tester) async {
      await pumpBody(tester, view: _view);
      await tester.fling(find.byType(PageView), const Offset(300, 0), 1200);
      await settle(tester);
      expectPage(tester, _stage6 - 1, 'Desafio de Dezembro');
    });

    testWidgets('mudar a largura mantém a página', (tester) async {
      await pumpBody(tester, view: _view);
      await tapOn(tester, railStop(_view, _stage3));
      tester.view.physicalSize = const Size(844, 1000);
      await settle(tester);
      expect(tester.takeException(), isNull);
      expectPage(tester, _stage3, 'Open Pé na Areia');
      await tapOn(tester, railStop(_view, _finalIndex));
      expectPage(tester, _finalIndex, 'Grande Final');
    });

    testWidgets('a visão encolhe com a tela na última página', (tester) async {
      final shown = await pumpBody(tester, view: _view);
      await tapOn(tester, railStop(_view, _finalIndex));

      shown.value = seasonView(
        league: leagueOf(
          stages: [stageOf(1), stageOf(2), stageOf(3)],
          planned: 3,
          grandFinal: false,
        ),
      );
      await settle(tester);

      expect(tester.takeException(), isNull);
      expect(shown.value.pages, hasLength(3));
      expectPage(tester, 2, 'Open Pé na Areia');
    });

    testWidgets('a visão cresce sem sair da página', (tester) async {
      final shown = await pumpBody(
        tester,
        view: seasonView(league: leagueOf(stages: [stageOf(1), stageOf(2)])),
      );
      await tapOn(tester, railStop(shown.value, 0));
      shown.value = _view;
      await settle(tester);
      expectPage(tester, 0, 'Abertura Areia Viva');
    });
  });

  group('como pontua', () {
    testWidgets('o botão da barra abre a folha', (tester) async {
      await pumpBody(tester, view: _view);
      await tapOn(tester, find.bySemanticsLabel('Como pontua e regulamento'));
      expect(find.byType(SeasonRulesContent), findsOneWidget);
      expect(find.text(_view.rules.title), findsOneWidget);
    });

    testWidgets('o botão do ranking aberto também', (tester) async {
      await pumpBody(tester, view: _view);
      await openRanking(tester, _view);
      await tapOn(tester, find.text('Como pontua'));
      expect(find.byType(SeasonRulesContent), findsOneWidget);
    });
  });

  group('ranking', () {
    testWidgets('a faixa abre a folha até logo abaixo da barra', (
      tester,
    ) async {
      await pumpBody(tester, view: _view);
      expect(isRankingOpen(tester), isFalse);
      await openRanking(tester, _view);

      expect(isRankingOpen(tester), isTrue);
      final bar = tester.getRect(find.byType(SeasonTopBar));
      final panel = tester.getRect(find.byKey(const ValueKey('panel')));
      expect(bar.top, 0);
      expect(panel.top, moreOrLessEquals(bar.bottom, epsilon: 0.5));
      expect(panel.bottom, phoneSize.height);
      expect(
        tester.getBottomLeft(find.text(_view.subtitle)).dy,
        lessThanOrEqualTo(panel.top),
      );
    });

    testWidgets('com letra grande, a folha acompanha a barra mais alta', (
      tester,
    ) async {
      await pumpBody(tester, view: _view, textScale: 1.6);
      await openRanking(tester, _view);
      final bar = tester.getRect(find.byType(SeasonTopBar));
      final panel = tester.getRect(find.byKey(const ValueKey('panel')));
      expect(bar.height, greaterThan(phoneInsets.top + 44));
      expect(panel.top, moreOrLessEquals(bar.bottom, epsilon: 0.5));
    });

    testWidgets('a célula da campanha recolhe e leva à etapa', (tester) async {
      await pumpBody(tester, view: _view);
      await openRanking(tester, _view);
      await tapOn(tester, find.text('Marina Prado').hitTestable());
      final row = _view.categoryById(fiCategoryId)!.teams.rows.first;
      await tapOn(
        tester,
        find.bySemanticsLabel(row.campaign[_stage3].semanticLabel),
      );

      expect(isRankingOpen(tester), isFalse);
      expectPage(tester, _stage3, 'Open Pé na Areia');
    });

    testWidgets('o cartão do pé da Grande Final abre o ranking', (
      tester,
    ) async {
      await pumpBody(tester, view: _view);
      await tapOn(tester, railStop(_view, _finalIndex));
      final page = _view.pages[_finalIndex] as LeagueFinalPage;
      await tapOn(tester, find.text(page.standing!.title).hitTestable());
      expect(isRankingOpen(tester), isTrue);
    });
  });

  group('oferta da etapa', () {
    testWidgets('sem resposta não há botão; quando chega, ele aparece', (
      tester,
    ) async {
      final source = StateProvider<AsyncValue<LeagueStageOfferView>>(
        (ref) => const AsyncLoading(),
      );
      final log = <String>[];
      await pumpBody(
        tester,
        view: _view,
        log: log,
        offer: (ref, key) => ref.watch(source),
      );
      final label = viewerOffer.action.label;
      expect(find.text(label), findsNothing);
      expect(find.bySemanticsLabel('Carregando a inscrição'), findsOneWidget);

      ProviderScope.containerOf(
        tester.element(find.byType(SeasonPager)),
      ).read(source.notifier).state = AsyncData(
        viewerOffer,
      );
      await settle(tester);
      expect(find.bySemanticsLabel('Carregando a inscrição'), findsNothing);
      await tapOn(tester, find.text(label).hitTestable());
      expect(log, ['action:t6:register']);
    });

    testWidgets('lê só a página atual e as vizinhas', (tester) async {
      final view = _allOpenView();
      expect(view.pages.whereType<LeagueStageOpenPage>(), hasLength(6));
      expect(view.initialPageIndex, 0);
      final keys = <LeagueStageOfferKey>[];
      await pumpBody(
        tester,
        view: view,
        reduceMotion: true,
        offer: (ref, key) {
          keys.add(key);
          return AsyncData(viewerOffer);
        },
      );
      expect(keys.map((key) => key.tournamentId), ['t1', 't2']);
      expect(keys.first, (
        tournamentId: 't1',
        categoryId: fiCategoryId,
        stageLabel: 'Etapa 1',
      ));

      keys.clear();
      await tapOn(tester, railStop(view, 4));
      expect(
        keys.map((key) => key.tournamentId),
        unorderedEquals(['t4', 't5', 't6']),
      );
    });
  });

  testWidgets('o aviso da liga vem logo abaixo da barra', (tester) async {
    final view = seasonView(league: leagueOf(listingStatus: 'cancelled'));
    final notice = view.notice;
    expect(notice, isNotNull);
    await pumpBody(tester, view: view);

    final top = tester.getTopLeft(find.text(notice!)).dy;
    expect(
      top,
      greaterThan(tester.getBottomLeft(find.byType(SeasonTopBar)).dy),
    );
    expect(top, lessThan(tester.getTopLeft(railStop(view, 0)).dy));
  });

  for (final brightness in Brightness.values) {
    for (final (size, scale) in const [
      (phoneSize, 1.0),
      (Size(360, 640), 1.3),
      (Size(1024, 1366), 1.0),
    ]) {
      testWidgets('nada estoura: ${size.width}×${size.height}, letra $scale, '
          '${brightness.name}', (tester) async {
        await pumpBody(
          tester,
          view: _view,
          size: size,
          textScale: scale,
          brightness: brightness,
        );
        expect(tester.takeException(), isNull);
        for (var i = 0; i < _view.marks.length; i++) {
          await tester.ensureVisible(railStop(_view, i));
          await tapOn(tester, railStop(_view, i));
          expect(railIndex(tester), i);
          expect(tester.takeException(), isNull, reason: 'página $i');
        }
        await openRanking(tester, _view);
        await tapOn(tester, find.text('Marina Prado').hitTestable());
        expect(tester.takeException(), isNull, reason: 'ranking');
      });
    }
  }
}
