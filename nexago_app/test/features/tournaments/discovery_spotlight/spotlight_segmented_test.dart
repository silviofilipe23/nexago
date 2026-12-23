import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/features/tournaments/domain/discovery_spotlight_models.dart';
import 'package:nexago_app/features/tournaments/presentation/widgets/discovery_spotlight/spotlight_segmented.dart';

void main() {
  // Com a fonte de teste todo glifo é quadrado e os rótulos nunca cabem.
  setUpAll(() async {
    final sora = FontLoader('Sora')
      ..addFont(rootBundle.load('assets/fonts/Sora/Sora-Variable.ttf'));
    await sora.load();
  });

  const thumbKey = ValueKey('spotlight-segmented-thumb');
  const shotKey = ValueKey('shot');
  const pillHeight = 40.0;

  Future<void> pumpSegmented(
    WidgetTester tester, {
    DiscoveryListSegment initial = DiscoveryListSegment.all,
    double width = 260,
    bool reduceMotion = false,
  }) async {
    var selected = initial;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(disableAnimations: reduceMotion),
          child: child!,
        ),
        home: RepaintBoundary(
          key: shotKey,
          child: Scaffold(
            body: Center(
              child: SizedBox(
                width: width,
                child: StatefulBuilder(
                  builder: (context, setState) => SpotlightSegmented(
                    selected: selected,
                    onChanged: (next) => setState(() => selected = next),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Onde o fundo da seleção foi pintado, em coordenadas da tela.
  Rect thumb(WidgetTester tester) {
    final finder = find.byKey(thumbKey);
    RRect? drawn;
    expect(
      finder,
      paints
        ..something((method, arguments) {
          if (method != #drawRRect) return false;
          drawn = arguments.first as RRect;
          return true;
        }),
    );
    return drawn!.outerRect.shift(tester.getTopLeft(finder));
  }

  Offset labelCenter(WidgetTester tester, String label) =>
      tester.getCenter(find.text(label));

  /// Pontos claros e escuros pintados dentro de [area], em coordenadas da
  /// tela. No tema escuro o fundo da seleção é claro e a pílula é escura:
  /// texto legível é ter os dois tons na mesma área.
  Future<({int light, int dark})> tonesIn(
      WidgetTester tester, Rect area) async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(shotKey),
    );
    late final ui.Image image;
    late final ByteData pixels;
    await tester.runAsync(() async {
      image = await boundary.toImage();
      pixels = (await image.toByteData())!;
    });
    addTearDown(image.dispose);
    var light = 0;
    var dark = 0;
    for (var y = area.top.ceil(); y < area.bottom.floor(); y++) {
      for (var x = area.left.ceil(); x < area.right.floor(); x++) {
        final at = (y * image.width + x) * 4;
        final tone = (pixels.getUint8(at) +
                pixels.getUint8(at + 1) +
                pixels.getUint8(at + 2)) /
            3;
        if (tone > 170) light++;
        if (tone < 85) dark++;
      }
    }
    return (light: light, dark: dark);
  }

  Future<void> expectReadable(WidgetTester tester, Rect area) async {
    final tones = await tonesIn(tester, area);
    expect(tones.light, greaterThan(0), reason: 'sem tom claro em $area');
    expect(tones.dark, greaterThan(0), reason: 'sem tom escuro em $area');
  }

  void expectThumbUnder(WidgetTester tester, String label) {
    final rect = thumb(tester);
    final center = labelCenter(tester, label);
    expect(rect.center.dx, moreOrLessEquals(center.dx, epsilon: 0.5));
    expect(rect.center.dy, moreOrLessEquals(center.dy, epsilon: 0.5));
    expect(rect.height, pillHeight);
    expect(rect.width, greaterThan(tester.getSize(find.text(label)).width));
  }

  for (final (segment, label) in [
    (DiscoveryListSegment.all, 'Tudo'),
    (DiscoveryListSegment.tournaments, 'Torneios'),
    (DiscoveryListSegment.leagues, 'Ligas'),
  ]) {
    testWidgets('o fundo abre sob "$label" quando ele é o selecionado', (
      tester,
    ) async {
      await pumpSegmented(tester, initial: segment);

      expectThumbUnder(tester, label);
    });
  }

  testWidgets('os três itens têm a mesma largura e ocupam a pílula', (
    tester,
  ) async {
    const width = 260.0;
    const edge = 4.0;
    const item = (width - edge * 2) / 3;
    await pumpSegmented(tester, width: width);
    final left = tester.getTopLeft(find.byType(SpotlightSegmented)).dx + edge;

    for (final (index, label) in ['Tudo', 'Torneios', 'Ligas'].indexed) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();

      final rect = thumb(tester);
      expect(rect.left, moreOrLessEquals(left + item * index, epsilon: 0.5));
      expect(rect.width, moreOrLessEquals(item, epsilon: 0.5));
      expectThumbUnder(tester, label);
    }
  });

  testWidgets('tocar em qualquer ponto do terço escolhe o item', (
    tester,
  ) async {
    await pumpSegmented(tester, width: 260);
    final pill = tester.getRect(find.byType(SpotlightSegmented));

    // Bem na ponta direita, longe do texto "Ligas".
    await tester.tapAt(Offset(pill.right - 10, pill.center.dy));
    await tester.pumpAndSettle();
    expectThumbUnder(tester, 'Ligas');

    // Logo depois do fim do primeiro terço.
    await tester.tapAt(Offset(pill.left + 4 + 84 + 3, pill.center.dy));
    await tester.pumpAndSettle();
    expectThumbUnder(tester, 'Torneios');
  });

  testWidgets('sem espaço os itens continuam iguais e a pílula rola', (
    tester,
  ) async {
    await pumpSegmented(tester, width: 130);
    final widest = tester.getSize(find.text('Torneios')).width;

    final widths = <double>[];
    for (final label in ['Tudo', 'Torneios', 'Ligas']) {
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      widths.add(thumb(tester).width);
      expectThumbUnder(tester, label);
    }

    expect(widths[1], greaterThan(widest));
    expect(widths[0], moreOrLessEquals(widths[1], epsilon: 0.01));
    expect(widths[2], moreOrLessEquals(widths[1], epsilon: 0.01));
    expect(tester.takeException(), isNull);
  });

  testWidgets('ao trocar, o fundo desliza de um rótulo até o outro', (
    tester,
  ) async {
    await pumpSegmented(tester);
    final from = labelCenter(tester, 'Tudo').dx;
    final to = labelCenter(tester, 'Ligas').dx;

    await tester.tap(find.text('Ligas'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(thumb(tester).center.dx, inExclusiveRange(from, to));

    await tester.pumpAndSettle();
    expectThumbUnder(tester, 'Ligas');
  });

  testWidgets('trocar no meio do caminho parte de onde o fundo está', (
    tester,
  ) async {
    await pumpSegmented(tester);

    await tester.tap(find.text('Ligas'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final midway = thumb(tester).center.dx;

    await tester.tap(find.text('Tudo'));
    await tester.pump();
    expect(thumb(tester).center.dx, moreOrLessEquals(midway, epsilon: 0.5));

    await tester.pumpAndSettle();
    expectThumbUnder(tester, 'Tudo');
  });

  testWidgets('o texto contrasta com o que está atrás dele', (tester) async {
    await pumpSegmented(tester);

    // "Tudo" escuro sobre o fundo claro; os outros claros sobre a pílula.
    for (final label in ['Tudo', 'Torneios', 'Ligas']) {
      await expectReadable(tester, tester.getRect(find.text(label)));
    }

    await tester.tap(find.text('Torneios'));
    await tester.pumpAndSettle();
    for (final label in ['Tudo', 'Torneios', 'Ligas']) {
      await expectReadable(tester, tester.getRect(find.text(label)));
    }
  });

  testWidgets('o rótulo do caminho vira de cor só onde o fundo o cobre', (
    tester,
  ) async {
    await pumpSegmented(tester);
    final label = tester.getRect(find.text('Torneios'));

    await tester.tap(find.text('Ligas'));
    await tester.pump();
    // Avança até a frente do fundo estar no meio do rótulo.
    var front = thumb(tester).right;
    for (var i = 0; i < 60 && front < label.left + 16; i++) {
      await tester.pump(const Duration(milliseconds: 4));
      front = thumb(tester).right;
    }
    expect(front, inExclusiveRange(label.left + 16, label.right - 10));

    // Folga na ponta: o corte da tinta é reto e o fundo é redondo.
    final covered = Rect.fromLTRB(
      label.left,
      label.top,
      front - 2,
      label.bottom,
    );
    final uncovered = Rect.fromLTRB(
      front + 2,
      label.top,
      label.right,
      label.bottom,
    );

    await expectReadable(tester, covered);
    await expectReadable(tester, uncovered);

    await tester.pumpAndSettle();
  });

  testWidgets('com movimento reduzido o fundo troca de lugar sem deslizar', (
    tester,
  ) async {
    await pumpSegmented(tester, reduceMotion: true);

    await tester.tap(find.text('Ligas'));
    await tester.pump();

    expectThumbUnder(tester, 'Ligas');
    for (final label in ['Tudo', 'Ligas']) {
      await expectReadable(tester, tester.getRect(find.text(label)));
    }
  });

  testWidgets('quando a pílula rola, o fundo rola junto com o rótulo', (
    tester,
  ) async {
    await pumpSegmented(tester, width: 130);

    await tester.tap(find.text('Torneios'));
    await tester.pumpAndSettle();
    expectThumbUnder(tester, 'Torneios');

    await tester.drag(find.byType(SpotlightSegmented), const Offset(-60, 0));
    await tester.pumpAndSettle();
    expectThumbUnder(tester, 'Torneios');
    expect(tester.takeException(), isNull);
  });
}
