import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/layout/nexa_bottom_nav_bar.dart';
import 'package:nexago_app/core/layout/nexa_liquid_glass_tab_bar.dart';
import 'package:nexago_app/core/layout/nexa_native_liquid_glass.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/core/ui/toast/app_toast_controller.dart';
import 'package:nexago_app/core/ui/toast/app_toast_dock.dart';
import 'package:nexago_app/core/ui/toast/app_toast_host.dart';

const _phone = Size(390, 844);

const _items = <NexaBottomNavItem>[
  NexaBottomNavItem(label: 'Início', icon: Icons.home_outlined),
  NexaBottomNavItem(label: 'Agenda', icon: Icons.calendar_today_outlined),
];

/// A barra real do app é a âncora dos avisos: sem isto o aviso pousaria na
/// base da tela, em cima das abas.
void main() {
  final dock = AppToastDock.instance;

  Future<void> pumpShell(WidgetTester tester) async {
    tester.view.physicalSize = _phone;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(() => nexaPopupRouteDepth.value = 0);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        builder: (context, child) => AppToastHost(child: child!),
        home: Scaffold(
          extendBody: true,
          body: const SizedBox.expand(),
          bottomNavigationBar: NexaBottomNavBar(
            items: _items,
            currentIndex: 0,
            onTap: (_) {},
          ),
        ),
      ),
    );
    await tester.pump();
  }

  double capsuleTop(WidgetTester tester) => tester
      .getRect(
        find.descendant(
          of: find.byType(NexaLiquidGlassTabBar),
          matching: find.byType(AppToastDockAnchor),
        ),
      )
      .top;

  testWidgets('a cápsula da barra vira a âncora e o aviso pousa 8 px acima',
      (tester) async {
    await pumpShell(tester);

    final top = capsuleTop(tester);
    expect(dock.barTopFromBottom, closeTo(_phone.height - top, 0.5));

    AppToastController.instance
        .show(title: 'Reserva confirmada', body: 'Quadra 2, 19h.');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    final card = tester.getRect(
      find
          .ancestor(
            of: find.text('Reserva confirmada'),
            matching: find.byType(AnimatedContainer),
          )
          .first,
    );
    expect(card.bottom, closeTo(top - 8, 0.5));
  });

  testWidgets('com modal aberto a barra deixa de ser âncora', (tester) async {
    await pumpShell(tester);
    expect(dock.barTopFromBottom, isNotNull);

    nexaPopupRouteDepth.value = 1;
    await tester.pump();
    await tester.pump();
    expect(dock.barTopFromBottom, isNull);

    nexaPopupRouteDepth.value = 0;
    await tester.pump();
    await tester.pump();
    expect(dock.barTopFromBottom, isNotNull);
  });

  testWidgets('sem a barra na tela não sobra âncora', (tester) async {
    await pumpShell(tester);
    expect(dock.barTopFromBottom, isNotNull);

    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    await tester.pump();

    expect(dock.barTopFromBottom, isNull);
  });

  testWidgets('outra rota por cima tira a âncora; voltar devolve',
      (tester) async {
    await pumpShell(tester);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));

    navigator.push(
      MaterialPageRoute<void>(builder: (_) => const Scaffold()),
    );
    await tester.pumpAndSettle();
    expect(dock.barTopFromBottom, isNull);

    navigator.pop();
    await tester.pumpAndSettle();
    expect(dock.barTopFromBottom, isNotNull);
  });
}
