import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/athlete/domain/athlete_inbox_notification.dart';
import 'package:nexago_app/features/athlete/domain/notification_triage/notification_triage_session.dart';

import 'triage_deck_test_support.dart';

Finder _button(String label) => find.bySemanticsLabel(label);

void main() {
  setUpAll(setUpTriageDeckTests);
  setUp(() {
    final view =
        TestWidgetsFlutterBinding.instance.platformDispatcher.views.first;
    view.devicePixelRatio = 1;
    view.physicalSize = const Size(390, 844);
    addTearDown(view.reset);
  });

  group('cartões', () {
    testWidgets('o lembrete de reserva mostra a contagem no lugar do título', (
      tester,
    ) async {
      final host = await pumpTriageDeck(tester, items: [deckClock()]);

      expect(find.text('Seu jogo começa em'), findsOneWidget);
      expect(find.text('50 min'), findsOneWidget);
      expect(
        find.text('Arena Balada · Quadra 2\n19:00 - 20:00'),
        findsOneWidget,
      );
      await tester.tap(find.text('Ver detalhes'));
      expect(host.log, ['primary clock']);
    });

    testWidgets('o lembrete sem horário mostra título e corpo, sem contagem', (
      tester,
    ) async {
      await pumpTriageDeck(tester, items: [deckMatch()]);

      expect(find.text('Lembrete'), findsOneWidget);
      expect(find.text('Sua partida é a próxima'), findsOneWidget);
      expect(
        find.text('Quadra 3, contra Bruno/Tito. Previsão 11:35.'),
        findsOneWidget,
      );
      expect(find.text('Seu jogo começa em'), findsNothing);
      expect(find.textContaining(' min'), findsOneWidget);
    });

    testWidgets('o convite tem Aceitar e Recusar', (tester) async {
      final host = await pumpTriageDeck(tester, items: [deckInvite()]);

      expect(find.text('Convite'), findsOneWidget);
      expect(find.text('25 min'), findsOneWidget);
      expect(find.text('Rafa Lima quer jogar com você'), findsOneWidget);
      await tester.tap(find.text('Aceitar'));
      await tester.tap(find.text('Recusar'));
      expect(host.log, ['primary invite', 'secondary invite']);
    });

    final singleAction = <String, (AthleteInboxNotification, String, String)>{
      'pagamento': (deckPayment(), 'Pagamento', 'Pagar agora'),
      'placar': (deckScore(), 'Placar', 'Conferir e enviar'),
      'genérico': (deckReview(), 'Pendência', 'Inscrever-se'),
    };
    for (final MapEntry(key: name, value: (item, label, action))
        in singleAction.entries) {
      testWidgets('o cartão de $name mostra tipo, texto e uma ação só', (
        tester,
      ) async {
        final host = await pumpTriageDeck(tester, items: [item]);

        expect(find.text(label), findsOneWidget);
        expect(find.text(item.title), findsOneWidget);
        expect(find.text(item.body), findsOneWidget);
        expect(find.text('Recusar'), findsNothing);
        await tester.tap(find.text(action));
        expect(host.log, ['primary ${item.id}']);
      });
    }

    testWidgets('tocar no corpo abre a notificação', (tester) async {
      final host = await pumpTriageDeck(tester, items: [deckPayment()]);

      await tester.tap(find.text('Pagamento pendente'));

      expect(host.log, ['open payment']);
    });
  });

  group('ordem', () {
    testWidgets('mostra a posição, a frente e duas abas de trás', (
      tester,
    ) async {
      await pumpTriageDeck(tester, items: deckOfFour());

      expect(find.text('Pede você'), findsOneWidget);
      expect(find.text('1 de 4'), findsOneWidget);
      expect(find.text('50 min'), findsOneWidget);
      final front = deckRectOf(tester, 'clock');
      final second = deckRectOf(tester, 'invite');
      final third = deckRectOf(tester, 'payment');
      expect(second.top, lessThan(front.top - 24));
      expect(third.top, lessThan(second.top - 24));
      expect(second.width, lessThan(front.width));
      expect(third.width, lessThan(second.width));
    });

    testWidgets('com um cartão só não há Depois nem posição', (tester) async {
      await pumpTriageDeck(tester, items: [deckPayment()]);

      expect(find.text('Pede você'), findsOneWidget);
      expect(find.text('Depois'), findsNothing);
      expect(find.textContaining(' de 1'), findsNothing);
    });

    testWidgets('Depois manda a frente para o fundo', (tester) async {
      final host = await pumpTriageDeck(tester, items: deckOfFour());

      await tester.tap(find.text('Depois'));
      await tester.pumpAndSettle();

      expect(host.log, ['defer clock']);
      expect(find.text('2 de 4'), findsOneWidget);
      expect(
        deckRectOf(tester, 'invite').top,
        greaterThan(deckRectOf(tester, 'payment').top),
      );
    });

    testWidgets('tocar numa aba traz o cartão para a frente', (tester) async {
      final host = await pumpTriageDeck(tester, items: deckOfFour());

      await tester.tapAt(
        deckRectOf(tester, 'payment').topCenter + const Offset(0, 14),
      );
      await tester.pumpAndSettle();

      expect(host.log, ['front payment']);
      expect(find.text('3 de 4'), findsOneWidget);
      await tester.tap(find.text('Pagar agora'));
      expect(host.log.last, 'primary payment');
    });
  });

  group('arrasto', () {
    for (final side in [-1.0, 1.0]) {
      testWidgets(
        'passou do limiar para ${side < 0 ? 'a esquerda' : 'a direita'}'
        ', adia',
        (tester) async {
          final host = await pumpTriageDeck(tester, items: deckOfFour());

          await tester.timedDrag(
            deckCardFinder('clock'),
            Offset(side * 160, 0),
            const Duration(milliseconds: 600),
          );
          await tester.pumpAndSettle();

          expect(host.log, ['defer clock']);
          expect(find.text('2 de 4'), findsOneWidget);
        },
      );
    }

    testWidgets('curto, volta para o lugar e não chama nada', (tester) async {
      final host = await pumpTriageDeck(tester, items: deckOfFour());
      final before = deckRectOf(tester, 'clock');

      await tester.timedDrag(
        deckCardFinder('clock'),
        const Offset(70, 0),
        const Duration(milliseconds: 900),
      );
      await tester.pumpAndSettle();

      expect(host.log, isEmpty);
      expect(deckRectOf(tester, 'clock'), before);
    });

    testWidgets('com um cartão só resiste e volta', (tester) async {
      final host = await pumpTriageDeck(tester, items: [deckPayment()]);
      final before = deckRectOf(tester, 'payment');

      final gesture = await tester.startGesture(before.center);
      await gesture.moveBy(const Offset(30, 0));
      await gesture.moveBy(const Offset(200, 0));
      await tester.pump();
      expect(deckRectOf(tester, 'payment').left - before.left, lessThan(90));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(host.log, isEmpty);
      expect(deckRectOf(tester, 'payment'), before);
    });

    testWidgets('sem animações, a troca é no mesmo quadro', (tester) async {
      final host = await pumpTriageDeck(
        tester,
        items: deckOfFour(),
        still: true,
      );
      final front = deckRectOf(tester, 'clock');

      await tester.tap(find.text('Depois'));
      await tester.pump();

      expect(host.log, ['defer clock']);
      final settled = [
        for (final id in ['invite', 'payment', 'score']) deckRectOf(tester, id),
      ];
      expect(settled.first.topLeft, front.topLeft);
      await tester.pumpAndSettle();
      expect([
        for (final id in ['invite', 'payment', 'score']) deckRectOf(tester, id),
      ], settled);
    });
  });

  group('dica de arrasto', () {
    double leftOf(WidgetTester tester) => deckRectOf(tester, 'clock').left;

    testWidgets('o cartão cede uma vez, três segundos depois de abrir', (
      tester,
    ) async {
      await pumpTriageDeck(tester, items: deckOfFour());
      await tester.pumpAndSettle();
      final before = leftOf(tester);

      var furthest = before;
      for (var ms = 0; ms < 4500; ms += 16) {
        await tester.pump(const Duration(milliseconds: 16));
        furthest = math.min(furthest, leftOf(tester));
      }
      expect(furthest, lessThan(before - 20));
      expect(leftOf(tester), before);
      await tester.pump(const Duration(seconds: 5));
      expect(tester.hasRunningAnimations, isFalse);
    });

    final quiet = {
      'um cartão só': ([deckClock()], false),
      'animações desligadas': (deckOfFour(), true),
    };
    for (final MapEntry(key: name, value: (items, still)) in quiet.entries) {
      testWidgets('não acontece com $name', (tester) async {
        await pumpTriageDeck(tester, items: items, still: still);
        await tester.pumpAndSettle();
        final before = leftOf(tester);

        for (var ms = 0; ms < 4500; ms += 16) {
          await tester.pump(const Duration(milliseconds: 16));
          expect(leftOf(tester), before);
        }
      });
    }
  });

  group('menu', () {
    final choices = {
      'Abrir': 'open clock',
      'Deixar para depois': 'defer clock',
      'Marcar como lida': 'read clock',
      'Dispensar': 'dismiss clock',
    };
    for (final MapEntry(key: label, value: call) in choices.entries) {
      testWidgets('$label chama a ação e fecha', (tester) async {
        final host = await pumpTriageDeck(tester, items: deckOfFour());

        await tester.tap(find.byTooltip('Mais opções'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();

        expect(host.log, [call]);
        expect(find.byType(BottomSheet), findsNothing);
      });
    }

    testWidgets('com um cartão só não oferece deixar para depois', (
      tester,
    ) async {
      await pumpTriageDeck(tester, items: [deckPayment()]);

      await tester.tap(find.byTooltip('Mais opções'));
      await tester.pumpAndSettle();

      expect(find.text('Dispensar'), findsOneWidget);
      expect(find.text('Deixar para depois'), findsNothing);
    });
  });

  group('recusa', () {
    NotificationTriageSession declining(TriageDeclineStage stage) =>
        const NotificationTriageSession().withDecline('invite', stage);

    testWidgets('a caminho do servidor trava as ações e mostra progresso', (
      tester,
    ) async {
      final host = await pumpTriageDeck(
        tester,
        items: [deckInvite(), deckPayment()],
        session: declining(TriageDeclineStage.sending),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byTooltip('Mais opções'), findsNothing);
      expect(find.text('Depois'), findsNothing);
      await tester.tap(find.text('Aceitar'));
      await tester.tap(find.byType(CircularProgressIndicator));
      await tester.tap(find.text('Rafa Lima quer jogar com você'));
      expect(host.log, isEmpty);
    });

    testWidgets('recusado, o desfecho entra no lugar dos botões', (
      tester,
    ) async {
      final host = await pumpTriageDeck(tester, items: [deckInvite()]);

      host.update((s) => s.withDecline('invite', TriageDeclineStage.sending));
      await tester.pump(const Duration(milliseconds: 300));
      host.update((s) => s.withDecline('invite', TriageDeclineStage.declined));
      await tester.pumpAndSettle();

      expect(find.text('Você recusou o convite'), findsOneWidget);
      expect(find.text('Aceitar'), findsNothing);
      expect(find.text('Recusar'), findsNothing);

      host.update((s) => s.withDecline('invite', TriageDeclineStage.settled));
      await tester.pumpAndSettle();
      expect(deckCardFinder('invite'), findsNothing);
      expect(find.text('Tudo em dia'), findsOneWidget);
    });
  });

  group('sem cartões', () {
    testWidgets('nada espera resposta', (tester) async {
      await pumpTriageDeck(
        tester,
        items: [deckPayment()].map((n) => n.copyRead()).toList(),
      );

      expect(find.text('Tudo em dia'), findsOneWidget);
      expect(find.text('Nada espera sua resposta.'), findsOneWidget);
      expect(find.text('Pede você'), findsNothing);
    });

    testWidgets('caixa vazia', (tester) async {
      await pumpTriageDeck(tester, items: const []);

      expect(find.text('Tudo em dia'), findsOneWidget);
      expect(find.text('Você não tem notificações.'), findsOneWidget);
    });

    testWidgets('filtro ligado sem nada não lido', (tester) async {
      await pumpTriageDeck(
        tester,
        items: [deckPayment().copyRead()],
        session: const NotificationTriageSession(unreadOnly: true),
      );

      expect(find.text('Nenhuma notificação não lida.'), findsOneWidget);
      expect(find.text('Tudo em dia'), findsNothing);
    });

    testWidgets('o último cartão sai e o bloco entra; desfazer traz de volta', (
      tester,
    ) async {
      final host = await pumpTriageDeck(tester, items: [deckPayment()]);

      host.update((s) => s.dismiss({'payment'}, TriageDismissalKind.single));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(find.text('Tudo em dia'), findsOneWidget);
      expect(deckCardFinder('payment'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(deckCardFinder('payment'), findsNothing);

      host.update((s) => s.undoDismissal());
      await tester.pumpAndSettle();
      expect(find.text('Tudo em dia'), findsNothing);
      await tester.tap(find.text('Pagar agora'));
      expect(host.log, ['primary payment']);
    });

    testWidgets('a altura da seção anda, não pula', (tester) async {
      final host = await pumpTriageDeck(tester, items: deckOfFour());
      double newsTop() =>
          tester.getTopLeft(find.byKey(const Key('fake-news'))).dy;
      final before = newsTop();

      host.replaceItems(const []);
      await tester.pump();
      expect(newsTop(), closeTo(before, 1));
      await tester.pumpAndSettle();
      expect(newsTop(), lessThan(before - 60));
    });
  });

  group('acessibilidade', () {
    testWidgets('a frente anuncia o lugar e oferece Depois sem gesto', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final host = await pumpTriageDeck(tester, items: deckOfFour());

      final front = _button('1 de 4. Seu jogo começa em 50 min. Não lida');
      expect(front, findsOneWidget);
      expect(_button('Deixar este cartão para depois'), findsOneWidget);
      expect(
        _button(
          'Trazer para a frente: Rafa Lima quer jogar com você, 25 min, não lida',
        ),
        findsOneWidget,
      );
      expect(_button('Ver detalhes'), findsOneWidget);

      final node = tester.getSemantics(front);
      final action = CustomSemanticsAction.getIdentifier(
        const CustomSemanticsAction(label: 'Deixar para depois'),
      );
      tester.binding.performSemanticsAction(
        SemanticsActionEvent(
          type: SemanticsAction.customAction,
          viewId: tester.view.viewId,
          nodeId: node.id,
          arguments: action,
        ),
      );
      await tester.pumpAndSettle();
      expect(host.log, ['defer clock']);
      handle.dispose();
    });

    testWidgets('os alvos de toque têm pelo menos 44', (tester) async {
      await pumpTriageDeck(tester, items: deckOfFour());

      for (final target in [
        find.byTooltip('Mais opções'),
        find.byKey(const Key('triage-deck-defer')),
        find.byKey(const Key('triage-deck-primary')).first,
      ]) {
        final size = tester.getSize(target);
        expect(size.height, greaterThanOrEqualTo(44));
        expect(size.width, greaterThanOrEqualTo(44));
      }
    });
  });

  group('cabe', () {
    for (final scale in [1.0, 1.3]) {
      for (final width in [320.0, 390.0, 744.0]) {
        testWidgets('largura ${width.toInt()}, letra $scale×', (tester) async {
          setTriageSurface(tester, size: Size(width, 900), textScale: scale);
          final host = await pumpTriageDeck(
            tester,
            items: [...deckOfFour(), deckReview(), deckMatch()],
          );

          for (var i = 0; i < 6; i++) {
            await tester.tap(find.byKey(const Key('triage-deck-defer')));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }
          host.replaceItems(const []);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}

extension on AthleteInboxNotification {
  AthleteInboxNotification copyRead() => AthleteInboxNotification(
    id: id,
    title: title,
    body: body,
    type: type,
    data: data,
    read: true,
    dismissed: dismissed,
    createdAt: createdAt,
  );
}
