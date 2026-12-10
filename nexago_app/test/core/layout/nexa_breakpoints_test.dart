import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/layout/nexa_breakpoints.dart';
import 'package:nexago_app/core/layout/nexa_content_width.dart';
import 'package:nexago_app/core/layout/nexa_list_detail_layout.dart';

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

  testWidgets('NexaContentWidth repassa as restrições do pai sem afrouxar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late BoxConstraints seen;
    await tester.pumpWidget(
      NexaContentWidth(
        child: LayoutBuilder(
          builder: (context, constraints) {
            seen = constraints;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(seen, BoxConstraints.tight(const Size(390, 844)));
  });

  group('NexaContentWidth.insetFor', () {
    test('zero quando a coluna cabe (celular)', () {
      expect(NexaContentWidth.insetFor(390), 0);
      expect(NexaContentWidth.insetFor(double.infinity), 0);
    });

    test('divide a sobra igualmente entre os lados', () {
      expect(NexaContentWidth.insetFor(1000), (1000 - 720) / 2);
      expect(NexaContentWidth.insetFor(500, maxWidth: 400), 50);
    });
  });

  testWidgets('NexaReadableInset entrega a folga do espaço onde está', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late double seen;
    await tester.pumpWidget(
      NexaReadableInset(
        builder: (context, inset) {
          seen = inset;
          return const SizedBox.shrink();
        },
      ),
    );
    expect(seen, 140);
  });

  testWidgets('SliverNexaContentWidth centraliza sem estreitar a rolagem', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: CustomScrollView(
          slivers: [
            SliverNexaContentWidth(
              sliver: SliverToBoxAdapter(
                child: SizedBox(key: Key('item'), height: 50),
              ),
            ),
          ],
        ),
      ),
    );
    final item = tester.getRect(find.byKey(const Key('item')));
    expect(item.left, 140);
    expect(item.width, 720);
    expect(tester.getSize(find.byType(CustomScrollView)).width, 1000);
  });

  group('NexaListDetailLayout', () {
    Widget app() => const MaterialApp(
          home: NexaListDetailLayout(
            list: SizedBox.expand(key: Key('list')),
            detail: SizedBox.expand(key: Key('detail')),
          ),
        );

    testWidgets('em espaço estreito mostra só a lista', (tester) async {
      tester.view.physicalSize = const Size(744, 1133);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app());
      expect(find.byKey(const Key('list')), findsOneWidget);
      expect(find.byKey(const Key('detail')), findsNothing);
      expect(NexaListDetailLayout.showsTwoPanes(744), false);
    });

    testWidgets('em espaço largo mostra lista e detalhe lado a lado', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1180, 820);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app());
      final list = tester.getRect(find.byKey(const Key('list')));
      final detail = tester.getRect(find.byKey(const Key('detail')));
      expect(list.width, NexaListDetailLayout.defaultListWidth);
      expect(detail.left, greaterThan(list.right));
      expect(detail.right, 1180);
    });
  });
}
