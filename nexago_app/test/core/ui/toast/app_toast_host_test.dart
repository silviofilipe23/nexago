import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/core/theme/app_theme.dart';
import 'package:nexago_app/core/ui/app_snackbar.dart';
import 'package:nexago_app/core/ui/toast/app_toast_controller.dart';
import 'package:nexago_app/core/ui/toast/app_toast_dock.dart';
import 'package:nexago_app/core/ui/toast/app_toast_host.dart';

const _phone = Size(390, 844);

void main() {
  late AppToastController controller;
  late AppToastDock dock;

  setUp(() {
    controller = AppToastController();
    dock = AppToastDock();
  });

  Future<void> pumpHost(
    WidgetTester tester, {
    Widget? body,
    Widget? bottomBar,
    bool reduceMotion = false,
    ThemeData? theme,
  }) async {
    tester.view.physicalSize = _phone;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme ?? AppTheme.dark,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(disableAnimations: reduceMotion),
          child: AppToastHost(
            controller: controller,
            dock: dock,
            child: child!,
          ),
        ),
        home: Scaffold(
          extendBody: true,
          body: body ?? const SizedBox.expand(),
          bottomNavigationBar: bottomBar,
        ),
      ),
    );
  }

  /// Deixa o aviso entrar sem deixar o relógio dele vencer.
  Future<void> settleIn(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
  }

  Future<void> settleOut(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
  }

  Rect cardRect(WidgetTester tester, String title) => tester.getRect(
        find
            .ancestor(
              of: find.text(title),
              matching: find.byType(AnimatedContainer),
            )
            .first,
      );

  testWidgets('cartão mostra título e corpo e some sozinho em 5 s',
      (tester) async {
    await pumpHost(tester);
    controller.show(
      title: 'Inscrição cancelada',
      body: 'Sua vaga foi liberada para outro atleta.',
      tone: AppToastTone.success,
    );
    await settleIn(tester);

    expect(find.text('Inscrição cancelada'), findsOneWidget);
    expect(find.text('Sua vaga foi liberada para outro atleta.'),
        findsOneWidget);
    expect(find.bySemanticsLabel('Dispensar aviso'), findsOneWidget);

    await tester.pump(const Duration(seconds: 4));
    expect(find.text('Inscrição cancelada'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    await settleOut(tester);
    expect(find.text('Inscrição cancelada'), findsNothing);
    expect(controller.isEmpty, isTrue);
  });

  testWidgets('mensagem curta vira cápsula, some em 3 s e sai no toque',
      (tester) async {
    await pumpHost(tester);
    controller.show(title: 'Em breve.');
    await settleIn(tester);

    expect(find.text('Em breve.'), findsOneWidget);
    final capsule = find
        .ancestor(of: find.text('Em breve.'), matching: find.byType(Container))
        .first;
    expect(tester.getSize(capsule).height, 44);

    await tester.tap(find.text('Em breve.'));
    await settleOut(tester);
    expect(find.text('Em breve.'), findsNothing);

    controller.show(title: 'Copiado');
    await settleIn(tester);
    await tester.pump(const Duration(seconds: 3));
    await settleOut(tester);
    expect(find.text('Copiado'), findsNothing);
  });

  testWidgets('a camada não rouba toque do app, com ou sem aviso',
      (tester) async {
    var taps = 0;
    await pumpHost(
      tester,
      body: Align(
        alignment: Alignment.topCenter,
        child: TextButton(
          onPressed: () => taps++,
          child: const Text('Botão do app'),
        ),
      ),
    );

    await tester.tap(find.text('Botão do app'));
    expect(taps, 1);

    controller.show(title: 'Reserva confirmada', body: 'Quadra 2, 19h.');
    await settleIn(tester);
    await tester.tap(find.text('Botão do app'));
    expect(taps, 2);
  });

  testWidgets('o X dispensa o cartão', (tester) async {
    await pumpHost(tester);
    controller.show(title: 'Reserva confirmada', body: 'Quadra 2, 19h.');
    await settleIn(tester);

    await tester.tap(find.bySemanticsLabel('Dispensar aviso'));
    await settleOut(tester);

    expect(find.text('Reserva confirmada'), findsNothing);
  });

  testWidgets('dedo em cima segura o tempo', (tester) async {
    await pumpHost(tester);
    controller.show(title: 'Reserva confirmada', body: 'Quadra 2, 19h.');
    await settleIn(tester);

    final gesture = await tester
        .startGesture(tester.getCenter(find.text('Reserva confirmada')));
    await tester.pump(const Duration(seconds: 10));
    await settleOut(tester);
    expect(find.text('Reserva confirmada'), findsOneWidget);

    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));
    await settleOut(tester);
    expect(find.text('Reserva confirmada'), findsNothing);
  });

  testWidgets('arrastar para baixo ou para o lado dispensa; para cima não',
      (tester) async {
    await pumpHost(tester);

    controller.show(title: 'Reserva confirmada', body: 'Quadra 2, 19h.');
    await settleIn(tester);
    await tester.drag(find.text('Reserva confirmada'), const Offset(0, -120));
    await settleOut(tester);
    expect(find.text('Reserva confirmada'), findsOneWidget);

    await tester.drag(find.text('Reserva confirmada'), const Offset(0, 90));
    await settleOut(tester);
    expect(find.text('Reserva confirmada'), findsNothing);

    controller.show(title: 'Pagamento recebido', body: 'Pix de R\$ 40,00.');
    await settleIn(tester);
    await tester.drag(find.text('Pagamento recebido'), const Offset(-220, 0));
    await settleOut(tester);
    expect(find.text('Pagamento recebido'), findsNothing);
    expect(controller.isEmpty, isTrue);
  });

  testWidgets('ação longa vai para a segunda linha e dispensa ao tocar',
      (tester) async {
    var retried = 0;
    await pumpHost(tester);
    controller.show(
      title: 'Não deu para cancelar',
      body: 'Sem conexão com a internet.',
      tone: AppToastTone.error,
      action: AppToastAction(
        label: 'Tentar novamente',
        onPressed: () => retried++,
      ),
    );
    await settleIn(tester);

    final title = tester.getRect(find.text('Não deu para cancelar'));
    final button = tester.getRect(find.text('Tentar novamente'));
    expect(button.top, greaterThan(title.bottom));
    // Com ação o aviso dura 8 s.
    await tester.pump(const Duration(seconds: 6));
    expect(find.text('Tentar novamente'), findsOneWidget);

    await tester.tap(find.text('Tentar novamente'));
    await settleOut(tester);

    expect(retried, 1);
    expect(find.text('Não deu para cancelar'), findsNothing);
  });

  testWidgets('ação assíncrona mostra progresso e segura o aviso',
      (tester) async {
    final done = Completer<void>();
    await pumpHost(tester);
    controller.show(
      title: 'Não deu para cancelar',
      body: 'Sem conexão com a internet.',
      tone: AppToastTone.error,
      action: AppToastAction(
        label: 'Tentar novamente',
        busyLabel: 'Cancelando…',
        onPressed: () => done.future,
      ),
    );
    await settleIn(tester);

    await tester.tap(find.text('Tentar novamente'));
    await tester.pump();
    expect(find.text('Cancelando…'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pump(const Duration(seconds: 20));
    expect(find.text('Não deu para cancelar'), findsOneWidget);

    done.complete();
    await settleOut(tester);
    expect(find.text('Não deu para cancelar'), findsNothing);
  });

  testWidgets('ação curta fica na linha e o anel vira o botão de fechar',
      (tester) async {
    await pumpHost(tester);
    controller.show(
      title: 'Reserva confirmada',
      body: 'Quadra 2, 19h.',
      tone: AppToastTone.success,
      action: AppToastAction(label: 'Ver reserva', onPressed: () {}),
    );
    await settleIn(tester);

    final title = tester.getRect(find.text('Reserva confirmada'));
    final button = tester.getRect(find.text('Ver reserva'));
    expect(button.left, greaterThan(title.right));
    expect(button.center.dy, closeTo(cardRect(tester, 'Ver reserva').center.dy, 1));

    await tester.tap(find.bySemanticsLabel('Dispensar aviso'));
    await settleOut(tester);
    expect(find.text('Reserva confirmada'), findsNothing);
  });

  testWidgets('pilha mostra só o da frente e abre pelo seletor',
      (tester) async {
    await pumpHost(tester);
    controller
      ..show(title: 'Primeiro aviso da fila', body: 'Corpo um.')
      ..show(
        title: 'Segundo aviso da fila',
        body: 'Corpo dois.',
        tone: AppToastTone.error,
      )
      ..show(title: 'Terceiro aviso da fila', body: 'Corpo três.');
    await settleIn(tester);

    expect(find.text('Terceiro aviso da fila'), findsOneWidget);
    expect(find.text('Segundo aviso da fila'), findsNothing);
    expect(find.text('+2'), findsOneWidget);

    await tester.tap(find.text('+2'));
    await settleIn(tester);

    expect(find.text('Primeiro aviso da fila'), findsOneWidget);
    expect(find.text('Segundo aviso da fila'), findsOneWidget);
    expect(find.text('Terceiro aviso da fila'), findsOneWidget);
    expect(find.text('Recolher'), findsOneWidget);
    // Abertos, os cartões não se sobrepõem: 8 px entre eles.
    final front = cardRect(tester, 'Terceiro aviso da fila');
    final middle = cardRect(tester, 'Segundo aviso da fila');
    expect(front.top - middle.bottom, closeTo(8, 0.5));

    // Aberta, a pilha não corre o tempo.
    await tester.pump(const Duration(seconds: 20));
    expect(find.text('Terceiro aviso da fila'), findsOneWidget);

    await tester.tap(find.text('Recolher'));
    await settleIn(tester);
    expect(find.text('Segundo aviso da fila'), findsNothing);
    expect(find.text('+2'), findsOneWidget);
  });

  testWidgets('dispensar o da frente traz o de trás', (tester) async {
    await pumpHost(tester);
    controller
      ..show(title: 'Primeiro aviso da fila', body: 'Corpo um.')
      ..show(title: 'Segundo aviso da fila', body: 'Corpo dois.');
    await settleIn(tester);

    await tester.tap(find.bySemanticsLabel('Dispensar aviso'));
    await settleOut(tester);
    await settleIn(tester);

    expect(find.text('Segundo aviso da fila'), findsNothing);
    expect(find.text('Primeiro aviso da fila'), findsOneWidget);
    expect(find.text('+1'), findsNothing);
  });

  testWidgets('pousa 8 px acima da barra de navegação', (tester) async {
    await pumpHost(
      tester,
      bottomBar: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 22),
        child: AppToastDockAnchor(
          dock: dock,
          child: const SizedBox(height: 64, child: ColoredBox(color: Colors.grey)),
        ),
      ),
    );
    await tester.pump();
    expect(dock.barTopFromBottom, 86);

    controller.show(title: 'Reserva confirmada', body: 'Quadra 2, 19h.');
    await settleIn(tester);

    final card = cardRect(tester, 'Reserva confirmada');
    expect(card.bottom, closeTo(_phone.height - 86 - 8, 0.5));
    expect(card.left, 16);
    expect(card.right, _phone.width - 16);
    expect(card.height, closeTo(64, 0.5));
  });

  testWidgets('sem barra, pousa acima da base da tela', (tester) async {
    await pumpHost(tester);
    controller.show(title: 'Reserva confirmada', body: 'Quadra 2, 19h.');
    await settleIn(tester);

    expect(cardRect(tester, 'Reserva confirmada').bottom,
        closeTo(_phone.height - 16, 0.5));
  });

  testWidgets('barra encoberta deixa de ser referência', (tester) async {
    Widget bar({required bool enabled}) => Padding(
          padding: const EdgeInsets.only(bottom: 22),
          child: AppToastDockAnchor(
            dock: dock,
            enabled: enabled,
            child: const SizedBox(height: 64),
          ),
        );
    await pumpHost(tester, bottomBar: bar(enabled: true));
    await tester.pump();
    expect(dock.barTopFromBottom, 86);

    await pumpHost(tester, bottomBar: bar(enabled: false));
    await tester.pump();
    expect(dock.barTopFromBottom, isNull);
  });

  testWidgets('mensagem longa de uma frase quebra linha sem estourar',
      (tester) async {
    await pumpHost(tester);
    controller.show(
      title: 'Você já tem uma inscrição nesta categoria. Cancele a '
          'anterior antes de fazer outra.',
      tone: AppToastTone.error,
    );
    await settleIn(tester);

    expect(tester.takeException(), isNull);
    final card = cardRect(
      tester,
      'Você já tem uma inscrição nesta categoria. Cancele a '
      'anterior antes de fazer outra.',
    );
    expect(card.height, greaterThan(64));
    expect(card.bottom, closeTo(_phone.height - 16, 0.5));
  });

  testWidgets('com reduzir movimento o aviso aparece no lugar',
      (tester) async {
    await pumpHost(tester, reduceMotion: true);
    controller.show(title: 'Reserva confirmada', body: 'Quadra 2, 19h.');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));

    expect(cardRect(tester, 'Reserva confirmada').bottom,
        closeTo(_phone.height - 16, 0.5));
  });

  testWidgets('tema claro também renderiza', (tester) async {
    await pumpHost(tester, theme: AppTheme.light);
    controller
      ..show(title: 'Reserva confirmada', body: 'Quadra 2, 19h.')
      ..show(title: 'Copiado');
    await settleIn(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('Reserva confirmada'), findsOneWidget);
    expect(find.text('Copiado'), findsOneWidget);
  });

  group('showAppSnackBar', () {
    Widget page() => Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () => showAppSnackBar(context, 'Em breve.'),
                child: const Text('Avisar'),
              ),
            ),
          ),
        );

    testWidgets('com host usa o aviso novo', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => AppToastHost(child: child!),
          home: page(),
        ),
      );

      await tester.tap(find.text('Avisar'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Em breve.'), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);

      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      expect(find.text('Em breve.'), findsNothing);
    });

    testWidgets('sem host cai no snackbar do Material', (tester) async {
      await tester.pumpWidget(MaterialApp(home: page()));

      await tester.tap(find.text('Avisar'));
      await tester.pump();

      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('Em breve.'), findsOneWidget);
    });
  });
}
