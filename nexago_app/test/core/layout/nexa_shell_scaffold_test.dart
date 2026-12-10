import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/layout/nexa_bottom_nav_bar.dart';
import 'package:nexago_app/core/layout/nexa_liquid_glass_tab_bar.dart';
import 'package:nexago_app/core/layout/nexa_navigation_rail.dart';
import 'package:nexago_app/core/layout/nexa_shell_scaffold.dart';

const _items = <NexaBottomNavItem>[
  NexaBottomNavItem(label: 'Início', icon: Icons.home_outlined),
  NexaBottomNavItem(label: 'Agenda', icon: Icons.calendar_today_outlined),
  NexaBottomNavItem(
    label: 'Mensagens',
    icon: Icons.chat_bubble_outline,
    badge: '3',
  ),
];

void _setWindow(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

class _CounterBody extends StatefulWidget {
  const _CounterBody();

  @override
  State<_CounterBody> createState() => _CounterBodyState();
}

class _CounterBodyState extends State<_CounterBody> {
  var _count = 0;

  @override
  Widget build(BuildContext context) {
    return Builder(
      builder: (context) => Column(
        children: [
          TextButton(
            onPressed: () => setState(() => _count++),
            child: Text('contador $_count'),
          ),
          Text('folga ${nexaBottomNavBarHeight(context)}'),
        ],
      ),
    );
  }
}

Widget _app({
  int currentIndex = 0,
  ValueChanged<int>? onTap,
  NexaBottomNavAction? centerAction,
  bool showBar = true,
}) {
  return MaterialApp(
    home: NexaShellScaffold(
      body: const _CounterBody(),
      bottomNavigationBar: showBar
          ? NexaBottomNavBar(
              items: _items,
              currentIndex: currentIndex,
              onTap: onTap ?? (_) {},
              centerAction: centerAction,
            )
          : null,
    ),
  );
}

void main() {
  group('NexaShellScaffold', () {
    testWidgets('no celular mantém a barra inferior', (tester) async {
      _setWindow(tester, const Size(390, 844));
      await tester.pumpWidget(_app());

      expect(find.byType(NexaLiquidGlassTabBar), findsOneWidget);
      expect(find.byType(NexaNavigationRail), findsNothing);
      // Folga padrão da cápsula flutuante (75 + 10 + 20).
      expect(find.text('folga 105.0'), findsOneWidget);
    });

    testWidgets('no tablet troca pela barra lateral à esquerda', (
      tester,
    ) async {
      _setWindow(tester, const Size(1024, 768));
      await tester.pumpWidget(_app());

      expect(find.byType(NexaNavigationRail), findsOneWidget);
      expect(find.byType(NexaLiquidGlassTabBar), findsNothing);
      final rail = tester.getRect(find.byType(NexaNavigationRail));
      expect(rail.left, 0);
      expect(rail.height, 768);
      // O conteúdo começa depois da barra e não reserva espaço embaixo.
      expect(tester.getTopLeft(find.byType(_CounterBody)).dx, rail.right);
      expect(find.text('folga 0.0'), findsOneWidget);
    });

    testWidgets('sem barra (rota que a esconde) o conteúdo ocupa tudo', (
      tester,
    ) async {
      _setWindow(tester, const Size(1024, 768));
      await tester.pumpWidget(_app(showBar: false));

      expect(find.byType(NexaNavigationRail), findsNothing);
      expect(tester.getTopLeft(find.byType(_CounterBody)).dx, 0);
    });

    testWidgets('trocar de barra ao redimensionar não perde o estado da tela', (
      tester,
    ) async {
      _setWindow(tester, const Size(390, 844));
      await tester.pumpWidget(_app());
      await tester.tap(find.text('contador 0'));
      await tester.pump();

      _setWindow(tester, const Size(1024, 768));
      await tester.pumpWidget(_app());

      expect(find.byType(NexaNavigationRail), findsOneWidget);
      expect(find.text('contador 1'), findsOneWidget);
    });
  });

  group('NexaNavigationRail', () {
    testWidgets('toque na aba avisa o índice dela', (tester) async {
      _setWindow(tester, const Size(1024, 768));
      int? tapped;
      await tester.pumpWidget(_app(onTap: (i) => tapped = i));

      await tester.tap(find.text('Agenda'));
      expect(tapped, 1);
    });

    testWidgets('marca a aba atual como selecionada para o leitor de tela', (
      tester,
    ) async {
      _setWindow(tester, const Size(1024, 768));
      await tester.pumpWidget(_app(currentIndex: 1));

      expect(
        tester.getSemantics(find.bySemanticsLabel('Agenda')),
        matchesSemantics(
          label: 'Agenda',
          isSelected: true,
          hasSelectedState: true,
          isButton: true,
          hasTapAction: true,
          isFocusable: true,
          hasFocusAction: true,
        ),
      );
    });

    testWidgets('mostra o badge da aba', (tester) async {
      _setWindow(tester, const Size(1024, 768));
      await tester.pumpWidget(_app());

      expect(find.text('3'), findsOneWidget);
    });

    testWidgets('ação central aparece no topo e dispara', (tester) async {
      _setWindow(tester, const Size(1024, 768));
      var created = false;
      await tester.pumpWidget(
        _app(
          centerAction: NexaBottomNavAction(
            label: 'Criar',
            icon: Icons.add,
            onPressed: () => created = true,
          ),
        ),
      );

      final action = tester.getRect(find.text('Criar'));
      final firstTab = tester.getRect(find.text('Início'));
      expect(action.top, lessThan(firstTab.top));
      await tester.tap(find.text('Criar'));
      expect(created, true);
    });

    testWidgets('não estoura quando a janela é baixa', (tester) async {
      _setWindow(tester, const Size(700, 480));
      await tester.pumpWidget(
        _app(
          centerAction: NexaBottomNavAction(
            label: 'Criar',
            icon: Icons.add,
            onPressed: () {},
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });
}
