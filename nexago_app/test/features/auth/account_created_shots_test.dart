import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/ui/toast/app_toast_controller.dart';

import 'account_created_test_support.dart';

/// Só gera imagem, para comparar com o desenho a olho:
///
/// `ACCOUNT_CREATED_SHOTS=/caminho flutter test <este arquivo>`
void main() {
  final outDir = Platform.environment['ACCOUNT_CREATED_SHOTS'];

  setUpAll(loadAccountCreatedFonts);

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

  void shot(String name, Future<void> Function(WidgetTester tester) pump) {
    testWidgets(name, skip: outDir == null, (tester) async {
      debugDisableShadows = false;
      await pump(tester);
      await save(tester, name);
      debugDisableShadows = true;
      AppToastController.instance.dismissAll();
      await tester.pumpWidget(const SizedBox.shrink());
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  }

  Future<void> open(WidgetTester tester) async {
    await tapGrab(tester);
  }

  shot('recolhida', pumpAccountCreated);

  shot('aberta', (tester) async {
    await pumpAccountCreated(tester);
    await open(tester);
  });

  for (final ms in const [260, 500, 740, 900, 1060, 1300]) {
    shot('entrada-$ms', (tester) async {
      await pumpAccountCreated(tester, settled: false);
      for (var t = 0; t < ms; t += 20) {
        await tester.pump(const Duration(milliseconds: 20));
      }
    });
  }

  shot('meio-do-arraste', (tester) async {
    await pumpAccountCreated(tester);
    final finger = await tester.startGesture(const Offset(195, 560));
    await finger.moveBy(const Offset(0, -20));
    await finger.moveBy(const Offset(0, -100));
    await tester.pump();
    addTearDown(finger.up);
  });

  shot('foto-arrastada', (tester) async {
    await pumpAccountCreated(tester);
    final finger = await tester.startGesture(const Offset(300, 300));
    await finger.moveBy(const Offset(-40, 0));
    await finger.moveBy(const Offset(-140, 20));
    await tester.pump();
    addTearDown(finger.up);
  });

  shot('claro', (t) => pumpAccountCreated(t, mode: ThemeMode.light));

  shot('sem-email', (t) => pumpAccountCreated(t, email: null));

  shot(
    'email-longo',
    (t) => pumpAccountCreated(
      t,
      email: 'maximiliano.albuquerque.vasconcellos@departamento.empresa.com.br',
    ),
  );

  shot('saindo', (tester) async {
    await pumpAccountCreated(
      tester,
      signOut: () => Completer<void>().future,
    );
    await tester.tap(find.text('Entrar depois'));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  });

  const small = FakeViewPadding(top: 20);
  for (final (name, size, safe, scale) in const [
    ('320x568', Size(320, 568), small, 1.0),
    ('360x640', Size(360, 640), FakeViewPadding(top: 24), 1.0),
    ('320x568-letra-130', Size(320, 568), small, 1.3),
    ('320x568-letra-200', Size(320, 568), small, 2.0),
    ('390x844-letra-130', phone, phoneSafeArea, 1.3),
    ('390x844-letra-200', phone, phoneSafeArea, 2.0),
    ('430x932', Size(430, 932), FakeViewPadding(top: 59, bottom: 34), 1.0),
    ('ipad', Size(1024, 1366), FakeViewPadding(top: 24, bottom: 20), 1.0),
    ('deitado', Size(844, 390), FakeViewPadding(left: 47, right: 47), 1.0),
  ]) {
    shot(name, (tester) async {
      await pumpAccountCreated(
        tester,
        size: size,
        safeArea: safe,
        textScale: scale,
      );
    });
    shot('$name-aberta', (tester) async {
      await pumpAccountCreated(
        tester,
        size: size,
        safeArea: safe,
        textScale: scale,
      );
      await open(tester);
    });
  }
}
