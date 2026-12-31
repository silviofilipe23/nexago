import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/features/athlete/onboarding/presentation/widgets/onboarding_credential/onboarding_sport_card.dart';

import 'onboarding_opening_test_support.dart';

/// Só gera imagem, para comparar com o desenho a olho:
///
/// `ONBOARDING_SHOTS=/caminho flutter test <este arquivo>`
void main() {
  final outDir = Platform.environment['ONBOARDING_SHOTS'];

  setUpAll(loadOpeningFonts);

  Future<void> save(WidgetTester tester, String name) async {
    final layer = tester.binding.rootElement?.renderObject?.debugLayer;
    final size = tester.binding.renderViews.first.size;
    if (layer is! OffsetLayer) return;
    await tester.runAsync(() async {
      final image = await layer.toImage(Offset.zero & size, pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (bytes == null) return;
      await File('$outDir/$name.png').writeAsBytes(bytes.buffer.asUint8List());
    });
  }

  void shots(
    String description,
    Future<void> Function(
      WidgetTester tester,
      Future<void> Function(String name) shot,
    ) scene,
  ) {
    testWidgets(description, skip: outDir == null, (tester) async {
      debugDisableShadows = false;
      await scene(tester, (name) => save(tester, name));
      debugDisableShadows = true;
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  }

  Future<void> settle(WidgetTester tester) async {
    await loadOpeningPhotos(tester);
    await advance(tester, 9000, step: 16);
  }

  shots('abrir com nome', (tester, shot) async {
    await pumpOpening(tester);
    await loadOpeningPhotos(tester);
    var now = 0;
    for (final at in [200, 420, 700]) {
      await advance(tester, at - now);
      now = at;
      await shot('queda-$at');
    }
    await advance(tester, 9000, step: 16);
    await shot('abrir');
  });

  shots('sem nome', (tester, shot) async {
    await pumpOpening(tester, accountName: null);
    await settle(tester);
    await shot('sem-nome');
  });

  shots('nome longo', (tester, shot) async {
    await pumpOpening(
      tester,
      accountName: 'Maximiliano José de Albuquerque Vasconcellos',
      sport: 'indoor_volleyball',
      level: 'Intermediário 2',
    );
    await settle(tester);
    await shot('nome-longo-preenchida');
  });

  shots('puxando', (tester, shot) async {
    await pumpOpening(tester);
    await settle(tester);
    final gesture = await pullCredential(tester, 224);
    await advance(tester, 400);
    await shot('puxando');
    await gesture.up();
    for (final at in [80, 160, 240, 320, 480]) {
      await advance(tester, 80);
      await shot('subindo-$at');
    }
  });

  shots('passo 1', (tester, shot) async {
    await pumpOpening(tester);
    await settle(tester);
    await tester.tap(find.text('Começar'));
    await advance(tester, 9000, step: 16);
    await shot('passo1-vazio');
    await tester.tap(find.byType(OnboardingSportCard).first);
    await advance(tester, 330);
    await shot('passo1-picotando');
    await advance(tester, 9000, step: 16);
    await shot('passo1-escolhido');
  });

  shots('tema claro', (tester, shot) async {
    await pumpOpening(tester, mode: ThemeMode.light);
    await settle(tester);
    await shot('claro-abrir');
    final gesture = await pullCredential(tester, 224);
    await advance(tester, 400);
    await shot('claro-puxando');
    await gesture.up();
    await advance(tester, 2000);
    await tester.tap(find.byType(OnboardingSportCard).first);
    await advance(tester, 9000, step: 16);
    await shot('claro-passo1-escolhido');
  });

  for (final (name, size, safeArea, textScale) in const [
    ('320x568', Size(320, 568), FakeViewPadding(top: 20), 1.0),
    ('320x568-letra-130', Size(320, 568), FakeViewPadding(top: 20), 1.3),
    ('320x568-letra-200', Size(320, 568), FakeViewPadding(top: 20), 2.0),
    ('360x640', Size(360, 640), FakeViewPadding(top: 24), 1.0),
    ('390-letra-160', openingPhone, openingSafeArea, 1.6),
    ('430x932', Size(430, 932), openingSafeArea, 1.0),
    ('tablet', Size(1024, 1366), FakeViewPadding(top: 24, bottom: 20), 1.0),
    ('tablet-deitado', Size(1366, 1024), FakeViewPadding(top: 24), 1.0),
    (
      'deitado',
      Size(844, 390),
      FakeViewPadding(left: 59, right: 59, bottom: 21),
      1.0,
    ),
  ]) {
    shots(name, (tester, shot) async {
      await pumpOpening(
        tester,
        size: size,
        safeArea: safeArea,
        textScale: textScale,
      );
      await settle(tester);
      await shot('$name-abrir');
      await tester.tap(find.text('Começar'));
      await advance(tester, 1500);
      await tester.tap(find.byType(OnboardingSportCard).first);
      await advance(tester, 9000, step: 16);
      await shot('$name-passo1');
    });
  }

  shots('movimento reduzido', (tester, shot) async {
    await pumpOpening(tester, reduceMotion: true);
    await loadOpeningPhotos(tester);
    await advance(tester, 400);
    await shot('reduzido-abrir');
  });

  shots('entrada direta no passo 1', (tester, shot) async {
    await pumpOpening(
      tester,
      location: AppRoutes.athleteOnboardingPrimarySport,
    );
    await settle(tester);
    await shot('direto-passo1');
  });
}
