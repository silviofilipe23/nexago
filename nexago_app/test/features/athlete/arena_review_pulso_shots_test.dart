import 'dart:io';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/arena_review.dart';
import 'package:nexago_app/features/athlete/presentation/arena_review_page.dart';

import '../class_directory/class_directory_test_support.dart'
    show loadClassDirectoryFonts;
import 'arena_review_test_support.dart';

/// Só gera imagem, para comparar com o desenho a olho:
///
/// `ARENA_REVIEW_SHOTS=/caminho flutter test <este arquivo>`
///
/// `ARENA_REVIEW_COVERS=/pasta` põe `volei_praia.webp` e `beach_tennis.webp` de
/// capa; sem ela, só as luzes.
void main() {
  final outDir = Platform.environment['ARENA_REVIEW_SHOTS'];
  final covers = Platform.environment['ARENA_REVIEW_COVERS'];

  setUpAll(loadClassDirectoryFonts);

  String? coverUrl(String file) =>
      covers == null ? null : 'https://fotos.test/$file';

  final cfc = PendingArenaReview(
    bookingId: 'b1',
    arenaId: 'a1',
    arenaName: 'Arena CFC',
    courtName: 'Quadra 2',
    dateRaw: '2026-12-26',
    startTime: '18:00',
    endTime: '19:00',
    coverUrl: coverUrl('volei_praia.webp'),
  );
  final bpz = PendingArenaReview(
    bookingId: 'b2',
    arenaId: 'a2',
    arenaName: 'Arena Beach Point Zona Sul',
    courtName: 'Quadra Central 1',
    dateRaw: '2026-12-24',
    startTime: '20:00',
    endTime: '21:30',
    coverUrl: coverUrl('beach_tennis.webp'),
  );
  const noCover = PendingArenaReview(
    bookingId: 'b3',
    arenaId: 'a3',
    arenaName: 'Arena CFC',
    courtName: 'Quadra 2',
    dateRaw: '2026-12-26',
    startTime: '18:00',
    endTime: '19:00',
  );

  /// Põe a foto do disco no cache, no lugar da que viria da rede.
  Future<void> seedCover(WidgetTester tester, PendingArenaReview target) =>
      tester.runAsync(() async {
        final url = target.coverUrl;
        if (url == null) return;
        final file = File('$covers/${url.split('/').last}');
        final codec = await ui.instantiateImageCodec(await file.readAsBytes());
        final image = (await codec.getNextFrame()).image;
        PaintingBinding.instance.imageCache.putIfAbsent(
          CachedNetworkImageProvider(url),
          () => OneFrameImageStreamCompleter(
            Future.value(ImageInfo(image: image)),
          ),
        );
      });

  Future<void> save(WidgetTester tester, String name) async {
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
    PendingArenaReview? target,
    int? rating,
    Size size = const Size(390, 844),
    EdgeInsets safeArea = const EdgeInsets.only(top: 59, bottom: 34),
    double textScale = 1,
    Brightness brightness = Brightness.dark,
    Future<void> Function(WidgetTester tester)? act,
  }) {
    testWidgets(name, skip: outDir == null, (tester) async {
      // O teste desenha sombra como mancha dura; aqui interessa a de verdade.
      debugDisableShadows = false;
      final booking = target ?? cfc;
      await seedCover(tester, booking);
      await pumpReview(
        tester,
        review: ArenaReviewForm(target: booking, initialRating: rating),
        size: size,
        safeArea: safeArea,
        textScale: textScale,
        brightness: brightness,
      );
      await act?.call(tester);
      expect(tester.takeException(), isNull);
      await save(tester, name);
      debugDisableShadows = true;
    });
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await settleReview(tester);
  }

  Future<void> praise(WidgetTester tester) async {
    await tapText(tester, 'Areia fofa e limpa');
    await tapText(tester, 'Iluminação');
    await tapReviewKey(tester, 'arena-review-on-time-yes');
  }

  Future<void> write(WidgetTester tester) async {
    await tapReviewKey(tester, 'arena-review-comment-toggle');
    await tester.enterText(
      find.byKey(const ValueKey('arena-review-comment')),
      'A quadra só foi liberada 15 minutos depois do horário e metade dos '
      'refletores estava apagada.',
    );
    await settleReview(tester);
  }

  Future<void> complain(WidgetTester tester) async {
    await tapText(tester, 'Areia dura ou com pedras');
    await tapText(tester, 'Iluminação fraca');
    await tapReviewKey(tester, 'arena-review-on-time-late');
    await write(tester);
    await tapReviewKey(tester, 'arena-review-comment-done');
  }

  Future<void> send(WidgetTester tester) =>
      tapReviewKey(tester, 'arena-review-submit');

  // As cenas do desenho.
  shot('1-abrir');
  shot('2-nota-5', rating: 5, act: praise);
  shot('3-nota-2', target: bpz, rating: 2, act: complain);
  shot(
    '4-enviada-nota-5',
    rating: 5,
    act: (tester) async {
      await praise(tester);
      await send(tester);
    },
  );
  shot('5-enviada-nota-2', target: bpz, rating: 2, act: send);
  shot(
    '6-teclado',
    target: bpz,
    rating: 2,
    act: (tester) async {
      setReviewKeyboard(tester, 336);
      await write(tester);
    },
  );
  shot('7-tema-claro', rating: 5, brightness: Brightness.light, act: praise);

  const low = Size(375, 667);
  const lowSafe = EdgeInsets.only(top: 20);
  shot('8-375x667-abrir', size: low, safeArea: lowSafe);
  shot('8-375x667', size: low, safeArea: lowSafe, rating: 5, act: praise);
  shot(
    '8-375x667-enviada',
    size: low,
    safeArea: lowSafe,
    rating: 5,
    act: send,
  );
  shot(
    '8-375x667-teclado',
    target: bpz,
    size: low,
    safeArea: lowSafe,
    rating: 2,
    act: (tester) async {
      setReviewKeyboard(tester, 260);
      await write(tester);
    },
  );

  // Fora do desenho.
  shot('sem-capa', target: noCover);
  shot('sem-capa-nota-5', target: noCover, rating: 5);
  shot('nota-3', rating: 3);
  shot('nome-longo-abrir', target: bpz);
  shot(
    'arrastando',
    rating: 5,
    act: (tester) async {
      final finger = await tester.startGesture(
        tester.getCenter(reviewStar(5)),
      );
      await finger.moveTo(tester.getCenter(reviewStar(2)) + const Offset(9, 0));
      await settleReview(tester);
    },
  );
  shot('fonte-130', target: bpz, rating: 2, textScale: 1.3);
  shot('fonte-130-enviada', rating: 5, textScale: 1.3, act: send);
  shot('fonte-130-abrir', target: bpz, textScale: 1.3);
  shot('tela-320', size: const Size(320, 568), safeArea: lowSafe, rating: 5);
  shot(
    'deitado-teclado',
    rating: 5,
    size: const Size(844, 390),
    safeArea: const EdgeInsets.only(bottom: 21),
    act: (tester) async {
      await tester.ensureVisible(
        find.byKey(const ValueKey('arena-review-comment-toggle')),
      );
      await settleReview(tester);
      setReviewKeyboard(tester, 160);
      await write(tester);
    },
  );
  shot(
    'tablet',
    size: const Size(834, 1194),
    safeArea: const EdgeInsets.only(top: 24, bottom: 20),
    rating: 5,
  );
}
