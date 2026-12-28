import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/features/ranking/domain/ranking_list_models.dart';
import 'package:nexago_app/features/ranking/domain/ranking_providers.dart';
import 'package:nexago_app/features/tournaments/domain/team_discover_models.dart';
import 'package:nexago_app/features/tournaments/domain/team_discover_providers.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_avatar.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_palette.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_teams_tile.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_teams_view.dart';

import '../category_scoreboard/sheet_test_support.dart';
import 'hub_mosaic_extra_test_support.dart';

/// Descoberta sem Firestore: conta quantas cargas correram ao mesmo tempo.
class _FakeTeamDiscover extends TeamDiscoverNotifier {
  static int running = 0;
  static int mostAtOnce = 0;

  static void reset() => running = mostAtOnce = 0;

  @override
  Future<void> loadInitial() async {
    running++;
    if (running > mostAtOnce) mostAtOnce = running;
    state = state.copyWith(isLoading: true);
    await Future<void>.delayed(const Duration(milliseconds: 120));
    running--;
    state = state.copyWith(isLoading: false);
  }
}

void main() {
  const tile = HubMosaicTeamsTile();

  // A peça mede a legenda para decidir quantas equipes cabem: com a fonte
  // quadrada dos testes nenhuma caberia.
  setUpAll(loadScoreboardFonts);

  group('hubMosaicTeamViews', () {
    test('no máximo duas, e pula a que veio sem perfil nenhum', () {
      final views = hubMosaicTeamViews([
        teamEntry('órfã', name: 'Sem Perfil'),
        ...twoTeams,
        teamEntry('t3', name: 'Terceira', player1: profileOf('x', 'Xis')),
      ]);

      expect(views.map((v) => v.name), ['Saque e Areia', 'Smash Sul']);
      expect(views.first.people, hasLength(2));
    });

    test('sem esporte no perfil, a legenda é o nome da equipe', () {
      final view = hubMosaicTeamViews([
        teamEntry(
          't',
          name: 'Areia Fina',
          player1: profileOf('a', 'Ana', sport: ''),
          player2: profileOf('b', 'Bia', sport: ''),
        ),
      ]).single;

      expect(view.caption, 'Areia Fina');
      expect(view.spoken, 'Areia Fina');
    });

    test('quem procura dupla aparece sozinho', () {
      final view = hubMosaicTeamViews([
        teamEntry('t', player1: profileOf('a', 'Ana Luz'), solo: true),
      ]).single;

      expect(view.people, hasLength(1));
    });
  });

  testWidgets('mostra dois pares com o esporte embaixo', (tester) async {
    await pumpHubTile(
      tester,
      tile,
      overrides: hubPeopleOverrides(teams: () async => twoTeams),
    );

    expect(find.byType(HubMosaicAvatar), findsNWidgets(4));
    expect(find.text('Vôlei de praia'), findsOneWidget);
    expect(find.text('Beach tennis'), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        'Equipes. Saque e Areia, Vôlei de praia; Smash Sul, Beach tennis',
      ),
      findsOneWidget,
    );
  });

  final emptyStates = <String, List<Override> Function()>{
    'carregando': () =>
        hubPeopleOverrides(teams: () => Completer<Never>().future),
    'erro': () =>
        hubPeopleOverrides(teams: () async => throw Exception('sem rede')),
    'vazio': hubPeopleOverrides,
  };
  for (final MapEntry(key: name, value: overrides) in emptyStates.entries) {
    testWidgets('$name: descrição de sempre, na mesma altura', (tester) async {
      await pumpHubTile(tester, tile, overrides: overrides());

      expect(find.text(hubMosaicTeamsDescription), findsOneWidget);
      expect(find.byType(HubMosaicAvatar), findsNothing);
      expect(
        tester.getSize(find.byType(HubMosaicTeamsTile)).height,
        HubMosaicMetrics.smallHeight(HubMosaicDensity.regular),
      );
    });
  }

  for (final density in HubMosaicDensity.values) {
    testWidgets('letra 1,3x na peça ${density.name} não estoura',
        (tester) async {
      await pumpHubTile(
        tester,
        HubMosaicTeamsTile(density: density),
        overrides: hubPeopleOverrides(teams: () async => twoTeams),
        textScale: 1.3,
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(HubMosaicAvatar), findsWidgets);
    });
  }

  /// A legenda foi pintada inteira, sem reticências.
  void expectWhole(WidgetTester tester, String caption) {
    final paragraph = tester.renderObject<RenderParagraph>(find.text(caption));
    expect(paragraph.didExceedMaxLines, isFalse);
    expect(
      paragraph.size.width,
      greaterThanOrEqualTo(
        paragraph.getMaxIntrinsicWidth(double.infinity) - 0.5,
      ),
    );
  }

  for (final density in HubMosaicDensity.values) {
    testWidgets('173 pt (${density.name}): duas equipes, esportes inteiros',
        (tester) async {
      await pumpHubTile(
        tester,
        HubMosaicTeamsTile(density: density),
        overrides: hubPeopleOverrides(teams: () async => twoTeams),
      );

      expect(find.byType(HubMosaicAvatar), findsNWidgets(4));
      expectWhole(tester, 'Vôlei de praia');
      expectWhole(tester, 'Beach tennis');
    });

    testWidgets('158 pt (${density.name}): uma equipe só, esporte inteiro',
        (tester) async {
      await pumpHubTile(
        tester,
        HubMosaicTeamsTile(density: density),
        width: 158,
        overrides: hubPeopleOverrides(teams: () async => twoTeams),
      );

      expect(find.byType(HubMosaicAvatar), findsNWidgets(2));
      expectWhole(tester, 'Vôlei de praia');
      expect(find.text('Beach tennis'), findsNothing);
    });
  }

  testWidgets('158 pt com esportes curtos: as duas equipes continuam',
      (tester) async {
    await pumpHubTile(
      tester,
      tile,
      width: 158,
      overrides: hubPeopleOverrides(
        teams: () async => [
          for (final id in ['x', 'y'])
            teamEntry(
              id,
              name: 'Equipe $id',
              player1: profileOf('$id-a', 'Ana', sport: 'Padel'),
              player2: profileOf('$id-b', 'Bia', sport: 'Padel'),
            ),
        ],
      ),
    );

    expect(find.byType(HubMosaicAvatar), findsNWidgets(4));
    expect(find.text('Padel'), findsNWidgets(2));
  });

  testWidgets('legenda maior que a linha encolhe só até 10 pt', (tester) async {
    const name = 'Associação dos Amigos da Rede de Areia do Litoral Norte';
    await pumpHubTile(
      tester,
      tile,
      width: 158,
      overrides: hubPeopleOverrides(
        teams: () async => [
          teamEntry(
            't',
            name: name,
            player1: profileOf('a', 'Ana', sport: ''),
            player2: profileOf('b', 'Bia', sport: ''),
          ),
        ],
      ),
    );

    expect(
      tester.widget<Text>(find.text(name)).style?.fontSize,
      moreOrLessEquals(10),
    );
  });

  testWidgets('tema claro: a legenda tem contraste de texto', (tester) async {
    await pumpHubTile(
      tester,
      tile,
      overrides: hubPeopleOverrides(teams: () async => twoTeams),
      brightness: Brightness.light,
    );
    final palette =
        HubMosaicPalette.of(tester.element(find.byType(HubMosaicTeamsTile)));

    expect(
      contrastOf(textColorOf(tester, 'Beach tennis'), palette.tileBottom),
      greaterThanOrEqualTo(4.5),
    );
  });

  testWidgets('o toque abre a descoberta de equipes', (tester) async {
    await pumpHubTile(tester, tile, overrides: hubPeopleOverrides());

    await tester.tap(find.byType(HubMosaicTeamsTile));
    await tester.pumpAndSettle();

    expect(find.text('ROTA:${AppRouteNames.teamDiscover}'), findsOneWidget);
  });

  testWidgets('"Mais próximas" chega ordenado, sem duas cargas juntas',
      (tester) async {
    _FakeTeamDiscover.reset();
    await pumpHubTile(
      tester,
      tile,
      overrides: [
        ...hubPeopleOverrides(),
        teamDiscoverProvider.overrideWith(_FakeTeamDiscover.new),
      ],
      pages: {
        AppRouteNames.teamDiscover: (_) => Consumer(
              builder: (_, ref, _) => Scaffold(
                body: Text(ref.watch(teamDiscoverProvider).sort.name),
              ),
            ),
      },
    );

    await tapShortcut(tester, tile: 'Equipes', label: 'Mais próximas');

    expect(find.text(TeamDiscoverSort.proximity.name), findsOneWidget);
    expect(_FakeTeamDiscover.mostAtOnce, 1);
  });

  testWidgets('"Ranking de equipes" abre o ranking já em Equipes',
      (tester) async {
    final container =
        await pumpHubTile(tester, tile, overrides: hubPeopleOverrides());

    await tapShortcut(tester, tile: 'Equipes', label: 'Ranking de equipes');

    expect(find.text('ROTA:${AppRouteNames.athleteRanking}'), findsOneWidget);
    expect(
      container.read(rankingPageFilterProvider).mode,
      RankingListMode.teams,
    );
  });
}
