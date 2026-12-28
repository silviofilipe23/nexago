import 'dart:io';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'club_session_test_support.dart';

/// Só gera imagem, para comparar com o desenho a olho:
///
/// `CLUB_SESSION_SHOTS=/saida flutter test <este arquivo>`
///
/// Com `CLUB_SESSION_COVER=/foto.webp` sai também a tela com capa da arena.
void main() {
  final outDir = Platform.environment['CLUB_SESSION_SHOTS'];
  final coverPath = Platform.environment['CLUB_SESSION_COVER'];

  setUpAll(setUpClubSessionTests);

  Future<void> save(WidgetTester tester, String name) async {
    // Sem isto a arte reserva sai em branco: no teste ela não decodifica só.
    await tester.runAsync(() async {
      for (final element in find.byType(Image).evaluate()) {
        final image = (element.widget as Image).image;
        if (image is AssetImage || image is ResizeImage) {
          await precacheImage(image, element);
        }
      }
    });
    await tester.pump(const Duration(milliseconds: 16));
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
    String name,
    Future<void> Function(ClubSessionHarness page) scene, {
    bool skip = false,
  }) {
    testWidgets(name, skip: outDir == null || skip, (tester) async {
      // O teste troca as sombras por formas cheias: aqui elas são o desenho.
      debugDisableShadows = false;
      try {
        await scene(ClubSessionHarness(tester));
        await save(tester, name);
      } finally {
        debugDisableShadows = true;
      }
    });
  }

  Future<void> scrollTo(ClubSessionHarness page, double offset) async {
    page.scroll.jumpTo(offset.clamp(0, page.scroll.maxScrollExtent));
    await page.settle(300);
  }

  shot('aberta', (page) => page.openAvailable());
  shot('na-lista', (page) => page.openInList());
  shot('lotada', (page) => page.openFull());
  shot('fim', (page) async {
    await page.openAvailable();
    await scrollTo(page, 9999);
  });
  shot('meio-da-rolagem', (page) async {
    await page.openAvailable();
    await scrollTo(page, 24);
  });
  shot('balao', (page) async {
    await page.openAvailable();
    await page.tapSlot(3);
  });
  shot('balao-acima', (page) async {
    await page.openAvailable();
    await page.tapSlot(12);
  });
  shot('folha-sair', (page) async {
    await page.openInList();
    await page.tapText('Sair da lista');
  });
  shot('folha-sair-fora-do-prazo', (page) async {
    await page.openInList(at: DateTime(2026, 12, 26, 17));
    await page.tapText('Sair da lista');
  });
  shot('meu-pix-pendente', (page) => page.openMyPending());
  shot(
    'cancelada',
    (page) => page.open(
      session: testSession(confirmed: 0, pending: 0, status: 'canceled'),
    ),
  );
  shot(
    'vazia',
    (page) => page.open(session: testSession(confirmed: 0, pending: 0)),
  );
  shot('pagar-na-arena', (page) => page.openInList(paymentMethod: 'onsite'));
  shot('claro-aberta', (page) => page.openAvailable(brightness: Brightness.light));
  shot('claro-na-lista', (page) => page.openInList(brightness: Brightness.light));
  shot('claro-lotada', (page) => page.openFull(brightness: Brightness.light));
  shot('claro-fim', (page) async {
    await page.openAvailable(brightness: Brightness.light);
    await scrollTo(page, 9999);
  });
  shot('claro-balao', (page) async {
    await page.openAvailable(brightness: Brightness.light);
    await page.tapSlot(3);
  });
  shot('claro-folha-sair', (page) async {
    await page.openInList(brightness: Brightness.light);
    await page.tapText('Sair da lista');
  });

  Future<void> openForty(ClubSessionHarness page) => page.open(
        session: testSession(capacity: 40, confirmed: 27, pending: 2),
        list: [
          for (var i = 0; i < 27; i++)
            testParticipant(
              [...testNames, ...testLateNames][i % 16],
              id: 'atleta-$i',
            ),
          testParticipant('Nico', status: 'pending_payment'),
          testParticipant('Vini', status: 'pending_payment'),
        ],
      );
  shot('capacidade-40', openForty);
  shot('capacidade-40-fim', (page) async {
    await openForty(page);
    await scrollTo(page, 9999);
  });
  shot('tablet', (page) => page.openAvailable(size: const Size(1024, 1180)));
  shot('tela-320', (page) => page.openAvailable(size: const Size(320, 568)));
  shot('fonte-grande', (page) => page.openInList(textScale: 1.6));
  shot(
    'nome-longo',
    (page) => page.open(
      session: testSession(
        clubName: 'Clubinho Misto Intermediário de Sexta',
        arenaName: 'Arena Beach Tennis Zona Sul de Porto Alegre',
        allowOnsitePayment: false,
        price: 125.5,
      ),
      list: [
        testParticipant('Maria Fernanda Albuquerque'),
        ...testConfirmed.skip(1),
        testPending,
      ],
    ),
  );

  // Quadros da ficha caindo.
  for (final ms in [150, 350, 450, 650, 900]) {
    shot('queda-${ms}ms', (page) async {
      await page.openAvailable();
      page.confirmMe();
      await page.tester.pump();
      await page.tester.pump();
      await page.settle(ms);
    });
  }

  shot('capa-da-arena', skip: coverPath?.isEmpty ?? true, (page) async {
    const url = 'https://fotos.test/capa';
    await page.tester.runAsync(() async {
      final bytes = await File(coverPath!).readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final image = (await codec.getNextFrame()).image;
      PaintingBinding.instance.imageCache.putIfAbsent(
        const CachedNetworkImageProvider(url),
        () => OneFrameImageStreamCompleter(
          Future.value(ImageInfo(image: image)),
        ),
      );
    });
    await page.open(
      session: testSession(),
      list: [...testConfirmed, testPending],
      coverUrl: url,
    );
  });
}
