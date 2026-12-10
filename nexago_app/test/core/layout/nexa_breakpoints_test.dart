import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/layout/nexa_breakpoints.dart';
import 'package:nexago_app/core/layout/nexa_content_width.dart';

void main() {
  group('NexaWindowClass.fromWidth', () {
    test('celular em retrato é compacto', () {
      expect(NexaWindowClass.fromWidth(390), NexaWindowClass.compact);
      expect(NexaWindowClass.fromWidth(599.9), NexaWindowClass.compact);
    });

    test('iPad mini em retrato e Split View largo são médios', () {
      expect(NexaWindowClass.fromWidth(600), NexaWindowClass.medium);
      expect(NexaWindowClass.fromWidth(744), NexaWindowClass.medium);
      expect(NexaWindowClass.fromWidth(839.9), NexaWindowClass.medium);
    });

    test('iPad em paisagem é expandido', () {
      expect(NexaWindowClass.fromWidth(840), NexaWindowClass.expanded);
      expect(NexaWindowClass.fromWidth(1366), NexaWindowClass.expanded);
    });
  });

  group('NexaBreakpoints.usesNavigationRail', () {
    test('celular em retrato fica com a barra inferior', () {
      expect(NexaBreakpoints.usesNavigationRail(const Size(390, 844)), false);
    });

    test('celular deitado fica com a barra inferior (falta altura)', () {
      expect(NexaBreakpoints.usesNavigationRail(const Size(932, 430)), false);
    });

    test('iPad em Slide Over (janela estreita) fica com a barra inferior', () {
      expect(NexaBreakpoints.usesNavigationRail(const Size(320, 1024)), false);
    });

    test('iPad em retrato e em paisagem usam a barra lateral', () {
      expect(NexaBreakpoints.usesNavigationRail(const Size(744, 1133)), true);
      expect(NexaBreakpoints.usesNavigationRail(const Size(1366, 1024)), true);
    });
  });

  testWidgets('context.windowClass segue a largura da janela', (tester) async {
    late NexaWindowClass seen;
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size(1024, 768)),
        child: Builder(
          builder: (context) {
            seen = context.windowClass;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(seen, NexaWindowClass.expanded);
  });

  group('NexaContentWidth', () {
    Future<Size> pumpAt(WidgetTester tester, double width) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: NexaContentWidth(child: SizedBox.expand(key: Key('c'))),
        ),
      );
      return tester.getSize(find.byKey(const Key('c')));
    }

    testWidgets('no celular ocupa a largura toda', (tester) async {
      expect((await pumpAt(tester, 390)).width, 390);
    });

    testWidgets('no tablet para na largura de leitura e centraliza', (
      tester,
    ) async {
      final size = await pumpAt(tester, 1200);
      expect(size.width, NexaBreakpoints.readableContentWidth);
      final left = tester.getTopLeft(find.byKey(const Key('c'))).dx;
      expect(left, (1200 - NexaBreakpoints.readableContentWidth) / 2);
    });
  });
}
