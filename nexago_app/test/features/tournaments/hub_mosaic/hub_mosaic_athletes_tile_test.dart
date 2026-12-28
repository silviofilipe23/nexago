import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/features/athlete/domain/athlete_discover_models.dart';
import 'package:nexago_app/features/athlete/domain/athlete_discover_providers.dart';
import 'package:nexago_app/features/tournaments/domain/compete_hub_logic.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_athletes_tile.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_athletes_view.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_avatar.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_palette.dart';

import 'hub_mosaic_extra_test_support.dart';

/// Descoberta sem Firestore: a primeira página demora, e só depois dela o
/// filtro pode entrar (antes, as duas cargas correriam juntas).
class _FakeDiscover extends AthleteDiscoverNotifier {
  static bool filteredWhileLoading = false;

  @override
  Future<void> loadInitial() async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    state = state.copyWith(isLoading: false);
  }

  @override
  Future<void> applyFilters(AthleteDiscoverFilters filters) async {
    filteredWhileLoading = filteredWhileLoading || state.isLoading;
    state = state.copyWith(filters: filters);
  }
}

Widget _discoverPage(BuildContext context) => Consumer(
      builder: (context, ref, _) {
        final filters = ref.watch(athleteDiscoverProvider).filters;
        return Scaffold(
          body: Text(
            'dupla=${filters.lookingForPartnerOnly} '
            'níveis=${filters.levels.join('|')}',
          ),
        );
      },
    );

