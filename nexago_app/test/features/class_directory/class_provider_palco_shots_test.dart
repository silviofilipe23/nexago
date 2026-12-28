import 'dart:io';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/class_directory/domain/class_directory.dart';

import 'class_provider_palco_test_support.dart';

/// Só gera imagem, para comparar com o desenho a olho:
///
/// `CLASS_PALCO_SHOTS=/caminho flutter test <este arquivo>`
///
/// `CLASS_PALCO_COVER=/foto.webp` põe a capa da Arena CFC; sem ela, a arte
/// padrão.
void main() {
  final outDir = Platform.environment['CLASS_PALCO_SHOTS'];
  final cover = Platform.environment['CLASS_PALCO_COVER'];

  setUpAll(loadClassDirectoryFonts);

  /// Põe a foto do disco no cache, no lugar da que viria da rede.
  Future<void> seedCover(WidgetTester tester) => tester.runAsync(() async {
        final codec =
            await ui.instantiateImageCodec(await File(cover!).readAsBytes());
        final image = (await codec.getNextFrame()).image;
        PaintingBinding.instance.imageCache.putIfAbsent(
          const CachedNetworkImageProvider(palcoCoverUrl),
          () => OneFrameImageStreamCompleter(
            Future.value(ImageInfo(image: image)),
          ),
        );
      });

  Future<void> save(WidgetTester tester, String name) async {
    // Sem isto as fotos saem em branco: no teste elas não decodificam sós.
    await tester.runAsync(() async {
      for (final element in find.byType(Image).evaluate()) {
        await precacheImage((element.widget as Image).image, element);
      }
    });
    await settlePalco(tester);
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
    ClassProviderDetail? detail,
    Brightness brightness = Brightness.dark,
    Size size = const Size(390, 844),
    EdgeInsets safeArea = const EdgeInsets.only(top: 59, bottom: 34),
    double textScale = 1,
    Future<void> Function(WidgetTester tester)? act,
  }) {
    testWidgets(name, skip: outDir == null, (tester) async {
      // O teste desenha sombra como mancha dura; aqui interessa a de verdade.
      debugDisableShadows = false;
      if (cover != null) await seedCover(tester);
      await pumpPalco(
        tester,
        detail:
            detail ?? palcoCfc(coverUrl: cover == null ? null : palcoCoverUrl),
        brightness: brightness,
        size: size,
        safeArea: safeArea,
        textScale: textScale,
      );
      await act?.call(tester);
      await settlePalco(tester);
      await save(tester, name);
      debugDisableShadows = true;
    });
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(Key(key)));
    await settlePalco(tester);
  }

  Future<void> open(WidgetTester tester) =>
      tapKey(tester, 'class-provider-grab');

  /// Folha cheia, quinta-feira, com a turma avançada escolhida.
  Future<void> thursday(WidgetTester tester) async {
    await open(tester);
    await tapKey(tester, 'class-day-4');
    final position = palcoScroll(tester);
    position.jumpTo(position.pixels + 48);
    await settlePalco(tester);
    await tapKey(tester, 'class-row-t4');
  }

  Future<void> toEnd(WidgetTester tester) async {
    final position = palcoScroll(tester);
    position.jumpTo(position.maxScrollExtent);
  }

  // As cinco cenas do desenho, com os nomes das imagens dele.
  shot('A-1');
  shot('A-2', act: thursday);
  shot(
    'A-2-fim',
    act: (tester) async {
      await thursday(tester);
      await toEnd(tester);
    },
  );
  shot('A-3', detail: palcoSul);
  shot(
    'A-3-turma',
    detail: palcoSul,
    act: (tester) => tapKey(tester, 'class-row-s1'),
  );

  shot(
    'meio-do-caminho',
    act: (tester) async {
      await tester.startGesture(const Offset(195, 500)).then((finger) async {
        await finger.moveBy(const Offset(0, -20));
        await finger.moveBy(const Offset(0, -140));
      });
      await tester.pump();
    },
  );
  shot('claro-A-1', brightness: Brightness.light);
  shot('claro-A-2', brightness: Brightness.light, act: thursday);
  shot(
    'claro-A-2-fim',
    brightness: Brightness.light,
    act: (tester) async {
      await thursday(tester);
      await toEnd(tester);
    },
  );
  shot('claro-A-3', brightness: Brightness.light, detail: palcoSul);
  shot('ct', detail: palcoCenter);
  shot('ct-claro', detail: palcoCenter, brightness: Brightness.light);
  shot('ct-cheia', detail: palcoCenter, act: open);
  shot(
    'ct-fim',
    detail: palcoCenter,
    act: (tester) async {
      await open(tester);
      await toEnd(tester);
    },
  );
  shot('nome-longo', detail: palcoLong);
  shot('nome-longo-cheia', detail: palcoLong, act: open);

  const small = Size(320, 568);
  const smallSafe = EdgeInsets.only(top: 20);
  shot('tela-320', size: small, safeArea: smallSafe);
  shot('fonte-130', textScale: 1.3);
  shot('fonte-130-cheia', textScale: 1.3, act: thursday);
  shot('tela-320-fonte-200', size: small, safeArea: smallSafe, textScale: 2);
  shot(
    'tela-320-fonte-200-rolada',
    size: small,
    safeArea: smallSafe,
    textScale: 2,
    act: (tester) async => palcoScroll(tester).jumpTo(260),
  );
  const tabletSafe = EdgeInsets.only(top: 24, bottom: 20);
  shot('tablet', size: const Size(834, 1194), safeArea: tabletSafe);
  shot(
    'tablet-cheia',
    size: const Size(834, 1194),
    safeArea: tabletSafe,
    act: open,
  );
  const landscape = EdgeInsets.fromLTRB(59, 0, 59, 21);
  shot('deitado', size: const Size(844, 390), safeArea: landscape);
  shot(
    'deitado-rolado',
    size: const Size(844, 390),
    safeArea: landscape,
    act: (tester) async => palcoScroll(tester).jumpTo(120),
  );
}
