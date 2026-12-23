import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_grid.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_grid_rows.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_open_tile.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_reveal.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_slot_tile.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_team_tile.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/tournament_enrolled/album_tile_surface.dart';

import 'album_grid_test_support.dart';

Finder tileOf(String registrationId) => find.byWidgetPredicate(
  (widget) =>
      (widget is AlbumTeamTile &&
          widget.tile.registrationId == registrationId) ||
      (widget is AlbumOpenTile && widget.tile.registrationId == registrationId),
);

/// Onde o bloco aparece agora, contando a animação.
Offset paintedAt(WidgetTester tester, String registrationId) => tester
    .renderObject<RenderAlbumTileSurface>(
      find.descendant(
        of: tileOf(registrationId),
        matching: find.byType(AlbumTileSurface),
      ),
    )
    .currentFrame
    .origin;

void main() {
  setUpAll(loadAlbumFonts);

  Future<void> pumpGrid(WidgetTester tester, Widget host) async {
    await tester.pumpWidget(albumApp(host));
    await tester.pump(const Duration(seconds: 1));
  }

  group('linhas', () {
    test('o próximo item estreito preenche o buraco antes do largo', () {
      final rows = packAlbumRows(
        count: 5,
        columns: 2,
        isWide: (order) => order == 1,
      );

      expect(
        [
          for (final row in rows) [for (final cell in row) cell.order],
        ],
        [
          [0, 2],
          [1],
          [3, 4],
        ],
      );
    });

    test('ganha colunas em tela larga e fica em duas no telefone', () {
      expect(AlbumGridLayout.tileColumns(360), 2);
      expect(AlbumGridLayout.tileColumns(430), 2);
      expect(AlbumGridLayout.tileColumns(820), greaterThan(2));
      // A coluna de leitura (720) menos a margem da tela dos dois lados.
      expect(AlbumGridLayout.contentWidth(820), 680);
    });
  });

  group('abrir e fechar', () {
    testWidgets('tocar abre no lugar, na largura toda', (tester) async {
      useScreen(tester);
      await pumpGrid(tester, GridHost(category: femIniciante));

      await tester.tap(find.text('Tati Melo'));
      await tester.pumpAndSettle();

      expect(hostOf(tester).open, tatiAndNina.registrationId);
      expect(tester.getSize(find.byType(AlbumOpenTile)).width, 350);
      expect(find.text('Tati e Nina'), findsOneWidget);
      expect(find.text(aparecida), findsOneWidget);
    });

    testWidgets('tocar em outro deixa só ele aberto', (tester) async {
      useScreen(tester, height: 1600);
      await pumpGrid(tester, GridHost(category: femIniciante));

      await tester.tap(find.text('Tati Melo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('As Sacadoras'));
      await tester.pumpAndSettle();

      expect(find.byType(AlbumOpenTile), findsOneWidget);
      expect(find.text('Tati e Nina'), findsNothing);
      expect(hostOf(tester).open, sacadoras.registrationId);
    });

    testWidgets('o X fecha', (tester) async {
      useScreen(tester);
      await pumpGrid(
        tester,
        GridHost(
          category: femIniciante,
          initiallyOpen: carolAndDani.registrationId,
        ),
      );

      await tester.tap(find.bySemanticsLabel('Fechar'));
      await tester.pumpAndSettle();

      expect(hostOf(tester).toggled, [carolAndDani.registrationId]);
      expect(find.byType(AlbumOpenTile), findsNothing);
    });

    testWidgets('individual não abre: vai ao perfil do atleta', (tester) async {
      useScreen(tester);
      await pumpGrid(tester, GridHost(category: rainha));

      await tester.tap(find.text('Tati Melo'));
      await tester.pumpAndSettle();

      expect(hostOf(tester).people, [uidOf('Tati Melo')]);
      expect(hostOf(tester).toggled, isEmpty);
      expect(find.byType(AlbumOpenTile), findsNothing);
    });

    testWidgets('a vaga tocada chega inteira ao pai', (tester) async {
      useScreen(tester, height: 1600);
      await pumpGrid(tester, GridHost(category: mascIntermediario));

      await tester.tap(find.text('Entrar nesta vaga').first);

      expect(hostOf(tester).slots, [enterSlot]);
    });
  });

  group('layout', () {
    testWidgets('a inscrição de quem olha ocupa a largura toda', (
      tester,
    ) async {
      useScreen(tester);
      await pumpGrid(tester, GridHost(category: femIniciante));

      expect(tester.getSize(tileOf(biaAndLu.registrationId)).width, 350);
      expect(tester.getSize(tileOf(carolAndDani.registrationId)).width, 171);
    });

    testWidgets('blocos da mesma linha têm a mesma altura', (tester) async {
      useScreen(tester, height: 1800);
      await pumpGrid(tester, GridHost(category: femIniciante));

      // As Sacadoras tem três linhas de texto; Lara e Clara, duas.
      final tall = tester.getSize(tileOf(sacadoras.registrationId));
      final short = tester.getSize(tileOf('reg-lara-pires'));
      expect(
        tester.getTopLeft(tileOf(sacadoras.registrationId)).dy,
        tester.getTopLeft(tileOf('reg-lara-pires')).dy,
      );
      expect(short.height, tall.height);
    });

    testWidgets('vaga única em bloco e categoria vazia ocupam a linha', (
      tester,
    ) async {
      useScreen(tester);
      await pumpGrid(
        tester,
        GridHost(category: category(slots: const [bundleSlot])),
      );
      expect(tester.getSize(find.byType(AlbumSlotTile)).width, 350);

      await pumpGrid(
        tester,
        GridHost(
          category: category(id: 'vazia', slots: const [emptySlot]),
        ),
      );
      final size = tester.getSize(find.byType(AlbumSlotTile));
      expect(size.width, 350);
      expect(size.height, greaterThanOrEqualTo(300));
    });

    for (final width in [360.0, 390.0, 820.0]) {
      for (final scale in [1.0, 1.3]) {
        testWidgets('não estoura em $width com fonte $scale', (tester) async {
          useScreen(tester, width: width, height: 3000, systemTextScale: scale);
          for (final (sample, open) in [
            (femIniciante, longNames.registrationId),
            (mascIntermediario, null),
            (quarteto, sacadasDoCerrado.registrationId),
            (rainha, null),
            (
              category(
                id: 'vagas',
                tiles: [longNames],
                slots: const [reservedSlot, bundleSlot, emptySlot],
              ),
              null,
            ),
            for (final size in [3, 5, 6])
              (
                category(
                  id: 'equipe-$size',
                  teamSize: size,
                  tiles: [
                    entry([
                      for (final name in _roster.take(size)) person(name),
                    ], team: 'Associação Recreativa'),
                  ],
                  slots: const [enterSlot],
                ),
                'reg-associação-recreativa',
              ),
          ]) {
            await tester.pumpWidget(
              albumApp(
                GridHost(
                  key: ValueKey(sample.id),
                  category: sample,
                  initiallyOpen: open,
                ),
              ),
            );
            await tester.pump(const Duration(seconds: 1));
            expect(tester.takeException(), isNull, reason: sample.id);
          }
        });
      }
    }
  });

  group('movimento', () {
    testWidgets('os vizinhos saem do lugar antigo e chegam ao novo', (
      tester,
    ) async {
      useScreen(tester);
      await pumpGrid(tester, GridHost(category: femIniciante));
      final before = paintedAt(tester, tatiAndNina.registrationId);

      await tester.tap(find.text('Carol Nunes'));
      await tester.pump();
      final first = paintedAt(tester, tatiAndNina.registrationId);
      await tester.pump(const Duration(milliseconds: 60));
      final middle = paintedAt(tester, tatiAndNina.registrationId);
      await tester.pump(const Duration(milliseconds: 400));
      final end = paintedAt(tester, tatiAndNina.registrationId);

      expect(first, offsetMoreOrLessEquals(before, epsilon: 0.5));
      expect(middle.dy, inExclusiveRange(before.dy, end.dy));
      expect(end, tester.getTopLeft(tileOf(tatiAndNina.registrationId)));
    });

    testWidgets('sem animações, troca seco', (tester) async {
      useScreen(tester);
      await tester.pumpWidget(
        albumApp(GridHost(category: femIniciante), reduceMotion: true),
      );
      expect(tester.hasRunningAnimations, isFalse);

      await tester.tap(find.text('Carol Nunes'));
      await tester.pump();

      expect(
        paintedAt(tester, tatiAndNina.registrationId),
        tester.getTopLeft(tileOf(tatiAndNina.registrationId)),
      );
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('trocar de categoria faz os blocos entrarem de novo', (
      tester,
    ) async {
      useScreen(tester);
      await pumpGrid(tester, GridHost(category: femIniciante));
      expect(entranceOf(tester, 'Carol Nunes'), 1);

      await tester.pumpWidget(albumApp(GridHost(category: mascIntermediario)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      expect(
        entranceOf(tester, 'Léo Antunes'),
        greaterThan(entranceOf(tester, 'Davi Reis')),
      );

      await tester.pump(const Duration(seconds: 1));
      expect(entranceOf(tester, 'Davi Reis'), 1);
    });

    testWidgets('com 120 inscrições só monta o que está perto da tela', (
      tester,
    ) async {
      useScreen(tester);
      await pumpGrid(tester, GridHost(category: _huge));
      final mounted = find.byType(AlbumTeamTile).evaluate().length;
      expect(mounted, lessThan(30));

      await tester.tap(find.text('Atleta 3'));
      await tester.pumpAndSettle();

      expect(find.byType(AlbumOpenTile), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('interromper no meio não dá salto', (tester) async {
      useScreen(tester);
      await pumpGrid(tester, GridHost(category: femIniciante));

      await tester.tap(find.text('Carol Nunes'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final before = paintedAt(tester, tatiAndNina.registrationId);
      hostOf(tester).toggle(carolAndDani.registrationId);
      await tester.pump();

      expect(
        paintedAt(tester, tatiAndNina.registrationId),
        offsetMoreOrLessEquals(before, epsilon: 0.5),
      );
      await tester.pumpAndSettle();
    });
  });

  group('rolar até o bloco aberto', () {
    testWidgets('acha o bloco que a lista ainda não montou', (tester) async {
      useScreen(tester);
      final controller = ScrollController();
      addTearDown(controller.dispose);
      final key = GlobalKey();
      await pumpGrid(
        tester,
        GridHost(
          category: _huge,
          initiallyOpen: _huge.tiles[90].registrationId,
          controller: controller,
          openTileKey: key,
        ),
      );
      expect(key.currentContext, isNull);

      var done = false;
      revealAlbumTile(
        controller: controller,
        tileKey: key,
        isStillWanted: () => true,
        topInset: 64,
        bottomInset: 140,
      ).whenComplete(() => done = true);
      for (var i = 0; i < 80 && !done; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      expect(done, isTrue);
      final rect = tester.getRect(find.byType(AlbumOpenTile));
      expect(rect.top, greaterThanOrEqualTo(64));
      expect(rect.bottom, lessThanOrEqualTo(844 - 140));
    });

    testWidgets('não rola quando ele já cabe inteiro', (tester) async {
      useScreen(tester);
      final controller = ScrollController();
      addTearDown(controller.dispose);
      final key = GlobalKey();
      await pumpGrid(
        tester,
        GridHost(
          category: femIniciante,
          initiallyOpen: carolAndDani.registrationId,
          controller: controller,
          openTileKey: key,
        ),
      );

      await revealAlbumTile(
        controller: controller,
        tileKey: key,
        isStillWanted: () => true,
      );

      expect(controller.offset, 0);
    });
  });

  testWidgets('a chave do bloco aberto passa de um bloco a outro', (
    tester,
  ) async {
    useScreen(tester, height: 1600);
    final key = GlobalKey();
    await pumpGrid(tester, GridHost(category: femIniciante, openTileKey: key));

    await tester.tap(find.text('Carol Nunes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('As Sacadoras'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(
      (key.currentWidget! as AlbumOpenTile).tile.registrationId,
      sacadoras.registrationId,
    );
    expect(find.byType(AlbumGrid), findsOneWidget);
  });
}

const _roster = [
  'Maximiliano Albuquerque',
  'Wellington Nascimento',
  'Ana Carolina Vasconcelos',
  'Ju Paes',
  'Davi Reis',
  'Carol Nunes',
];

final _huge = category(
  id: 'enorme',
  tiles: [
    for (var i = 0; i < 120; i++)
      entry([person('Atleta $i'), person('Parceiro $i')]),
  ],
);
