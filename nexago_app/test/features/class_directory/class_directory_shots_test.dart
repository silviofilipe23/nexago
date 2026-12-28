import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/class_directory/application/class_directory_providers.dart';
import 'package:nexago_app/features/class_directory/domain/class_directory_logic.dart';

import 'class_directory_test_support.dart';

/// Só gera imagem, para comparar com o desenho a olho:
///
/// `CLASS_DIRECTORY_SHOTS=/caminho flutter test <este arquivo>`
void main() {
  final outDir = Platform.environment['CLASS_DIRECTORY_SHOTS'];

  setUpAll(loadClassDirectoryFonts);

  Future<void> save(WidgetTester tester, String name) async {
    // Sem isto as fotos saem em branco: no teste elas não decodificam sós.
    await tester.runAsync(() async {
      for (final element in find.byType(Image).evaluate()) {
        await precacheImage((element.widget as Image).image, element);
      }
    });
    await tester.pump(const Duration(milliseconds: 400));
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
    Brightness brightness = Brightness.dark,
    Size size = const Size(390, 844),
    EdgeInsets safeArea = const EdgeInsets.only(top: 59, bottom: 34),
    double textScale = 1,
    double scroll = 0,
    bool withOpening = false,
    Future<void> Function(WidgetTester tester)? act,
  }) {
    testWidgets(name, skip: outDir == null, (tester) async {
      // O teste desenha sombra como mancha dura; aqui interessa a de verdade.
      debugDisableShadows = false;
      final container = await pumpClassDirectory(
        tester,
        brightness: brightness,
        size: size,
        safeArea: safeArea,
        textScale: textScale,
      );
      if (withOpening) {
        container.read(classDirectoryFiltersProvider.notifier).state =
            const DirectoryFilters(withOpening: true);
      }
      await act?.call(tester);
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      if (scroll != 0) {
        final position = classDirectoryScroll(tester);
        position.jumpTo(scroll.clamp(0, position.maxScrollExtent));
        await tester.pump();
      }
      await save(tester, name);
      debugDisableShadows = true;
    });
  }

  Future<void> openFilters(WidgetTester tester) =>
      tester.tap(find.byKey(const Key('class-directory-filters')));

  // As três cenas do desenho.
  shot('escuro-topo');
  shot('escuro-rolada', withOpening: true, scroll: 415);
  shot('escuro-filtros', act: openFilters);

  shot('claro-topo', brightness: Brightness.light);
  shot(
    'claro-rolada',
    brightness: Brightness.light,
    withOpening: true,
    scroll: 415,
  );
  shot('claro-filtros', brightness: Brightness.light, act: openFilters);
  for (final (theme, brightness) in [
    ('escuro', Brightness.dark),
    ('claro', Brightness.light),
  ]) {
    shot('$theme-meio-da-transicao', brightness: brightness, scroll: 60);
    shot('$theme-encostando', brightness: brightness, scroll: 100);
  }
  shot('escuro-fim', scroll: 5000);
  shot(
    'filtros-com-distancia',
    act: (tester) async {
      await openFilters(tester);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('7 km'));
    },
  );
  shot('fonte-130', textScale: 1.3);
  shot('fonte-130-rolada', textScale: 1.3, scroll: 500);
  shot('tela-320', size: const Size(320, 568));
  shot('tela-320-fonte-200', size: const Size(320, 568), textScale: 2);
  shot(
    'tela-320-fonte-200-rolada',
    size: const Size(320, 568),
    textScale: 2,
    scroll: 560,
  );
  shot(
    'tela-320-fonte-200-filtros',
    size: const Size(320, 568),
    textScale: 2,
    act: openFilters,
  );
  shot('tablet', size: const Size(834, 1194));
  shot('tablet-claro',
      size: const Size(834, 1194), brightness: Brightness.light);
  const landscape = EdgeInsets.fromLTRB(59, 0, 59, 21);
  shot('celular-deitado', size: const Size(844, 390), safeArea: landscape);
  shot(
    'celular-deitado-rolada',
    size: const Size(844, 390),
    safeArea: landscape,
    scroll: 400,
  );
}
