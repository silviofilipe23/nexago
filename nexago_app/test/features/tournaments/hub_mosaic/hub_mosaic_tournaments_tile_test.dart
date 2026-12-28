import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_colors.dart';
import 'package:nexago_app/features/tournaments/domain/compete_hub_card_labels.dart';
import 'package:nexago_app/features/tournaments/domain/tournament_discovery_models.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_metrics.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_tile.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_tournaments_strip.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/hub_mosaic/hub_mosaic_tournaments_tile.dart';

import '../category_scoreboard/sheet_test_support.dart'
    show loadScoreboardFonts;
import 'hub_mosaic_tournaments_test_support.dart';

final _list = [
  hubTournament('a', name: 'Copa Areia'),
  hubTournament('b', name: 'Open Litoral', liveMatches: 2),
  hubTournament('c', name: 'Circuito Sul'),
];

final _next = find.byIcon(Icons.chevron_right_rounded);
final _previous = find.byIcon(Icons.chevron_left_rounded);

Future<void> _pump(
  WidgetTester tester, {
  List<DiscoveryTournament>? list,
  Stream<List<DiscoveryTournament>>? stream,
  HubMosaicDensity density = HubMosaicDensity.regular,
  Brightness brightness = Brightness.dark,
  double textScale = 1,
  double width = 358,
  bool disableAnimations = false,
  ScrollController? listController,
}) async {
  await pumpHubTile(
    tester,
    tile: HubMosaicTournamentsTile(density: density),
    tournaments: stream ?? Stream.value(list ?? _list),
    preview: list ?? (stream == null ? _list : const []),
    brightness: brightness,
    textScale: textScale,
    width: width,
    disableAnimations: disableAnimations,
    listController: listController,
  );
}

HubMosaicTile _tile(WidgetTester tester) =>
    tester.widget(find.byType(HubMosaicTile));

void _runShortcut(WidgetTester tester, String label) =>
    _tile(tester).shortcuts.firstWhere((s) => s.label == label).onTap();

