import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/arenas/domain/arena_list_item.dart';

import 'favorite_arenas_test_support.dart';

/// Só gera imagem, para comparar com o desenho a olho:
///
/// `FAVORITE_ARENAS_SHOTS=/caminho flutter test <este arquivo>`
void main() {
  final outDir = Platform.environment['FAVORITE_ARENAS_SHOTS'];

  setUpAll(setUpFavoriteArenasTests);

  Future<void> save(WidgetTester tester, String name) async {
    // Sem isto a capa sai em branco: no teste ela não decodifica sozinha.
    await tester.runAsync(() async {
      for (final element in find.byType(Image).evaluate()) {
        await precacheImage((element.widget as Image).image, element);
      }
    });
    await tester.pump();
    final layer = tester.binding.rootElement!.renderObject!.debugLayer;
    final view = tester.binding.renderViews.first;
    await tester.runAsync(() async {
      final image = await (layer! as OffsetLayer).toImage(
        Offset.zero & view.size,
        pixelRatio: 2,
      );
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory(outDir!).create(recursive: true);
      await File('$outDir/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  void shot(
    String name, {
    List<ArenaListItem>? arenas,
    bool withTime = false,
    Brightness brightness = Brightness.dark,
    Size size = const Size(390, 844),
    double textScale = 1,
    Future<void> Function(FavoriteArenasHarness page)? act,
  }) {
    testWidgets(name, skip: outDir == null, (tester) async {
      debugDisableShadows = false;
      useFavoriteArenasScreen(tester, size: size, textScale: textScale);
      final page = FavoriteArenasHarness(tester);
      await page.open(
        arenas: arenas,
        filters: withTime ? tonightAt19() : null,
        brightness: brightness,
      );
      await act?.call(page);
      await save(tester, name);
      debugDisableShadows = true;
    });
  }

  Future<void> openThird(FavoriteArenasHarness page) =>
      page.tapStrip('clube-do-sol');

  shot('lista');
  shot('lista-aberto', act: openThird);
  shot('horario', withTime: true);
  shot('horario-fechado', withTime: true, act: (page) => page.tap(page.handle));
  shot(
    'horario-troca',
    withTime: true,
    act: (page) => page.tapStrip('areia-norte'),
  );
  shot('sem-vaga', withTime: true, act: (page) => page.tapStrip('praia-61'));
  shot('sem-capa', act: (page) => page.tapStrip(greenTintArenaId));
  shot(
    'removida',
    act: (page) async {
      await page.tapStrip(greenTintArenaId);
      await page.tap(page.heart(greenTintArenaId));
    },
  );
  shot('vazio', arenas: const []);
  shot('uma', arenas: [sixArenas[3]]);
  shot('dois', arenas: sixArenas.sublist(2, 4));
  shot('tres', arenas: sixArenas.sublist(1, 4));
  shot('doze', arenas: twelveArenas);
  shot(
    'doze-rolada',
    arenas: twelveArenas,
    act: (page) async {
      await page.tester.dragFrom(const Offset(195, 700), const Offset(0, -260));
      await page.settle();
    },
  );
  shot('doze-aberta', arenas: twelveArenas, act: openThird);
  shot(
    'puxando',
    withTime: true,
    act: (page) async {
      await page.tap(page.handle);
      final gesture = await page.tester.startGesture(
        page.tester.getTopLeft(page.card('clube-do-sol')) +
            const Offset(120, 40),
      );
      await gesture.moveBy(const Offset(0, -20));
      await gesture.moveBy(const Offset(0, -110));
      await page.tester.pump();
    },
  );
  // A meio caminho entre a faixa e o cartão aberto.
  for (final (i, frames) in [4, 8, 13].indexed) {
    shot(
      'abrindo-${i + 1}',
      withTime: true,
      act: (page) async {
        await page.tap(page.handle);
        await page.tester.tapAt(
          page.tester.getTopLeft(page.card('clube-do-sol')) +
              const Offset(120, 34),
        );
        await page.settle(16 * frames);
      },
    );
  }
  final bright = [
    for (final arena in sixArenas)
      testArena(
        arena.id,
        arena.name,
        place: arena.locationLabel,
        sports: arena.courtTypes,
        rating: arena.ratingAverage,
        reviews: arena.reviewsCount,
        cover: whiteCover,
      ),
  ];
  shot('foto-branca', arenas: bright);
  shot('foto-branca-horario', arenas: bright, withTime: true);
  shot('claro-lista', brightness: Brightness.light);
  shot('claro-horario', brightness: Brightness.light, withTime: true);
  shot('claro-vazio', brightness: Brightness.light, arenas: const []);
  shot('fonte-grande', textScale: 1.6);
  shot('fonte-grande-horario', textScale: 1.6, withTime: true);
  shot('tela-320', size: const Size(320, 640));
  shot('tela-320-horario', size: const Size(320, 640), withTime: true);
  shot('tablet', size: const Size(1024, 1180), withTime: true);
  shot(
    'nomes-longos',
    arenas: [
      testArena(
        'longa',
        'Centro Esportivo Areia Dourada Águas Claras',
        place: 'Aparecida de Goiânia, GO',
        sports: [
          'Beach tennis',
          'Vôlei de praia',
          'Futevôlei',
          'Padel',
          'Tênis'
        ],
        rating: 4.8,
        reviews: 1320,
        cover: 'futebol',
      ),
      ...sixArenas.take(3),
    ],
    act: (page) => page.tapStrip('longa'),
  );
}
