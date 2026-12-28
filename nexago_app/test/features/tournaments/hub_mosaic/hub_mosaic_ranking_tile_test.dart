import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/ranking/domain/ranking_list_models.dart';
import 'package:nexago_app/features/ranking/domain/ranking_providers.dart';
import 'package:nexago_app/features/tournaments/domain/compete_hub_card_labels.dart';
import 'package:nexago_app/features/tournaments/domain/compete_hub_models.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_ranking_ruler.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_ranking_tile.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_tile.dart';

import '../category_scoreboard/sheet_test_support.dart'
    show loadScoreboardFonts;
import 'hub_mosaic_tournaments_test_support.dart';

const _tileWidth = 173.0;

final _unranked =
    CompeteHubUserRanking.unranked(seasonYear: 2026, isSeasonMode: true);

HubMosaicTile _tile(WidgetTester tester) =>
    tester.widget(find.byType(HubMosaicTile));

HubMosaicRankingRuler _ruler(WidgetTester tester) =>
    tester.widget(find.byType(HubMosaicRankingRuler));

void _runShortcut(WidgetTester tester, String label) =>
    _tile(tester).shortcuts.firstWhere((s) => s.label == label).onTap();

void main() {
  setUpAll(loadScoreboardFonts);

  Future<void> pump(
    WidgetTester tester, {
    CompeteHubUserRanking? ranking = hubRanking,
    HubMosaicDensity density = HubMosaicDensity.regular,
    double textScale = 1,
    Brightness brightness = Brightness.dark,
  }) async {
    await pumpHubTile(
      tester,
      tile: HubMosaicRankingTile(density: density),
      width: _tileWidth,
      ranking: () async => ranking,
      textScale: textScale,
      brightness: brightness,
    );
  }

  testWidgets('com posição: laranja, número, pontos e quanto falta',
      (tester) async {
    await pump(tester);

    expect(find.text('TEMPORADA 2026'), findsOneWidget);
    expect(find.text('#12'), findsOneWidget);
    expect(find.text('1.840 pts'), findsOneWidget);
    expect(
      find.text('faltam 160 pts\npara a #11', findRichText: true),
      findsOneWidget,
    );
    expect(_ruler(tester).progress, 0.6);
    expect(_tile(tester).gradient, isNotNull);
    expect(tester.getSize(find.byType(HubMosaicTile)).height, 228);
  });

  testWidgets('líder: régua cheia e nada de "faltam"', (tester) async {
    await pump(
      tester,
      ranking: const CompeteHubUserRanking(
        rank: 1,
        seasonLabel: 'TEMPORADA 2026',
        subtitle: '',
        points: 3120,
        tournamentsCount: 4,
      ),
    );
    expect(find.text('#1'), findsOneWidget);
    expect(find.textContaining('falta', findRichText: true), findsNothing);
    expect(_ruler(tester).progress, 1);
  });

  testWidgets('sem posição: peça neutra com o convite', (tester) async {
    await pump(tester, ranking: _unranked);

    expect(find.text('Jogue um torneio e entre no ranking'), findsOneWidget);
    expect(find.text('TEMPORADA 2026'), findsOneWidget);
    expect(find.textContaining('#'), findsNothing);
    expect(_tile(tester).gradient, isNull);
    expect(_ruler(tester).progress, isNull);
  });

  testWidgets('carregando e com erro: neutra, mesma altura', (tester) async {
    final never = Completer<CompeteHubUserRanking?>();
    for (final future in [
      () => never.future,
      () => Future<CompeteHubUserRanking?>.error(StateError('sem rede')),
    ]) {
      await pumpHubTile(
        tester,
        tile: const HubMosaicRankingTile(),
        width: _tileWidth,
        ranking: future,
      );
      expect(find.text(competeHubRankingFallbackDescription), findsOneWidget);
      expect(_tile(tester).gradient, isNull);
      expect(tester.getSize(find.byType(HubMosaicTile)).height, 228);
    }
  });

  test('a régua marca de baixo para cima', () {
    expect(HubMosaicRankingRuler.markedTick(0), 0);
    expect(HubMosaicRankingRuler.markedTick(0.5), 9);
    expect(HubMosaicRankingRuler.markedTick(1), 18);
    expect(HubMosaicRankingRuler.markedTick(2), 18);
  });

  group('destinos', () {
    testWidgets('tocar abre o ranking', (tester) async {
      await pump(tester);
      await tester.tap(find.text('#12'));
      await tester.pumpAndSettle();
      expect(find.text('rota /competir/ranking'), findsOneWidget);
    });

    for (final mode in RankingListMode.values) {
      testWidgets(
          'tocar com o filtro em ${mode.name} abre atletas e mantém '
          'o recorte', (tester) async {
        final container = await pumpHubTile(
          tester,
          tile: const HubMosaicRankingTile(),
          width: _tileWidth,
          ranking: () async => hubRanking,
        );
        container.read(rankingPageFilterProvider.notifier).state =
            RankingPageFilter(
          mode: mode,
          year: 2025,
          gender: RankingGenderFilter.female,
          level: RankingLevelFilter.avancado,
          sport: 'BEACH_TENNIS',
        );

        await tester.tap(find.text('#12'));
        await tester.pumpAndSettle();

        expect(find.text('rota /competir/ranking'), findsOneWidget);
        final filter = container.read(rankingPageFilterProvider);
        expect(filter.mode, RankingListMode.athletes);
        expect(filter.year, 2025);
        expect(filter.gender, RankingGenderFilter.female);
        expect(filter.level, RankingLevelFilter.avancado);
        expect(filter.sport, 'BEACH_TENNIS');
      });
    }

    testWidgets('formato de equipe não fica preso no ranking de atletas',
        (tester) async {
      final container = await pumpHubTile(
        tester,
        tile: const HubMosaicRankingTile(),
        width: _tileWidth,
        ranking: () async => hubRanking,
      );
      container.read(rankingPageFilterProvider.notifier).state =
          const RankingPageFilter(
        mode: RankingListMode.teams,
        format: RankingFormatFilter.trio,
      );

      await tester.tap(find.text('#12'));
      await tester.pumpAndSettle();
      expect(
        container.read(rankingPageFilterProvider).format,
        RankingFormatFilter.all,
      );
    });

    testWidgets('Primeiros da temporada põe a tela em atletas, no ano',
        (tester) async {
      final container = await pumpHubTile(
        tester,
        tile: const HubMosaicRankingTile(),
        width: _tileWidth,
        ranking: () async => hubRanking,
      );
      container.read(rankingPageFilterProvider.notifier).state =
          const RankingPageFilter(
        mode: RankingListMode.teams,
        gender: RankingGenderFilter.male,
        sport: 'BEACH_TENNIS',
      );

      _runShortcut(tester, 'Primeiros da temporada');
      await tester.pumpAndSettle();

      expect(find.text('rota /competir/ranking'), findsOneWidget);
      final filter = container.read(rankingPageFilterProvider);
      expect(filter.mode, RankingListMode.athletes);
      expect(filter.year, 2026);
      expect(filter.hasActiveFilters, isFalse);
      expect(filter.sport, 'BEACH_TENNIS');
    });

    for (final (label, uri) in [
      ('Compartilhar posição', '/competir/ranking?story=1&ano=2026'),
      ('Como funciona', '/athlete/como-funciona?aba=ranking'),
    ]) {
      testWidgets('atalho $label', (tester) async {
        await pump(tester);
        _runShortcut(tester, label);
        await tester.pumpAndSettle();
        expect(find.text('rota $uri'), findsOneWidget);
      });
    }

    testWidgets('sem posição não há o que compartilhar', (tester) async {
      await pump(tester, ranking: _unranked);
      expect(
        _tile(tester).shortcuts.map((s) => s.label),
        ['Primeiros da temporada', 'Como funciona'],
      );
    });
  });

  testWidgets('lida como um botão só, com o dado', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester);
    expect(
      find.bySemanticsLabel(
        'Ranking. Número 12 na temporada, 1.840 pontos. '
        'Faltam 160 para a número 11',
      ),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('tema claro: a frase é escura sobre a peça clara',
      (tester) async {
    await pump(tester, ranking: _unranked, brightness: Brightness.light);
    final phrase = tester.widget<Text>(
      find.text('Jogue um torneio e entre no ranking'),
    );
    expect(phrase.style!.color!.computeLuminance(), lessThan(0.1));
  });

  for (final density in HubMosaicDensity.values) {
    testWidgets(
        'texto 1,3x cabe, até com posição de quatro dígitos '
        '(${density.name})', (tester) async {
      for (final ranking in [
        const CompeteHubUserRanking(
          rank: 1234,
          seasonLabel: 'TEMPORADA 2026',
          subtitle: '',
          points: 123456,
          tournamentsCount: 4,
          promotionPointsRemaining: 12345,
          promotionProgress: 0,
        ),
        _unranked,
        null,
      ]) {
        await pump(tester, ranking: ranking, density: density, textScale: 1.3);
        expect(tester.takeException(), isNull);
      }
    });
  }
}
