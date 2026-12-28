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
    List<DiscoveryListSegment>? changes,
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
                    onChanged: (next) {
                      changes?.add(next);
                      setState(() => selected = next);
                    },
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

  group('segurar e arrastar', () {
    // Com 260 de largura cada terço tem 84.
    const item = 84.0;
    // O arrasto só começa depois desta folga, que não conta no percurso.
    const slop = Offset(20, 0);

    testWidgets('o fundo acompanha o dedo e nada muda até soltar', (
      tester,
    ) async {
      final changes = <DiscoveryListSegment>[];
      await pumpSegmented(tester, changes: changes);
      final start = thumb(tester);

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Tudo')),
      );
      await gesture.moveBy(slop);
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();

      expect(
        thumb(tester).center.dx,
        moreOrLessEquals(start.center.dx + 30),
      );
      expect(changes, isEmpty);

      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('soltar depois da metade escolhe o vizinho', (tester) async {
      final changes = <DiscoveryListSegment>[];
      await pumpSegmented(tester, changes: changes);

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Tudo')),
      );
      await gesture.moveBy(slop);
      await gesture.moveBy(const Offset(item / 2 + 6, 0));
      await tester.pump(const Duration(milliseconds: 400));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(changes, [DiscoveryListSegment.tournaments]);
      expectThumbUnder(tester, 'Torneios');
    });

    testWidgets('soltar antes da metade devolve o fundo', (tester) async {
      final changes = <DiscoveryListSegment>[];
      await pumpSegmented(tester, changes: changes);

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Tudo')),
      );
      await gesture.moveBy(slop);
      await gesture.moveBy(const Offset(item / 2 - 6, 0));
      await tester.pump(const Duration(milliseconds: 400));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(changes, isEmpty);
      expectThumbUnder(tester, 'Tudo');
    });

    testWidgets('um peteleco curto leva ao vizinho daquele lado', (
      tester,
    ) async {
      final changes = <DiscoveryListSegment>[];
      await pumpSegmented(
        tester,
        initial: DiscoveryListSegment.tournaments,
        changes: changes,
      );

      // Menos da metade do terço: sem a velocidade o fundo voltaria.
      await tester.fling(find.text('Torneios'), const Offset(-48, 0), 900);
      await tester.pumpAndSettle();

      expect(changes, [DiscoveryListSegment.all]);
      expectThumbUnder(tester, 'Tudo');
    });

    testWidgets('o fundo não passa das pontas', (tester) async {
      final changes = <DiscoveryListSegment>[];
      await pumpSegmented(tester, changes: changes);
      final start = thumb(tester);

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Tudo')),
      );
      // Pelo centro: segurando, o fundo encolhe por igual dos dois lados.
      await gesture.moveBy(-slop);
      await gesture.moveBy(const Offset(-60, 0));
      await tester.pump();
      expect(thumb(tester).center.dx, moreOrLessEquals(start.center.dx));

      await gesture.moveBy(const Offset(600, 0));
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        thumb(tester).center.dx,
        moreOrLessEquals(start.center.dx + item * 2),
      );

      await gesture.up();
      await tester.pumpAndSettle();
      expect(changes, [DiscoveryListSegment.leagues]);
      expectThumbUnder(tester, 'Ligas');
    });

    testWidgets('arrastar a partir de outro item não move o fundo', (
      tester,
    ) async {
      final changes = <DiscoveryListSegment>[];
      await pumpSegmented(tester, changes: changes);
      final start = thumb(tester);

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Ligas')),
      );
      await gesture.moveBy(-slop);
      await gesture.moveBy(const Offset(-60, 0));
      await tester.pump();
      expect(thumb(tester), start);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(changes, isEmpty);
      expectThumbUnder(tester, 'Tudo');
    });

    testWidgets('segurar encolhe o fundo e soltar devolve o tamanho', (
      tester,
    ) async {
      await pumpSegmented(tester);
      final rest = thumb(tester);

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Tudo')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      final held = thumb(tester);
      expect(held.height, lessThan(rest.height));
      expect(held.width, lessThan(rest.width));
      expect(held.center.dx, moreOrLessEquals(rest.center.dx));

      await gesture.up();
      await tester.pumpAndSettle();
      expect(thumb(tester), rest);
    });

    group('vibração', () {
      const pickUp = 'HapticFeedbackType.lightImpact';
      const drop = 'HapticFeedbackType.mediumImpact';

      /// Toda vibração pedida ao aparelho a partir daqui, na ordem.
      List<String> recordHaptics(WidgetTester tester) {
        final haptics = <String>[];
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'HapticFeedback.vibrate') {
              haptics.add(call.arguments as String);
            }
            return null;
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null),
        );
        return haptics;
      }

      testWidgets('vibra ao pegar a seleção e de novo ao soltá-la no vizinho', (
        tester,
      ) async {
        await pumpSegmented(tester);
        final haptics = recordHaptics(tester);

        final gesture = await tester.startGesture(
          tester.getCenter(find.text('Tudo')),
        );
        await tester.pump();
        expect(haptics, [pickUp]);

        await gesture.moveBy(slop);
        await gesture.moveBy(const Offset(item / 2 + 6, 0));
        await tester.pump(const Duration(milliseconds: 400));
        expect(haptics, [pickUp]);

        await gesture.up();
        await tester.pumpAndSettle();
        expect(haptics, [pickUp, drop]);
      });

      testWidgets('soltar de volta no mesmo lugar também vibra', (
        tester,
      ) async {
        await pumpSegmented(tester);
        final haptics = recordHaptics(tester);

        final gesture = await tester.startGesture(
          tester.getCenter(find.text('Tudo')),
        );
        await gesture.moveBy(slop);
        await gesture.moveBy(const Offset(item / 2 - 6, 0));
        await tester.pump(const Duration(milliseconds: 400));
        await gesture.up();
        await tester.pumpAndSettle();

        expect(haptics, [pickUp, drop]);
      });

      testWidgets('segurar e soltar sem arrastar devolve o toque leve', (
        tester,
      ) async {
        await pumpSegmented(tester);
        final haptics = recordHaptics(tester);

        final gesture = await tester.startGesture(
          tester.getCenter(find.text('Tudo')),
        );
        await tester.pump(const Duration(milliseconds: 200));
        await gesture.up();
        await tester.pumpAndSettle();

        expect(haptics, [pickUp, pickUp]);
      });

      testWidgets('tocar ou arrastar em outro item não vibra', (tester) async {
        await pumpSegmented(tester);
        final haptics = recordHaptics(tester);

        final gesture = await tester.startGesture(
          tester.getCenter(find.text('Ligas')),
        );
        await gesture.moveBy(-slop);
        await gesture.moveBy(const Offset(-60, 0));
        await gesture.up();
        await tester.pumpAndSettle();
        await tester.tap(find.text('Torneios'));
        await tester.pumpAndSettle();

        expect(haptics, isEmpty);
      });
    });

    testWidgets('na pílula que rola, arrastar a seleção move o fundo', (
      tester,
    ) async {
      final changes = <DiscoveryListSegment>[];
      await pumpSegmented(tester, width: 130, changes: changes);
      final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
      final labelBefore = tester.getCenter(find.text('Tudo'));
      final thumbBefore = thumb(tester);

      final gesture = await tester.startGesture(labelBefore);
      await gesture.moveBy(slop);
      await gesture.moveBy(const Offset(20, 0));
      await tester.pump();

      expect(scroll.position.pixels, 0);
      expect(tester.getCenter(find.text('Tudo')), labelBefore);
      expect(
        thumb(tester).center.dx,
        moreOrLessEquals(thumbBefore.center.dx + 20),
      );

      await gesture.up();
      await tester.pumpAndSettle();
      expect(changes, isEmpty);

      // Fora da seleção o mesmo gesto rola a pílula.
      await tester.drag(find.text('Torneios'), const Offset(-60, 0));
      await tester.pumpAndSettle();
      expect(scroll.position.pixels, greaterThan(0));
      expect(changes, isEmpty);
    });

    testWidgets('com movimento reduzido o fundo ainda segue o dedo', (
      tester,
    ) async {
      final changes = <DiscoveryListSegment>[];
      await pumpSegmented(tester, reduceMotion: true, changes: changes);
      final start = thumb(tester);

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Tudo')),
      );
      await gesture.moveBy(slop);
      await gesture.moveBy(const Offset(item / 2 + 6, 0));
      await tester.pump();
      expect(thumb(tester).center.dx, greaterThan(start.center.dx + 40));

      await tester.pump(const Duration(milliseconds: 400));
      await gesture.up();
      await tester.pump();
      await tester.pump();

      expect(changes, [DiscoveryListSegment.tournaments]);
      expectThumbUnder(tester, 'Torneios');
    });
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

    // A partir de um item que não é a seleção: em cima dela o arrasto move
    // o fundo.
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
    final before = scroll.position.pixels;
    final pill = tester.getRect(find.byType(SpotlightSegmented));
    await tester.dragFrom(
      pill.centerLeft + const Offset(10, 0),
      const Offset(-40, 0),
    );
    await tester.pumpAndSettle();
    expect(scroll.position.pixels, greaterThan(before));
    expectThumbUnder(tester, 'Torneios');
    expect(tester.takeException(), isNull);
  });
}