void main() {
  setUpAll(loadScoreboardFonts);

  testWidgets('mostra o número de abertas, o selo ao vivo e a faixa',
      (tester) async {
    await _pump(tester);

    expect(find.text('3'), findsOneWidget);
    expect(find.text('inscrições\nabertas'), findsOneWidget);
    expect(find.text('2 jogos ao vivo'), findsOneWidget);
    expect(find.text('Copa Areia'), findsOneWidget);
    expect(find.text('19 dez · Arena Praia Norte'), findsOneWidget);
    expect(tester.getSize(find.byType(HubMosaicTile)).height, 212);
  });

  testWidgets('sem jogo ao vivo, sem selo', (tester) async {
    await _pump(tester, list: [hubTournament('a')]);

    expect(find.text('inscrição\naberta'), findsOneWidget);
    expect(find.textContaining('ao vivo'), findsNothing);
    // Um torneio só: nada para deslizar.
    expect(_next, findsNothing);
  });

  testWidgets('a compacta põe o número na linha do título', (tester) async {
    await _pump(tester, density: HubMosaicDensity.compact);

    expect(find.text('3'), findsOneWidget);
    expect(find.textContaining('com inscrições abertas'), findsOneWidget);
    expect(tester.getSize(find.byType(HubMosaicTile)).height, 140);
  });

  group('contagem ao vivo na compacta', () {
    bool isCut(WidgetTester tester, String text) => tester
        .renderObject<RenderParagraph>(
          find.descendant(
            of: find.text(text),
            matching: find.byType(RichText),
          ),
        )
        .didExceedMaxLines;

    Future<void> pumpAt(
      WidgetTester tester, {
      required double width,
      double textScale = 1,
      int open = 3,
    }) =>
        _pump(
          tester,
          density: HubMosaicDensity.compact,
          width: width,
          textScale: textScale,
          list: [
            hubTournament('0', liveMatches: 2),
            for (var i = 1; i < open; i++) hubTournament('$i'),
          ],
        );

    testWidgets('por extenso quando cabe', (tester) async {
      await pumpAt(tester, width: 358);
      expect(isCut(tester, '2 jogos ao vivo'), isFalse);
      expect(isCut(tester, 'com inscrições abertas'), isFalse);
    });

    testWidgets('em 328 pt encurta em vez de cortar', (tester) async {
      await pumpAt(tester, width: 328, open: 12);
      expect(find.text('2 jogos ao vivo'), findsNothing);
      expect(isCut(tester, '2 ao vivo'), isFalse);
      expect(isCut(tester, 'com inscrições abertas'), isFalse);
    });

    testWidgets('em 328 pt com texto 1,3x quem cede é o outro texto',
        (tester) async {
      await pumpAt(tester, width: 328, textScale: 1.3, open: 12);
      expect(tester.takeException(), isNull);
      expect(isCut(tester, '2 ao vivo'), isFalse);
      expect(isCut(tester, 'com inscrições abertas'), isTrue);
    });
  });

  group('sem dado', () {
    testWidgets('carregando segura a altura e o lugar da faixa',
        (tester) async {
      final never = StreamController<List<DiscoveryTournament>>();
      addTearDown(never.close);
      await _pump(tester, stream: never.stream);

      expect(
        find.text(competeHubTournamentsFallbackDescription),
        findsOneWidget,
      );
      expect(find.text(competeHubTournamentsIdleDescription), findsNothing);
      expect(find.text('0'), findsNothing);
      expect(find.byType(HubMosaicTournamentsStripFrame), findsOneWidget);
      expect(tester.getSize(find.byType(HubMosaicTile)).height, 212);
    });

    testWidgets('com erro fica o texto padrão, sem a faixa', (tester) async {
      await _pump(tester, stream: Stream.error(StateError('sem rede')));

      expect(
        find.text(competeHubTournamentsFallbackDescription),
        findsOneWidget,
      );
      expect(find.byType(HubMosaicTournamentsStripFrame), findsNothing);
      expect(tester.getSize(find.byType(HubMosaicTile)).height, 212);
    });

    testWidgets('vazio diz calendário e resultados, sem a faixa',
        (tester) async {
      for (final density in HubMosaicDensity.values) {
        await _pump(tester, list: const [], density: density);
        expect(
          find.text(competeHubTournamentsIdleDescription),
          findsOneWidget,
        );
        expect(find.byType(HubMosaicTournamentsStripFrame), findsNothing);
      }
    });
  });

  group('faixa', () {
    testWidgets('as setas andam e param nas pontas', (tester) async {
      await _pump(tester);

      await tester.tap(_previous);
      await tester.pumpAndSettle();
      expect(find.text('Copa Areia').hitTestable(), findsOneWidget);

      await tester.tap(_next);
      await tester.pumpAndSettle();
      expect(find.text('Open Litoral').hitTestable(), findsOneWidget);
      expect(find.text('AO VIVO · VÔLEI DE PRAIA'), findsOneWidget);

      await tester.tap(_next);
      await tester.pumpAndSettle();
      await tester.tap(_next);
      await tester.pumpAndSettle();
      expect(find.text('Circuito Sul').hitTestable(), findsOneWidget);
    });

    testWidgets('com movimento reduzido a troca é seca', (tester) async {
      await _pump(tester, disableAnimations: true);

      await tester.tap(_next);
      await tester.pump();
      await tester.pump();
      expect(find.text('Open Litoral').hitTestable(), findsOneWidget);
      expect(find.text('Copa Areia'), findsNothing);
    });

    testWidgets('arrasto de lado troca o torneio e não rola a tela',
        (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await _pump(tester, listController: controller);

      await tester.drag(find.text('Copa Areia'), const Offset(-220, 0));
      await tester.pumpAndSettle();

      expect(find.text('Open Litoral').hitTestable(), findsOneWidget);
      expect(controller.offset, 0);
    });

    testWidgets('arrasto na vertical sobre a faixa rola a tela',
        (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await _pump(tester, listController: controller);

      await tester.drag(find.text('Copa Areia'), const Offset(0, -90));
      await tester.pumpAndSettle();

      expect(controller.offset, greaterThan(0));
      expect(find.text('Copa Areia'), findsOneWidget);
    });

    testWidgets('a rolagem da faixa não chega a quem escuta a tela',
        (tester) async {
      final axes = <Axis>{};
      await pumpHubTile(
        tester,
        tile: NotificationListener<ScrollNotification>(
          onNotification: (n) {
            axes.add(n.metrics.axis);
            return false;
          },
          child: const HubMosaicTournamentsTile(),
        ),
        tournaments: Stream.value(_list),
        preview: _list,
      );

      await tester.tap(_next);
      await tester.pumpAndSettle();
      expect(axes, isEmpty);
    });
  });

  testWidgets('quando a ordem muda, a faixa continua no mesmo torneio',
      (tester) async {
    Future<void> pumpStrip(List<DiscoveryTournament> list) => tester.pumpWidget(
          MaterialApp(
            home: Center(
              child: SizedBox(
                width: 342,
                height: 80,
                child: HubMosaicTournamentsStrip(
                  items: [for (final t in list) hubItem(t)],
                  onOpen: (_) {},
                ),
              ),
            ),
          ),
        );

    await pumpStrip(_list);
    await tester.tap(_next);
    await tester.pumpAndSettle();
    expect(find.text('Open Litoral').hitTestable(), findsOneWidget);

    await pumpStrip([_list[1], _list[0], _list[2]]);
    await tester.pumpAndSettle();
    expect(find.text('Open Litoral').hitTestable(), findsOneWidget);

    await pumpStrip([_list[0]]);
    await tester.pumpAndSettle();
    expect(find.text('Copa Areia').hitTestable(), findsOneWidget);
  });

  group('destinos', () {
    testWidgets('tocar no torneio abre o detalhe dele', (tester) async {
      await _pump(tester);
      await tester.tap(_next);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Litoral'));
      await tester.pumpAndSettle();
      expect(find.text('rota /torneios/b'), findsOneWidget);
    });

    testWidgets('tocar no resto da peça abre a lista', (tester) async {
      await _pump(tester);
      await tester.tap(find.text('inscrições\nabertas'));
      await tester.pumpAndSettle();
      expect(find.text('rota /competir/torneios'), findsOneWidget);
    });

    for (final (label, uri) in [
      ('Ao vivo agora', '/torneios/b'),
      ('Meus torneios', '/competir/meus-torneios'),
      ('Buscar torneio ou liga', '/competir/torneios?search=1'),
    ]) {
      testWidgets('atalho $label', (tester) async {
        await _pump(tester);
        _runShortcut(tester, label);
        await tester.pumpAndSettle();
        expect(find.text('rota $uri'), findsOneWidget);
      });
    }

    testWidgets('sem jogo ao vivo, o atalho ao vivo some', (tester) async {
      await _pump(tester, list: [hubTournament('a')]);
      expect(
        _tile(tester).shortcuts.map((s) => s.label),
        ['Meus torneios', 'Buscar torneio ou liga'],
      );
    });
  });

  testWidgets('lida como um botão só, com o dado', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester);
    expect(
      find.bySemanticsLabel(
        'Torneios e ligas. 3 com inscrições abertas, 2 jogos ao vivo',
      ),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('tema claro: texto escuro na faixa, branco na foto',
      (tester) async {
    await _pump(tester, brightness: Brightness.light);

    Color colorOf(String text) =>
        tester.widget<Text>(find.text(text)).style!.color!;
    expect(colorOf('Copa Areia').computeLuminance(), lessThan(0.1));
    expect(colorOf('3'), AppColors.white);
  });

  for (final density in HubMosaicDensity.values) {
    for (final width in [288.0, 358.0]) {
      testWidgets('texto 1,3x cabe em $width (${density.name})',
          (tester) async {
        await _pump(
          tester,
          density: density,
          width: width,
          textScale: 1.3,
          list: [
            for (var i = 0; i < 14; i++)
              hubTournament(
                '$i',
                name: 'Circuito de nome muito comprido que não cabe na faixa',
                location: 'Arena de nome também muito comprido',
                liveMatches: 1,
              ),
          ],
        );
        expect(tester.takeException(), isNull);
      });
    }
  }
}