void main() {
  const tile = HubMosaicAthletesTile();
  final online = find.byKey(const Key('hub-mosaic-avatar-online'));

  group('HubMosaicAthletesView', () {
    test('põe quem está online primeiro e conta a prévia inteira', () {
      final view = HubMosaicAthletesView.from([
        for (var i = 0; i < 7; i++)
          athletePreview('A$i', 0xFF2BA57A, online: i >= 4),
      ]);

      expect(view.shown.map((a) => a.initials), ['A4', 'A5', 'A6', 'A0', 'A1']);
      expect(view.onlineCount, 3);
    });

    test('sem prévia fica vazia e fala a descrição de sempre', () {
      final view = HubMosaicAthletesView.from(null);

      expect(view.isEmpty, isTrue);
      expect(view.semanticsLabel, 'Atletas. Encontre jogadores da comunidade');
    });

    test('"Do meu nível" só existe para quem tem nível', () {
      expect(hubMosaicSameLevelFilters(null), isNull);
      expect(hubMosaicSameLevelFilters(profileOf('eu', 'Eu')), isNull);
      expect(
        hubMosaicSameLevelFilters(
          profileOf('eu', 'Eu', level: 'Intermediário'),
        )?.levels,
        hasLength(1),
      );
    });
  });

  testWidgets('mostra cinco avatares, os pontos verdes e a contagem',
      (tester) async {
    await pumpHubTile(
      tester,
      tile,
      overrides: hubPeopleOverrides(athletes: () async => fiveAthletes),
    );

    expect(find.byType(HubMosaicAvatar), findsNWidgets(5));
    expect(online, findsNWidgets(2));
    expect(find.text('2 online agora', findRichText: true), findsOneWidget);
    expect(
      find.bySemanticsLabel('Atletas. 2 online agora'),
      findsOneWidget,
    );
  });

  testWidgets('o ponto verde não fica sobre as iniciais de ninguém',
      (tester) async {
    await pumpHubTile(
      tester,
      tile,
      overrides: hubPeopleOverrides(athletes: () async => fiveAthletes),
    );

    for (final dot in online.evaluate()) {
      final dotRect = tester.getRect(find.byWidget(dot.widget));
      for (final athlete in fiveAthletes) {
        final initials = tester.getRect(find.text(athlete.initials));
        expect(dotRect.overlaps(initials.deflate(1)), isFalse);
      }
    }
  });

  testWidgets('perfis sem lastActiveAt: nenhum ponto verde nem contagem',
      (tester) async {
    await pumpHubTile(
      tester,
      tile,
      overrides: hubPeopleOverrides(
        athletes: () async => [
          for (final name in ['Nina Prates', 'Carol Dias'])
            buildCompeteHubAthletePreview(profileOf(name, name)),
        ],
      ),
    );

    expect(find.byType(HubMosaicAvatar), findsNWidgets(2));
    expect(online, findsNothing);
    expect(find.textContaining('online', findRichText: true), findsNothing);
    expect(find.text('Encontre jogadores'), findsOneWidget);
  });

  testWidgets('ninguém online: convite curto, sem "0 online"', (tester) async {
    await pumpHubTile(
      tester,
      tile,
      overrides: hubPeopleOverrides(
        athletes: () async => [athletePreview('TN', 0xFF2BA57A)],
      ),
    );

    expect(find.text('Encontre jogadores'), findsOneWidget);
    expect(find.textContaining('online', findRichText: true), findsNothing);
    expect(online, findsNothing);
  });

  final emptyStates = <String, List<Override> Function()>{
    'carregando': () => hubPeopleOverrides(
          athletes: () => Completer<Never>().future,
        ),
    'erro': () => hubPeopleOverrides(
          athletes: () async => throw Exception('sem rede'),
        ),
    'vazio': hubPeopleOverrides,
  };
  for (final MapEntry(key: name, value: overrides) in emptyStates.entries) {
    testWidgets('$name: descrição de sempre, na mesma altura', (tester) async {
      await pumpHubTile(tester, tile, overrides: overrides());

      expect(find.text(hubMosaicAthletesDescription), findsOneWidget);
      expect(find.byType(HubMosaicAvatar), findsNothing);
      expect(
        tester.getSize(find.byType(HubMosaicAthletesTile)).height,
        HubMosaicMetrics.smallHeight(HubMosaicDensity.regular),
      );
    });
  }

  for (final density in HubMosaicDensity.values) {
    testWidgets('letra 1,3x na peça ${density.name} não estoura',
        (tester) async {
      await pumpHubTile(
        tester,
        HubMosaicAthletesTile(density: density),
        overrides: hubPeopleOverrides(athletes: () async => fiveAthletes),
        textScale: 1.3,
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(HubMosaicAvatar), findsWidgets);
    });
  }

  testWidgets('tema claro: a contagem tem contraste de texto', (tester) async {
    await pumpHubTile(
      tester,
      tile,
      overrides: hubPeopleOverrides(),
      brightness: Brightness.light,
    );
    final palette =
        HubMosaicPalette.of(tester.element(find.byType(HubMosaicAthletesTile)));

    expect(
      contrastOf(
        textColorOf(tester, hubMosaicAthletesDescription),
        palette.tileBottom,
      ),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      contrastOf(palette.online, palette.tileBottom),
      greaterThanOrEqualTo(4.5),
    );
  });

  testWidgets('o toque abre a descoberta de atletas', (tester) async {
    await pumpHubTile(tester, tile, overrides: hubPeopleOverrides());

    await tester.tap(find.byType(HubMosaicAthletesTile));
    await tester.pumpAndSettle();

    expect(find.text('ROTA:${AppRouteNames.athleteDiscover}'), findsOneWidget);
  });

  group('atalhos', () {
    Future<ProviderContainer> pump(WidgetTester tester, {String level = ''}) {
      _FakeDiscover.filteredWhileLoading = false;
      return pumpHubTile(
        tester,
        tile,
        overrides: [
          ...hubPeopleOverrides(viewer: profileOf('eu', 'Eu', level: level)),
          athleteDiscoverProvider.overrideWith(_FakeDiscover.new),
        ],
        pages: {AppRouteNames.athleteDiscover: _discoverPage},
      );
    }

    testWidgets('"Procurando dupla" chega com o filtro, depois da carga',
        (tester) async {
      final container = await pump(tester);

      await tapShortcut(tester, tile: 'Atletas', label: 'Procurando dupla');

      expect(find.text('dupla=true níveis='), findsOneWidget);
      expect(_FakeDiscover.filteredWhileLoading, isFalse);

      // Fechou a tela: a próxima visita abre sem filtro.
      tester.state<NavigatorState>(find.byType(Navigator).last).pop();
      await tester.pumpAndSettle();
      expect(container.exists(athleteDiscoverProvider), isFalse);
    });

    testWidgets('"Do meu nível" filtra pelo nível de quem olha',
        (tester) async {
      await pump(tester, level: 'Intermediário');

      await tapShortcut(tester, tile: 'Atletas', label: 'Do meu nível');

      expect(find.textContaining('níveis=Interm'), findsOneWidget);
    });

    testWidgets('sem nível, "Do meu nível" não aparece', (tester) async {
      await pump(tester);
      await openShortcuts(tester, 'Atletas');

      expect(find.text('Buscar atleta'), findsOneWidget);
      expect(find.text('Do meu nível'), findsNothing);
    });
  });

  testWidgets('só lê a prévia quando a aba aparece', (tester) async {
    var reads = 0;
    final index = ValueNotifier(0);
    addTearDown(index.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: hubPeopleOverrides(
          athletes: () async {
            reads++;
            return fiveAthletes;
          },
        ),
        child: MaterialApp(
          home: Scaffold(
            body: ValueListenableBuilder(
              valueListenable: index,
              builder: (_, value, _) => IndexedStack(
                index: value,
                children: const [Text('início'), Center(child: tile)],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(reads, 0);

    index.value = 1;
    await tester.pump();
    await tester.pump();
    expect(reads, 1);

    index.value = 0;
    await tester.pump();
    index.value = 1;
    await tester.pump();
    expect(reads, 1);
  });
}
