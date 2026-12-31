import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/router/routes.dart';
import 'package:nexago_app/features/athlete/onboarding/domain/athlete_onboarding_providers.dart';

import 'onboarding_opening_test_support.dart';

/// Só gera imagem dos passos 2 e 3, para comparar com o desenho a olho:
///
/// `ONBOARDING_STEPS_SHOTS=/caminho flutter test <este arquivo>`
void main() {
  final outDir = Platform.environment['ONBOARDING_STEPS_SHOTS'];
  const level = AppRoutes.athleteOnboardingLevel;
  const profile = AppRoutes.athleteOnboardingProfile;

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

  Future<void> settle(WidgetTester tester) =>
      advance(tester, 9000, step: 16);

  void withPhoto(AthleteOnboardingDraftNotifier draft) => fillProfile(
        draft..setAvatar(bytes: onboardingPhoto(), contentType: 'image/png'),
      );

  for (final (prefix, mode) in const [
    ('', ThemeMode.dark),
    ('claro-', ThemeMode.light),
  ]) {
    shots('${prefix}nível', (tester, shot) async {
      await pumpOpening(
        tester,
        location: level,
        sport: 'beach_volleyball',
        mode: mode,
      );
      await settle(tester);
      await shot('${prefix}nivel-vazio');
      await tester.tap(find.text('Intermediário 2'));
      await advance(tester, 260);
      if (prefix.isEmpty) await shot('nivel-picotando');
      await settle(tester);
      await shot('${prefix}nivel-escolhido');
    });

    shots('${prefix}perfil', (tester, shot) async {
      await pumpOpening(
        tester,
        location: profile,
        sport: 'beach_volleyball',
        level: 'Intermediário 2',
        mode: mode,
      );
      await settle(tester);
      await shot('${prefix}perfil-vazio');
      await tester.tap(find.text('Concluir cadastro'));
      await settle(tester);
      await shot('${prefix}perfil-erros');
      await tester.drag(
        find.byType(SingleChildScrollView).last,
        const Offset(0, -420),
      );
      await settle(tester);
      await shot('${prefix}perfil-erros-rolado');
    });

    shots('${prefix}perfil preenchido', (tester, shot) async {
      await pumpOpening(
        tester,
        location: profile,
        sport: 'beach_volleyball',
        level: 'Intermediário 2',
        mode: mode,
        prepare: withPhoto,
        repository: FakeOnboardingRepository(
          upload: () => Completer<String>().future,
        ),
      );
      await loadCredentialPhoto(tester);
      await settle(tester);
      await shot('${prefix}perfil-preenchido');
      final scroll = find.byType(SingleChildScrollView).last;
      await tester.drag(scroll, const Offset(0, -80));
      await tester.pump();
      await shot('${prefix}perfil-encolhendo');
      await tester.drag(scroll, const Offset(0, -900));
      await settle(tester);
      await shot('${prefix}perfil-rolado');
      await tester.tap(find.text('Concluir cadastro'));
      await advance(tester, 600);
      await shot('${prefix}perfil-enviando');
    });
  }

  shots('teclado', (tester, shot) async {
    await pumpOpening(
      tester,
      location: profile,
      sport: 'beach_volleyball',
      level: 'Intermediário 2',
    );
    await settle(tester);
    await tester.tap(find.byType(TextField).first);
    setKeyboard(tester, 336);
    await advance(tester, 800);
    await tester.enterText(find.byType(TextField).first, 'Marina Duarte');
    await tester.enterText(find.byType(TextField).at(1), 'Nina');
    await advance(tester, 800);
    await shot('perfil-teclado');
    await tester.showKeyboard(find.byType(TextField).at(3));
    await advance(tester, 800);
    await shot('perfil-teclado-nascimento');
  });

  shots('transição', (tester, shot) async {
    await pumpOpening(
      tester,
      location: AppRoutes.athleteOnboardingPrimarySport,
      sport: 'beach_volleyball',
      level: 'Intermediário 2',
      prepare: withPhoto,
    );
    await loadOpeningPhotos(tester);
    await loadCredentialPhoto(tester);
    await settle(tester);
    await tester.tap(find.text('Continuar'));
    for (final at in [80, 240, 400]) {
      await advance(tester, at == 80 ? 80 : 160);
      await shot('transicao-1-2-$at');
    }
    await settle(tester);
    await tester.tap(find.text('Continuar'));
    var now = 0;
    for (final at in [80, 160, 240, 320, 480]) {
      await advance(tester, at - now);
      now = at;
      await shot('transicao-2-3-$at');
    }
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('Voltar'));
    await advance(tester, 200);
    await shot('transicao-3-2-200');
    await settle(tester);
    await tester.tap(find.text('Continuar'));
    await settle(tester);
    await tester.tap(find.text('Concluir cadastro'));
    await tester.pump();
    now = 0;
    for (final at in [120, 300, 520, 760, 860]) {
      await advance(tester, at - now);
      now = at;
      await shot('transicao-saida-$at');
    }
  });

  for (final (name, size, safeArea, textScale, keyboard) in const [
    ('320x568', Size(320, 568), FakeViewPadding(top: 20), 1.0, 253.0),
    ('320x568-letra-200', Size(320, 568), FakeViewPadding(top: 20), 2.0, 253.0),
    ('360x640', Size(360, 640), FakeViewPadding(top: 24), 1.0, 260.0),
    ('390-letra-160', openingPhone, openingSafeArea, 1.6, 336.0),
    ('390-letra-130', openingPhone, openingSafeArea, 1.3, 336.0),
    ('430x932', Size(430, 932), openingSafeArea, 1.0, 346.0),
    (
      'tablet',
      Size(1024, 1366),
      FakeViewPadding(top: 24, bottom: 20),
      1.0,
      420.0,
    ),
    (
      'deitado',
      Size(844, 390),
      FakeViewPadding(left: 59, right: 59, bottom: 21),
      1.0,
      200.0,
    ),
  ]) {
    shots(name, (tester, shot) async {
      await pumpOpening(
        tester,
        location: level,
        sport: 'beach_volleyball',
        level: 'Intermediário 1',
        size: size,
        safeArea: safeArea,
        textScale: textScale,
        prepare: withPhoto,
      );
      await loadCredentialPhoto(tester);
      await settle(tester);
      await shot('$name-nivel');
      await tester.tap(find.text('Continuar'));
      await settle(tester);
      await shot('$name-perfil');
      await tester.showKeyboard(find.byType(TextField).first);
      setKeyboard(tester, keyboard);
      await advance(tester, 800);
      await shot('$name-perfil-teclado');
    });
  }
}
