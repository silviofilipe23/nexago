import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../athlete/onboarding/onboarding_opening_test_support.dart'
    show loadOpeningFonts;
import 'auth_loading_test_support.dart';
import 'login_credential_test_support.dart';

/// Só gera imagem, para comparar com o desenho a olho:
///
/// `LOGIN_SHOTS=/caminho flutter test <este arquivo>`
void main() {
  final outDir = Platform.environment['LOGIN_SHOTS'];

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

  void shot(
    String name,
    Future<void> Function(WidgetTester tester) play, {
    Future<void> Function(WidgetTester tester)? pump,
  }) {
    testWidgets(
      name,
      skip: outDir == null,
      (tester) async {
        debugDisableShadows = false;
        await (pump ?? pumpLogin)(tester);
        await loadLoginPhoto(tester);
        await settleCover(tester);
        await play(tester);
        await save(tester, name);
        debugDisableShadows = true;
        await unmountLoadingPage(tester);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  }

  Future<void> nothing(WidgetTester tester) async {}

  shot('capa', nothing);
  for (final (name, by) in const [
    ('arrasto-lateral', Offset(72, 6)),
    ('arrasto-lateral-pronto', Offset(150, 6)),
    ('arrasto-baixo', Offset(0, 90)),
  ]) {
    shot(name, (tester) async {
      await dragCredential(tester, by);
      await advance(tester, 120);
    });
  }

  shot('verso', (tester) async {
    final gesture = await dragCredential(tester, const Offset(150, 6));
    await gesture.up();
    await advance(tester, 170);
  });

  shot('abrindo', (tester) async {
    await tester.tap(find.text('Entrar com e-mail'));
    await advance(tester, 110);
  });

  shot('campos-vazios', openLoginForm);

  shot('campos', (tester) async {
    await openLoginForm(tester);
    await fillLogin(tester, password: 'segre');
  });

  shot('campos-furando', (tester) async {
    await openLoginForm(tester);
    await fillLogin(tester, password: 'segre');
    await tester.enterText(passwordField, 'segred');
    await advance(tester, 180);
  });

  shot('senha-a-vista', (tester) async {
    await openLoginForm(tester);
    await fillLogin(tester);
    await tester.tap(find.byTooltip('Mostrar senha'));
    await advance(tester, 300);
  });

  shot('senha-longa', (tester) async {
    await openLoginForm(tester);
    await fillLogin(
      tester,
      email: 'maximiliano.albuquerque@arenadosol.com.br',
      password: 'uma-senha-bem-comprida-1',
    );
  });

  for (final (name, code) in const [
    ('senha-recusada', 'invalid-credential'),
    ('email-desconhecido', 'user-not-found'),
    ('sem-rede', 'network-request-failed'),
  ]) {
    shot(
      name,
      pump: (tester) => pumpLogin(tester, onPassword: refusing(code)),
      (tester) async {
        await openLoginForm(tester);
        await fillLogin(tester);
        await tester.tap(enterButton);
        await advance(tester, 1200);
      },
    );
  }

  shot('recusando',
      pump: (tester) =>
          pumpLogin(tester, onPassword: refusing('wrong-password')),
      (tester) async {
    await openLoginForm(tester);
    await fillLogin(tester);
    await tester.tap(enterButton);
    await advance(tester, 60);
  });

  shot('campos-vazios-recusados', (tester) async {
    await openLoginForm(tester);
    await tester.tap(enterButton);
    await advance(tester, 900);
  });

  shot('google-falhou',
      pump: (tester) => pumpLogin(
            tester,
            onGoogle: () async => throw StateError('PlatformException'),
          ), (tester) async {
    await tester.tap(find.text('Continuar com Google'));
    await advance(tester, 900);
  });

  shot('google-enviando',
      pump: (tester) => pumpLogin(
            tester,
            onGoogle: () => Completer<UserCredential?>().future,
          ), (tester) async {
    await tester.tap(find.text('Continuar com Google'));
    await advance(tester, 500);
  });

  shot('enviando',
      pump: (tester) => pumpLogin(
            tester,
            onPassword: () => Completer<UserCredential>().future,
          ), (tester) async {
    await openLoginForm(tester);
    await fillLogin(tester);
    await tester.tap(enterButton);
    await advance(tester, 560);
  });

  const notched = FakeViewPadding(top: 59, bottom: 34);
  for (final (name, size, safeArea, keyboard, scale, mode) in const [
    (
      '320x568',
      Size(320, 568),
      FakeViewPadding(top: 20),
      253.0,
      1.0,
      ThemeMode.dark
    ),
    (
      '360x640',
      Size(360, 640),
      FakeViewPadding(top: 24),
      260.0,
      1.0,
      ThemeMode.dark
    ),
    ('430x932', Size(430, 932), notched, 346.0, 1.0, ThemeMode.dark),
    (
      'ipad',
      Size(1024, 1366),
      FakeViewPadding(top: 24, bottom: 20),
      410.0,
      1.0,
      ThemeMode.dark
    ),
    (
      'paisagem',
      Size(844, 390),
      FakeViewPadding(left: 59, right: 59, bottom: 21),
      200.0,
      1.0,
      ThemeMode.dark
    ),
    ('claro', loginPhone, notched, loginKeyboard, 1.0, ThemeMode.light),
    ('texto-130', loginPhone, notched, loginKeyboard, 1.3, ThemeMode.dark),
    ('texto-200', loginPhone, notched, loginKeyboard, 2.0, ThemeMode.dark),
    (
      '320-texto-200',
      Size(320, 568),
      FakeViewPadding(top: 20),
      253.0,
      2.0,
      ThemeMode.dark
    ),
  ]) {
    Future<void> pump(WidgetTester tester) => pumpLogin(
          tester,
          size: size,
          safeArea: safeArea,
          textScale: scale,
          mode: mode,
          onPassword: refusing('invalid-credential'),
          onGoogle: () async => throw StateError('sem rede'),
        );
    shot('$name-capa', nothing, pump: pump);
    shot('$name-capa-falhou', pump: pump, (tester) async {
      await tester.tap(find.text('Continuar com Google'));
      await advance(tester, 900);
    });
    shot('$name-campos', pump: pump, (tester) async {
      await openLoginForm(tester, keyboard: keyboard);
      await fillLogin(tester);
    });
    shot('$name-recusada', pump: pump, (tester) async {
      await openLoginForm(tester, keyboard: keyboard);
      await fillLogin(tester);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await advance(tester, 1000);
    });
  }

  // A entrega: a mesma peça sai do login e chega ao carregamento.
  for (final mode in [ThemeMode.dark, ThemeMode.light]) {
    for (final at in const [40, 100, 140, 180, 220, 300, 420, 540, 620, 800]) {
      shot(
        'entrega-${mode.name}-${'$at'.padLeft(3, '0')}',
        pump: (tester) => pumpLogin(tester, mode: mode),
        (tester) async {
          await openLoginForm(tester);
          await fillLogin(tester);
          await tester.tap(enterButton);
          setLoginKeyboard(tester, 0);
          await advance(tester, at);
        },
      );
    }
  }
}
