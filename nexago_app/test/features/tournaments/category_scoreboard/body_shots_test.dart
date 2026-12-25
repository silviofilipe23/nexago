import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/tournaments/domain/category_scoreboard/category_scoreboard_view.dart';

import 'body_test_support.dart';
import 'sheet_test_support.dart';
import 'sheet_view_fixtures.dart';

/// Só gera imagem para olhar. Pasta de saída em `SCOREBOARD_SHOTS`; sem ela, não
/// roda.
void main() {
  final folder = Platform.environment['SCOREBOARD_SHOTS'];
  setUpAll(loadScoreboardFonts);

  Future<void> save(WidgetTester tester, String name) async {
    await tester.runAsync(() async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byType(RepaintBoundary).first,
      );
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (bytes == null) fail('sem imagem para $name');
      File('$folder/$name.png').writeAsBytesSync(bytes.buffer.asUint8List());
    });
  }

  final scenes =
      <String, (CategoryScoreboardView, Future<void> Function(BodyHarness))>{
        'corpo-aberto': (saturday, (_) async {}),
        'corpo-alto': (saturday, (body) => body.goHigh()),
        'corpo-baixo': (
          saturday,
          (body) async {
            body.stage.onToggleZoom();
            await settleFor(body.tester);
          },
        ),
        'corpo-fim-da-lista': (
          saturday,
          (body) async {
            body.position.jumpTo(body.position.maxScrollExtent);
            await settleFor(body.tester);
            body.position.jumpTo(body.position.maxScrollExtent);
            await settleFor(body.tester);
          },
        ),
        'corpo-largada': (kickoff, (_) async {}),
        'corpo-decisao': (decision, (_) async {}),
        'corpo-filtro-aberto': (
          changed(saturday, filters: filterChips(ScoreboardFilterIds.myGroup)),
          (body) => body.tap(find.text('Meu grupo')),
        ),
      };

  for (final (name, size) in const [
    ('corpo-320', Size(320, 693)),
    ('corpo-tablet', Size(820, 1180)),
  ]) {
    testWidgets(name, (tester) async {
      useScreen(tester, width: size.width, height: size.height);
      await BodyHarness(tester).open(saturday);
      await save(tester, '$name-escuro');
    }, skip: folder == null);
  }

  testWidgets('corpo-deitado', (tester) async {
    useScreen(tester, width: 844, height: 390, top: 0, bottom: 21);
    await BodyHarness(tester).open(saturday);
    await save(tester, 'corpo-deitado-escuro');
  }, skip: folder == null);

  for (final brightness in Brightness.values) {
    final theme = brightness == Brightness.dark ? 'escuro' : 'claro';
    for (final MapEntry(key: name, value: (view, act)) in scenes.entries) {
      testWidgets('$name $theme', (tester) async {
        debugDisableShadows = false;
        useScreen(tester);
        final body = BodyHarness(tester);
        await body.open(view, brightness: brightness);
        await act(body);
        await save(tester, '$name-$theme');
        debugDisableShadows = true;
      }, skip: folder == null);
    }
  }
}
