// Renderiza as telas da retrospectiva (dados fictícios dos testes) em PNG
// 1080×1920 para as artes do blog. Fica fora da suíte: para rodar, copie para
// nexago_app/test/_blog_render/ e
//   RECAP_OUT=/caminho/de/saida flutter test test/_blog_render/year_recap_render_test.dart
// Depois reduza para 720×1280 em webp (telas/) e apague a cópia.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/year_recap/domain/year_recap_slides.dart';
import 'package:nexago_app/features/year_recap/presentation/widgets/year_recap_atoms.dart';
import 'package:nexago_app/features/year_recap/presentation/widgets/year_recap_slide_art.dart';

import '../features/year_recap/year_recap_fixtures.dart';

Future<void> _font(String family, List<String> assets) async {
  final loader = FontLoader(family);
  for (final a in assets) {
    loader.addFont(rootBundle.load(a));
  }
  await loader.load();
}

void main() {
  final out = Platform.environment['RECAP_OUT']!;

  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
    await _font('Sora', ['assets/fonts/Sora/Sora-Variable.ttf']);
    await _font('JetBrains Mono', [
      'assets/fonts/JetBrainsMono/JetBrainsMono-Regular.ttf',
      'assets/fonts/JetBrainsMono/JetBrainsMono-Medium.ttf',
      'assets/fonts/JetBrainsMono/JetBrainsMono-SemiBold.ttf',
      'assets/fonts/JetBrainsMono/JetBrainsMono-Bold.ttf',
      'assets/fonts/JetBrainsMono/JetBrainsMono-ExtraBold.ttf',
    ]);
    await _font('Inter', ['assets/fonts/Inter/Inter-SemiBold.ttf']);
    try {
      await _font('MaterialIcons', ['fonts/MaterialIcons-Regular.otf']);
    } on Object catch (_) {}
  });

  final bundle = bundleOf(fullRecapResponse());
  for (final slide in yearRecapSlides(bundle.recap)) {
    testWidgets('render ${slide.name}', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final key = GlobalKey();
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark,
        home: Center(
          child: RepaintBoundary(
            key: key,
            child: SizedBox.fromSize(
              size: YearRecapArt.size,
              child: YearRecapSlideArt(slide: slide, bundle: bundle),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 3);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$out/${slide.index}-${slide.name}.png')
            .writeAsBytesSync(data!.buffer.asUint8List());
      });
    });
  }
}
