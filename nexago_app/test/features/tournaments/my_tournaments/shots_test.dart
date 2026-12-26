import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../category_scoreboard/sheet_test_support.dart';
import 'page_test_support.dart';

/// Só gera imagem para olhar. Pasta de saída em `MY_TOURNAMENTS_SHOTS`; sem
/// ela, não roda.
void main() {
  final folder = Platform.environment['MY_TOURNAMENTS_SHOTS'];
  setUpAll(() async {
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
    Future<void> Function(PageHarness page, Brightness brightness) act, {
    List<Brightness> themes = Brightness.values,
    Size size = const Size(390, 844),
    double textScale = 1,
    double top = safeTop,
    double bottom = safeBottom,
  }) {
    for (final brightness in themes) {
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
        await act(PageHarness(tester), brightness);
        await save(tester, '$name-$theme');
        debugDisableShadows = true;
      }, skip: folder == null);
    }
  }

  const dark = [Brightness.dark];

  Future<void> call(PageHarness page, Brightness b) => page.open(
    brightness: b,
    now: eventDay,
    call: nextOf(quarterFinal(queue: 'on_court'), call: true),
    matches: [
      ...playedToday,
      ...otherQuarters,
      quarterFinal(queue: 'on_court'),
    ],
  );

  shot('01-dia-comum', (page, b) => page.open(brightness: b));
  shot('02-chamada', call);
  shot('03-historico', (page, b) async {
    await page.open(brightness: b);
    await page.goToHistory();
  });
  shot(
    '04-proxima-partida',
    (page, b) => page.open(
      brightness: b,
      now: eventDay,
      next: nextOf(quarterFinal()),
      matches: [...playedToday, ...otherQuarters, quarterFinal()],
    ),
  );
  shot('05-palco-encolhido', (page, b) async {
    await page.open(brightness: b, staff: const [scorerEntry]);
    await page.scrollBy(230);
  });
  shot('06-fim-da-lista', (page, b) async {
    await page.open(
      brightness: b,
      staff: const [scorerEntry],
      registrations: [
        ...everything,
        for (final (i, name) in const [
          'Copa da Serra', 'Aberto do Planalto', 'Desafio das Águas', //
        ].indexed)
          registration(
            'x$i',
            name,
            start: day(2027, 4, 10 + i),
            paid: true,
            place: 'Arena Central · Goiânia',
          ),
      ],
    );
    await page.scrollBy(1500);
    await page.scrollBy(1500);
  }, themes: dark);
  shot('07-chamada-encolhida', (page, b) async {
    await call(page, b);
    await page.scrollBy(400);
  }, themes: dark);
  shot('08-folha-acoes', (page, b) async {
    await page.open(brightness: b);
    await page.tap(page.more('liga'));
  });
  shot('09-confirmacao', (page, b) async {
    await page.open(brightness: b);
    await page.tap(page.more('liga'));
    await page.tap(find.text('Cancelar inscrição'));
  });
  shot('10-deslize', (page, b) async {
    await page.open(brightness: b);
    await page.tester.drag(page.row('liga'), const Offset(-140, 0));
    await page.settle();
  }, themes: dark);
  shot('11-busca', (page, b) async {
    await page.open(brightness: b);
    await page.tap(find.bySemanticsLabel('Buscar torneio'));
    await page.tester.enterText(find.byType(TextField), 'liga');
    await page.settle();
  });
  shot('12-busca-vazia', (page, b) async {
    await page.open(brightness: b);
    await page.tap(find.bySemanticsLabel('Buscar torneio'));
    await page.tester.enterText(find.byType(TextField), 'maratona');
    await page.settle();
  }, themes: dark);
  shot(
    '13-vazio',
    (page, b) => page.open(
      brightness: b,
      registrations: const [],
      discovery: [
        openTournament('a', 'Copa da Orla'),
        openTournament('b', 'Desafio de Verão'),
      ],
    ),
  );
  shot('14-historico-vazio', (page, b) async {
    await page.open(brightness: b, registrations: const [], points: 0);
    await page.goToHistory();
  }, themes: dark);
  shot(
    '15-carregando',
    (page, b) => page.open(brightness: b, pending: true),
    themes: dark,
  );
  shot(
    '16-erro',
    (page, b) => page.open(brightness: b, error: 'x'),
    themes: dark,
  );
  shot(
    '17-amanha',
    (page, b) => page.open(
      brightness: b,
      now: DateTime.utc(2027, 1, 15, 15),
      registrations: [outono, copa],
    ),
    themes: dark,
  );
  shot(
    '18-hoje',
    (page, b) => page.open(brightness: b, now: eventDay, registrations: [copa]),
    themes: dark,
  );

  shot('19-troca-no-meio', (page, b) async {
    await page.open(brightness: b, reduceMotion: false);
    await page.tester.tap(
      find.byKey(const Key('my-tournaments-tab-completed')),
    );
    await page.tester.pump();
    await page.tester.pump(const Duration(milliseconds: 90));
    await page.tester.pump(const Duration(milliseconds: 90));
  }, themes: dark);

  shot(
    '20-320x568',
    (page, b) => page.open(brightness: b),
    themes: dark,
    size: const Size(320, 568),
    top: 20,
    bottom: 0,
  );
  shot(
    '21-320x568-chamada',
    call,
    themes: dark,
    size: const Size(320, 568),
    top: 20,
    bottom: 0,
  );
  shot(
    '22-375x667-fonte-1.3',
    (page, b) => page.open(brightness: b),
    themes: dark,
    size: const Size(375, 667),
    top: 20,
    bottom: 0,
    textScale: 1.3,
  );
  shot(
    '23-tablet',
    call,
    themes: dark,
    size: const Size(820, 1180),
    top: 24,
    bottom: 20,
  );
  shot(
    '24-nome-longo',
    (page, b) => page.open(
      brightness: b,
      registrations: [...longNames, liga, openVolei],
    ),
    themes: dark,
  );
  shot(
    '25-nome-longo-320',
    (page, b) => page.open(
      brightness: b,
      registrations: [...longNames, liga, openVolei],
    ),
    themes: dark,
    size: const Size(320, 568),
    top: 20,
    bottom: 0,
  );
  // A tela inteira e a chamada com o mesmo nome, em 320 px.
  shot(
    '26-nome-longo-320-lista',
    (page, b) => page.open(brightness: b, registrations: longNames),
    themes: dark,
    size: const Size(320, 1000),
    top: 20,
    bottom: 0,
  );
  shot(
    '27-nome-longo-320-chamada',
    (page, b) => page.open(
      brightness: b,
      now: eventDay,
      call: nextOf(quarterFinal(queue: 'on_court'), call: true, name: circuit),
      matches: [
        ...playedToday,
        ...otherQuarters,
        quarterFinal(queue: 'on_court'),
      ],
    ),
    themes: dark,
    size: const Size(320, 568),
    top: 20,
    bottom: 0,
  );
  shot('28-nome-longo-historico', (page, b) async {
    await page.open(brightness: b, registrations: longNames);
    await page.goToHistory();
  }, themes: dark);
}
