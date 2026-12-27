import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nexago_app/features/friendly_match/domain/hub/invite_ticket_view.dart';

import '../../tournaments/category_scoreboard/sheet_test_support.dart';
import 'hub_scenario.dart';
import 'hub_test_support.dart';

/// Só gera imagem para olhar. Pasta de saída em `CONVITES_SHOTS`; sem ela,
/// não roda.
void main() {
  final folder = Platform.environment['CONVITES_SHOTS'];

  setUpAll(() async {
    await initializeDateFormatting('pt_BR');
    await loadScoreboardFonts();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });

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

  void shot(
    String name,
    Future<void> Function(HubHarness hub, Brightness brightness) act, {
    Size size = const Size(390, 844),
    double textScale = 1,
    double top = safeTop,
    double bottom = safeBottom,
  }) {
    for (final brightness in Brightness.values) {
      final theme = brightness == Brightness.dark ? 'escuro' : 'claro';
      testWidgets('$name $theme', (tester) async {
        debugDisableShadows = false;
        useScreen(
          tester,
          width: size.width,
          height: size.height,
          textScale: textScale,
          top: top,
          bottom: bottom,
        );
        await act(HubHarness(tester), brightness);
        await save(tester, '$name-$theme');
        debugDisableShadows = true;
      }, skip: folder == null);
    }
  }

  void groupShot(String name, InviteHubGroup group) =>
      shot(name, (hub, b) async {
        await hub.open(brightness: b);
        await hub.goTo(group);
      });

  shot('01-recebidos', (hub, b) => hub.open(brightness: b));
  groupShot('02-enviados', InviteHubGroup.sent);
  groupShot('03-jogos', InviteHubGroup.games);
  groupShot('04-historico', InviteHubGroup.history);
  shot('05-vazio', (hub, b) => hub.open(brightness: b, groups: emptyGroups));
  shot('06-rolado', (hub, b) async {
    await hub.open(brightness: b);
    hub.positionOf(InviteHubGroup.received).jumpTo(150);
    await hub.settle();
  });
  shot('07-entre-grupos', (hub, b) async {
    await hub.open(brightness: b);
    final gesture = await hub.tester.startGesture(const Offset(360, 760));
    await gesture.moveBy(const Offset(-20, 0));
    await gesture.moveBy(const Offset(-190, 0));
    await hub.settle();
    addTearDown(gesture.cancel);
  });
  shot('08-aceito', (hub, b) async {
    await hub.open(brightness: b);
    await hub.tester.tap(
      hub.button(InviteHubGroup.received, 'duda', 'Aceitar convite'),
    );
    await hub.tester.pump();
    hub.emit(
      scenarioGroups.copyWith(
        received: [caioInvite],
        sent: [dudaAccepted, ...scenarioSent],
      ),
    );
    await hub.settle(1600);
  });
  shot(
    '09-carregando',
    (hub, b) => hub.open(brightness: b, groups: loadingGroups),
  );
  shot('10-erro', (hub, b) => hub.open(brightness: b, groups: failedGroups));
  shot(
    '11-estreito',
    (hub, b) => hub.open(brightness: b),
    size: const Size(320, 700),
    textScale: 1.3,
    top: 20,
    bottom: 0,
  );
  shot(
    '12-estreito-rolado',
    (hub, b) async {
      await hub.open(brightness: b);
      hub.positionOf(InviteHubGroup.received).jumpTo(150);
      await hub.settle();
    },
    size: const Size(320, 700),
    textScale: 1.3,
    top: 20,
    bottom: 0,
  );
  shot(
    '13-tablet',
    (hub, b) => hub.open(brightness: b),
    size: const Size(834, 1194),
    top: 24,
    bottom: 20,
  );
}
