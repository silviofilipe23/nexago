import 'dart:async';


import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexago_app/features/arenas/data/arena_clubs_repository.dart';
import 'package:nexago_app/features/arenas/domain/arena_club_session.dart';
import 'package:nexago_app/features/arenas/presentation/widgets/club_session/club_session_slot_balloon.dart';
import 'package:nexago_app/features/arenas/presentation/widgets/club_session/club_session_slot_motion.dart';
import 'package:nexago_app/features/arenas/presentation/widgets/club_session/club_session_slot_view.dart';

import 'club_session_test_support.dart';

typedef _Scene = Future<void> Function(
  ClubSessionHarness page,
  Size size,
  double textScale,
  Brightness brightness,
);

void main() {
  setUpAll(setUpClubSessionTests);

  Finder leaveSheet() => find.text('Sair da lista?');
  Finder balloon() => find.byType(ClubSessionSlotBalloon);
  Finder slots() => find.byType(ClubSessionSlotView);

  /// Quanto a minha ficha está deslocada do poço agora.
  double fallOffset(WidgetTester tester) {
    final moved = tester.widget<Transform>(
      find
          .descendant(
            of: find.byType(ClubSlotFall),
            matching: find.byType(Transform),
          )
          .first,
    );
    return moved.transform.getTranslation().y;
  }

  group('ação da sessão', () {
    testWidgets('fora da lista: entrar abre o PIX', (tester) async {
      final page = ClubSessionHarness(tester);
      await page.openAvailable();

      expect(find.text('Clubinho da Areia'), findsOneWidget);
      expect(find.text('Hoje · 19h às 22h'), findsOneWidget);
      expect(find.text('Começa em 4h20'), findsOneWidget);
      expect(
        find.text('3 quadras · Sai com estorno até 16:00'),
        findsOneWidget,
      );
      expect(find.text('vagas'), findsOneWidget);
      expect(find.text('Sua vaga'), findsOneWidget);
      expect(find.text('por atleta'), findsOneWidget);
      expect(
        find.text('Pague antecipado no PIX ou direto na arena no dia'),
        findsOneWidget,
      );

      await page.tapText('Entrar na lista');
      expect(find.text('TELA DO PIX'), findsOneWidget);
    });

    testWidgets('na lista: estado, valor e sair', (tester) async {
      final page = ClubSessionHarness(tester);
      await page.openInList();

      expect(find.text('Você está na lista'), findsOneWidget);
      expect(find.textContaining('pago no PIX'), findsOneWidget);
      expect(find.text('Na lista'), findsOneWidget);
      expect(find.text('Você'), findsOneWidget);
      expect(find.text('Sair da lista'), findsOneWidget);
      expect(find.text('Entrar na lista'), findsNothing);
      expect(find.text('Sua vaga'), findsNothing);
    });

    testWidgets('na lista pagando na arena: diz que paga no dia',
        (tester) async {
      final page = ClubSessionHarness(tester);
      await page.openInList(paymentMethod: 'onsite');

      expect(find.text('Você está na lista'), findsOneWidget);
      expect(find.textContaining('na arena no dia'), findsNWidgets(2));
      expect(find.textContaining('pago no PIX'), findsNothing);
    });

    testWidgets('meu PIX pendente: a vaga é minha e abre o pagamento',
        (tester) async {
      final page = ClubSessionHarness(tester);
      await page.openMyPending();

      expect(find.text('Continuar pagamento'), findsOneWidget);
      expect(find.text('Aguardando PIX'), findsOneWidget);
      expect(find.text('S'), findsOneWidget);
      expect(find.text('Sua vaga'), findsNothing);

      await page.tapSlot(12);
      await page.settle(300);
      expect(find.text('TELA DO PIX'), findsOneWidget);
    });

    testWidgets('lotada: sem ação e sem vaga livre', (tester) async {
      final page = ClubSessionHarness(tester);
      await page.openFull();

      expect(find.text('Lista cheia'), findsNWidgets(2));
      expect(find.text('Livre'), findsNothing);
      await page.tapText('Lista cheia');
      expect(page.pixOpened, 0);
    });

    testWidgets('cancelada: aviso, sem ação e vagas mudas', (tester) async {
      final page = ClubSessionHarness(tester);
      await page.open(
        session: testSession(confirmed: 0, pending: 0, status: 'canceled'),
      );

      expect(
        find.text(
          'Sessão cancelada pela arena. Pagamentos confirmados são '
          'estornados automaticamente.',
        ),
        findsOneWidget,
      );
      expect(find.text('Sessão encerrada'), findsOneWidget);
      expect(find.text('Ninguém confirmado ainda.'), findsOneWidget);
      expect(find.textContaining('Começa'), findsNothing);
      expect(find.textContaining('estorno até'), findsNothing);
      expect(find.text('vagas'), findsNothing);
      expect(slots(), findsNWidgets(16));

      await tester.tap(page.slot(1), warnIfMissed: false);
      await page.settle(300);
      expect(page.pixOpened, 0);
      expect(balloon(), findsNothing);
    });
  });

  group('vagas', () {
    testWidgets('qualquer vaga livre abre o PIX', (tester) async {
      for (final number in [13, 16]) {
        final page = ClubSessionHarness(tester);
        await page.openAvailable();
        await page.tapSlot(number);
        await page.settle(300);
        expect(find.text('TELA DO PIX'), findsOneWidget, reason: '$number');
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('sem login a vaga livre avisa, como o botão', (tester) async {
      final page = ClubSessionHarness(tester);
      await page.openAvailable(loggedIn: false);

      await page.tapSlot(13);
      expect(find.text('Faça login para entrar na lista.'), findsOneWidget);
      expect(page.pixOpened, 0);
      await page.settle(6000);

      await page.tapText('Entrar na lista');
      expect(find.text('Faça login para entrar na lista.'), findsOneWidget);
      expect(page.pixOpened, 0);
      await page.settle(6000);
    });

    testWidgets('balão da vaga ocupada abre, troca e fecha', (tester) async {
      final page = ClubSessionHarness(tester);
      await page.openAvailable();

      await page.tapSlot(3);
      expect(find.text('Vaga 3 · Confirmado'), findsOneWidget);

      await page.tapSlot(12);
      expect(find.text('Vaga 3 · Confirmado'), findsNothing);
      expect(find.text('Vaga 12 · Aguardando PIX'), findsOneWidget);
      expect(find.text('Nico'), findsNothing);

      await page.tapSlot(12);
      expect(balloon(), findsNothing);

      await page.tapSlot(3);
      await tester.tapAt(const Offset(200, 260));
      await page.settle(300);
      expect(balloon(), findsNothing);

      await page.tapSlot(3);
      page.scroll.jumpTo(60);
      await page.settle(300);
      expect(balloon(), findsNothing);
    });

    testWidgets('o balão cabe na tela nas duas pontas', (tester) async {
      final page = ClubSessionHarness(tester);
      await page.openAvailable();
      for (final number in [1, 4, 5, 8]) {
        await page.tapSlot(number);
        final rect = tester.getRect(balloon());
        expect(rect.left, greaterThanOrEqualTo(8), reason: '$number');
        expect(rect.right, lessThanOrEqualTo(382), reason: '$number');
        await page.tapSlot(number);
      }
    });

    testWidgets('na lista, vaga livre só mostra o balão', (tester) async {
      final page = ClubSessionHarness(tester);
      await page.openInList();
      await page.tapSlot(14);
      expect(find.text('Vaga livre'), findsOneWidget);
      expect(page.pixOpened, 0);
    });

    testWidgets('lista vazia chama o primeiro', (tester) async {
      final page = ClubSessionHarness(tester);
      await page.open(session: testSession(confirmed: 0, pending: 0));
      expect(
        find.text('Ninguém confirmado ainda. Seja o primeiro a entrar!'),
        findsOneWidget,
      );
      expect(find.text('Sua vaga'), findsOneWidget);
    });

    for (final capacity in [0, 8, 16, 40]) {
      testWidgets('capacidade $capacity: nada atrás da cápsula no fim',
          (tester) async {
        final page = ClubSessionHarness(tester);
        await page.open(
          session: testSession(capacity: capacity, confirmed: 0, pending: 0),
        );
        expect(slots(), findsNWidgets(capacity));

        page.scroll.jumpTo(page.scroll.maxScrollExtent);
        await page.settle(300);
        final last = tester.getRect(
          find.text('Pague antecipado no PIX ou direto na arena no dia'),
        );
        // A cápsula começa em 844 − 26 − 72.
        expect(last.bottom, lessThan(746));
      });
    }

    testWidgets('mais gente que a capacidade não quebra', (tester) async {
      final page = ClubSessionHarness(tester);
      await page.open(
        session: testSession(capacity: 8),
        list: [...testConfirmed, testPending],
      );
      expect(slots(), findsNWidgets(12));
      expect(find.text('Livre'), findsNothing);
      expect(find.text('Lista cheia'), findsNWidgets(2));
    });

    testWidgets('cada vaga é um alvo de 44 com fala própria', (tester) async {
      final semantics = tester.ensureSemantics();
      final page = ClubSessionHarness(tester);
      await page.openAvailable();

      for (final label in [
        'Vaga 3, Nanda, confirmado',
        'Vaga 12, aguardando PIX',
        'Vaga 13, livre, entrar na lista',
        'Voltar',
        'Entrar na lista',
      ]) {
        final node = tester.getSemantics(find.bySemanticsLabel(label));
        expect(
          node.getSemanticsData().hasAction(SemanticsAction.tap),
          isTrue,
          reason: label,
        );
        expect(node.rect.shortestSide, greaterThanOrEqualTo(44), reason: label);
      }
      semantics.dispose();
    });
  });

  group('sair da lista', () {
    Future<ClubSessionHarness> openSheet(
      WidgetTester tester, {
      String paymentMethod = 'pix',
      DateTime? at,
    }) async {
      final page = ClubSessionHarness(tester);
      await page.openInList(paymentMethod: paymentMethod, at: at);
      await page.tapText('Sair da lista');
      expect(leaveSheet(), findsOneWidget);
      return page;
    }

    // Com permissão há dois "Sair da lista": o da cápsula e o da folha.
    testWidgets('PIX no prazo: estorno, hora e quanto falta', (tester) async {
      await openSheet(tester);
      expect(
        find.textContaining('é estornado automaticamente no PIX.'),
        findsOneWidget,
      );
      expect(find.text('até hoje às 16:00'), findsOneWidget);
      expect(find.text('faltam'), findsOneWidget);
      expect(find.text('1h20'), findsOneWidget);
      expect(find.text('Sair da lista'), findsNWidgets(2));
    });

    testWidgets('PIX fora do prazo: só voltar', (tester) async {
      await openSheet(tester, at: DateTime(2026, 12, 26, 17));
      expect(find.textContaining('já passou. Fale com a arena.'), findsOneWidget);
      expect(find.text('Sair da lista'), findsOneWidget);
      expect(find.text('Sai com estorno'), findsNothing);
    });

    testWidgets('paga na arena: libera a vaga', (tester) async {
      await openSheet(tester, paymentMethod: 'onsite');
      expect(
        find.text('Sair agora libera sua vaga. Confirmar?'),
        findsOneWidget,
      );
      expect(find.text('Sair da lista'), findsNWidgets(2));
    });

    testWidgets('paga na arena com jogo rolando: só voltar', (tester) async {
      final page = await openSheet(
        tester,
        paymentMethod: 'onsite',
        at: DateTime(2026, 12, 26, 19, 30),
      );
      expect(find.textContaining('Esta sessão já começou'), findsOneWidget);
      expect(find.text('Sair da lista'), findsOneWidget);

      await page.tapText('Voltar');
      expect(leaveSheet(), findsNothing);
      expect(page.repository.leaves, 0);
    });

    testWidgets('o prazo vence com a folha aberta e o botão sai',
        (tester) async {
      final page = await openSheet(tester, at: DateTime(2026, 12, 26, 15, 59));
      expect(find.text('Sair da lista'), findsNWidgets(2));

      page.now = DateTime(2026, 12, 26, 16, 0, 1);
      await tester.pump(const Duration(seconds: 61));
      await tester.pump();
      expect(find.text('Sair da lista'), findsOneWidget);
      expect(find.textContaining('já passou'), findsOneWidget);
    });

    testWidgets('a folha fecha puxando para baixo', (tester) async {
      final page = await openSheet(tester);
      await tester.fling(leaveSheet(), const Offset(0, 300), 1200);
      await page.settle(600);
      expect(leaveSheet(), findsNothing);
      expect(page.repository.leaves, 0);
    });

    testWidgets('confirma uma vez só, mostra que está saindo e avisa',
        (tester) async {
      final page = await openSheet(tester);
      await page.tapText('Sair da lista');

      expect(page.repository.leaves, 1);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Sair da lista, saindo'));
      await page.settle(400);
      expect(leaveSheet(), findsNothing);
      expect(page.repository.leaves, 1);

      page.repository.result.complete(
        const ClubLeaveResult(
          sessionId: testSessionId,
          status: 'canceled_refunded',
          refunded: true,
        ),
      );
      await page.settle(300);
      expect(
        find.text('Você saiu da lista. O estorno do PIX foi solicitado.'),
        findsOneWidget,
      );
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await page.settle(6000);
    });

    testWidgets('sem estorno o aviso é outro, e o erro aparece',
        (tester) async {
      final page = await openSheet(tester, paymentMethod: 'onsite');
      await page.tapText('Sair da lista');
      page.repository.result.complete(
        const ClubLeaveResult(
          sessionId: testSessionId,
          status: 'canceled',
          refunded: false,
        ),
      );
      await page.settle(300);
      expect(find.text('Você saiu da lista.'), findsOneWidget);
      await page.settle(6000);

      page.repository.result = Completer();
      await page.tapText('Sair da lista');
      await page.tapText('Sair da lista');
      page.repository.result.completeError(
        ArenaClubException('O prazo para sair já passou.'),
      );
      await page.settle(300);
      expect(find.text('O prazo para sair já passou.'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await page.settle(6000);
    });
  });

  group('movimento', () {
    testWidgets('a ficha não cai na primeira carga', (tester) async {
      final page = ClubSessionHarness(tester);
      await page.openInList();
      expect(fallOffset(tester), 0);
    });

    testWidgets('a ficha cai quando a confirmação chega', (tester) async {
      final page = ClubSessionHarness(tester);
      await page.openAvailable();
      expect(find.byType(ClubSlotFall), findsNothing);

      page.confirmMe();
      await page.settle(150);
      expect(fallOffset(tester), lessThan(-40));
      await page.settle(1600);
      expect(fallOffset(tester), 0);
      expect(
        find.descendant(of: page.slot(13), matching: find.text('Você')),
        findsOneWidget,
      );
    });

    testWidgets('confirmada no PIX, a ficha espera a volta para cair',
        (tester) async {
      final page = ClubSessionHarness(tester);
      await page.openAvailable();
      await page.tapText('Entrar na lista');
      page.confirmMe();
      await page.settle(3000);

      page.router.pop();
      await page.settle(300);
      expect(fallOffset(tester), -190);
      await page.settle(250);
      expect(fallOffset(tester), inExclusiveRange(-190, 10));
      await page.settle(1600);
      expect(fallOffset(tester), 0);
    });

    testWidgets('ao sair, a ficha sobe e some', (tester) async {
      final page = ClubSessionHarness(tester);
      await page.openInList();

      page.sessions.add(testSession());
      page.participants.add([...testConfirmed, testPending]);
      page.mine.add(null);
      await page.settle(150);
      expect(find.byType(ClubSlotExit), findsOneWidget);
      await page.settle(400);
      expect(find.byType(ClubSlotExit), findsNothing);
      expect(find.text('Sua vaga'), findsOneWidget);
    });

    testWidgets('com animações desligadas, tudo no estado final',
        (tester) async {
      final page = ClubSessionHarness(tester);
      await page.openAvailable(reduceMotion: true);
      expect(tester.binding.hasScheduledFrame, isFalse);

      page.confirmMe();
      for (var i = 0; i < 5; i++) {
        await tester.pump();
      }
      expect(fallOffset(tester), 0);
      expect(find.text('Você está na lista'), findsOneWidget);
      expect(find.text('12'), findsWidgets);

      page.sessions.add(testSession());
      page.participants.add([...testConfirmed, testPending]);
      page.mine.add(null);
      for (var i = 0; i < 5; i++) {
        await tester.pump();
      }
      expect(find.byType(ClubSlotExit), findsNothing);
    });

    testWidgets('o título condensa com a rolagem', (tester) async {
      final page = ClubSessionHarness(tester);
      await page.openAvailable();
      final before = tester.getRect(find.text('Clubinho da Areia'));
      expect(find.text('11/16'), findsNothing);

      page.scroll.jumpTo(page.scroll.maxScrollExtent);
      await page.settle(300);
      final after = tester.getRect(find.text('Clubinho da Areia'));
      expect(after.height, lessThan(before.height));
      expect(after.top, inInclusiveRange(58, 110));
      expect(find.text('11/16'), findsOneWidget);
    });
  });

  group('tempo', () {
    testWidgets('a contagem anda sozinha', (tester) async {
      final page = ClubSessionHarness(tester);
      await page.openAvailable();
      page.now = testNow.add(const Duration(minutes: 1));
      await tester.pump(const Duration(minutes: 1));
      await tester.pump();
      expect(find.text('Começa em 4h19'), findsOneWidget);
    });
  });

  group('conteúdo', () {
    testWidgets('com foto a ficha usa a foto, com a inicial enquanto carrega',
        (tester) async {
      final page = ClubSessionHarness(tester);
      const url = 'https://fotos.test/duda.jpg';
      await page.open(
        session: testSession(confirmed: 2, pending: 0),
        list: [
          testParticipant('Duda', photoUrl: url),
          testParticipant('Convidado', id: 'guest_1'),
        ],
      );
      final photo = tester.widget<CachedNetworkImage>(
        find.descendant(
          of: page.slot(1),
          matching: find.byType(CachedNetworkImage),
        ),
      );
      expect(photo.imageUrl, url);
      expect(find.text('D'), findsOneWidget);
      expect(
        find.descendant(of: page.slot(2), matching: find.text('Convidado')),
        findsOneWidget,
      );
    });

    testWidgets('sem descrição, sem quadra e só PIX antecipado',
        (tester) async {
      final page = ClubSessionHarness(tester);
      await page.open(
        session: testSession(
          description: null,
          courts: const [],
          allowOnsitePayment: false,
        ),
        list: testConfirmed,
      );
      expect(find.text('Quadras a definir'), findsOneWidget);
      expect(find.textContaining('Beach tennis'), findsNothing);
      expect(find.textContaining('direto na arena'), findsNothing);
      expect(find.text('por atleta · PIX'), findsOneWidget);
    });

    testWidgets('sem horário de início o prazo é a regra', (tester) async {
      final page = ClubSessionHarness(tester);
      await page.open(session: testSession(hasStartAt: false));
      expect(find.textContaining('Começa'), findsNothing);
      expect(
        find.textContaining('Sai com estorno até 3h antes do início'),
        findsOneWidget,
      );
    });
  });

  // Qualquer estouro de layout derruba o teste sozinho.
  group('cabe', () {
    final scenes = <String, _Scene>{
      'aberta': (page, size, scale, brightness) => page.openAvailable(
            size: size,
            textScale: scale,
            brightness: brightness,
          ),
      'na lista': (page, size, scale, brightness) => page.openInList(
            size: size,
            textScale: scale,
            brightness: brightness,
          ),
    };
    for (final MapEntry(key: name, value: open) in scenes.entries) {
      for (final (size, scale) in [
        (const Size(320, 568), 1.0),
        (const Size(320, 568), 2.0),
        (const Size(390, 844), 2.0),
        (const Size(844, 390), 1.0),
        (const Size(1024, 1180), 1.0),
      ]) {
        for (final brightness in Brightness.values) {
          testWidgets('$name ${size.width}×${size.height} ×$scale $brightness',
              (tester) async {
            final page = ClubSessionHarness(tester);
            await open(page, size, scale, brightness);
            page.scroll.jumpTo(page.scroll.maxScrollExtent);
            await page.settle(300);
            page.scroll.jumpTo(0);
            await page.settle(300);
            if (name == 'na lista') {
              await page.tapText('Sair da lista');
              expect(leaveSheet(), findsOneWidget);
            }
            expect(tester.takeException(), isNull);
          });
        }
      }
    }

    testWidgets('tablet ganha colunas e não estica a ficha', (tester) async {
      final page = ClubSessionHarness(tester);
      await page.openAvailable(size: const Size(1024, 1180));
      final first = tester.getRect(page.slot(1));
      expect(tester.getRect(page.slot(8)).top, first.top);
      expect(tester.getRect(page.slot(9)).top, greaterThan(first.top));
      expect(first.left, greaterThanOrEqualTo(152));
      expect(first.width, lessThan(100));
    });

    testWidgets('nomes compridos ganham reticências', (tester) async {
      final page = ClubSessionHarness(tester);
      await page.open(
        session: testSession(
          clubName: 'Clubinho Misto Intermediário Avançado de Sexta à Noite',
          arenaName: 'Arena Beach Tennis Zona Sul de Porto Alegre',
        ),
        list: <ClubParticipant>[
          testParticipant('Maria Fernanda de Albuquerque Cavalcanti'),
          ...testConfirmed.skip(1),
        ],
      );
      final cell = tester.getRect(page.slot(1));
      final label = tester.getRect(
        find.text('Maria Fernanda de Albuquerque Cavalcanti'),
      );
      expect(label.width, lessThanOrEqualTo(cell.width + 8));
      page.scroll.jumpTo(page.scroll.maxScrollExtent);
      await page.settle(300);
      expect(tester.takeException(), isNull);
    });
  });
}
